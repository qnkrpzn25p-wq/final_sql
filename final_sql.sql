SELECT * FROM customers;
SELECT * FROM transactions;

# список клиентов с непрерывной историей за год
WITH client_months AS (
	SELECT ID_client, DATE_FORMAT(date_new, '%Y-%m-01') AS month
    FROM transactions
    WHERE date_new >= '2015-06-01' AND date_new <  '2016-06-01'
    GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m-01'))
SELECT ID_client
FROM client_months
GROUP BY ID_client
HAVING COUNT(DISTINCT month) = 12;

# средний чек за период с 01.06.2015 по 01.06.2016, средняя сумма покупок за месяц, количество всех операций по клиенту за период;
WITH continuous_clients AS (
	SELECT ID_client
		FROM (
		SELECT ID_client, DATE_FORMAT(date_new, '%Y-%m-01') AS month
		FROM transactions
		WHERE date_new >= '2015-06-01' AND date_new <  '2016-06-01'
		GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m-01')) cm
	GROUP BY ID_client
    HAVING COUNT(DISTINCT month) = 12)
SELECT
	t.ID_client,
    COUNT(*) AS count,
    SUM(t.Sum_payment) AS total_amount_year,
    SUM(t.Sum_payment) / COUNT(*) AS avg_check_year,
    SUM(t.Sum_payment) / 12 AS avg_month_amount
FROM transactions t
JOIN continuous_clients c ON t.ID_client = c.ID_client
WHERE t.date_new >= '2015-06-01' AND t.date_new <  '2016-06-01'
GROUP BY t.ID_client;

# средняя сумма чека в месяц; среднее количество операций в месяц; среднее количество клиентов, которые совершали операции; долю от общего количества операций за год и долю в месяц от общей суммы операций; 
WITH base AS (
	SELECT DATE_FORMAT(date_new, '%Y-%m-01') AS month, ID_client, Sum_payment
    FROM transactions
    WHERE date_new >= '2015-06-01' AND date_new <  '2016-06-01'),
year_agg AS (
	SELECT SUM(Sum_payment) AS total_amount_year, COUNT(*) AS total_ops_year
    FROM base),
month_agg AS (
	SELECT 
    month,
    SUM(Sum_payment) AS sum_month,
    COUNT(*) AS ops_month,
    COUNT(DISTINCT ID_client) AS clients_in_month
    FROM base
    GROUP BY month)
SELECT
	m.month,
    m.sum_month / m.ops_month AS avg_check_month,                 -- средняя сумма чека в месяц
    m.ops_month / m.clients_in_month AS avg_ops_per_client_month, -- среднее кол-во операций на клиента
    m.clients_in_month AS clients_in_month,
    m.ops_month AS ops_in_month,
    m.ops_month / ya.total_ops_year AS share_ops_year,            -- доля операций месяца от всех операций за год
    m.sum_month / ya.total_amount_year AS share_amount_year       -- доля суммы месяца от суммы за год
FROM month_agg m
CROSS JOIN year_agg ya
ORDER BY m.month;

# вывести % соотношение M/F/NA в каждом месяце с их долей затрат;
WITH base AS (
	SELECT
		DATE_FORMAT(t.date_new, '%Y-%m-01') AS month,
		t.ID_client,
		t.Sum_payment,
    COALESCE(NULLIF(c.Gender, ''), 'NA') AS Gender
    FROM transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new <  '2016-06-01'),
month_totals AS (
	SELECT
		month,
		COUNT(*) AS ops_month,                     -- всего операций в месяце
		SUM(Sum_payment) AS amount_month,          -- сумма операций в месяце
		COUNT(DISTINCT ID_client) AS clients_month -- уникальных клиентов в месяце
    FROM base 
    GROUP BY month )
SELECT
	b.month,
    b.Gender,
    COUNT(DISTINCT b.ID_client) AS clients_gender_month,                     -- клиенты по полу
    COUNT(*) AS ops_gender_month,                                            -- операции по полу
    SUM(b.Sum_payment) AS amount_gender_month,                               -- сумма по полу
    COUNT(DISTINCT b.ID_client) / mt.clients_month AS share_clients_month,   -- % клиентов по полу в месяце
    SUM(b.Sum_payment) / mt.amount_month AS share_amount_month               -- % затрат по полу в месяце
FROM base b
JOIN month_totals mt ON mt.month = b.month
GROUP BY b.month, b.Gender
ORDER BY b.month, b.Gender;

# возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации,  с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.
WITH base AS (
	SELECT
		t.ID_client,
		t.Sum_payment,
		t.date_new,
    CASE
		WHEN c.Age IS NULL THEN 'NA'
        WHEN c.Age < 20 THEN '0-19'
        WHEN c.Age BETWEEN 20 AND 29 THEN '20-29'
        WHEN c.Age BETWEEN 30 AND 39 THEN '30-39'
        WHEN c.Age BETWEEN 40 AND 49 THEN '40-49'
        WHEN c.Age BETWEEN 50 AND 59 THEN '50-59'
        WHEN c.Age BETWEEN 60 AND 69 THEN '60-69'
        WHEN c.Age BETWEEN 70 AND 79 THEN '70-79'
        ELSE '80+'
        END AS age_group
FROM transactions t
LEFT JOIN customers c ON c.Id_client = t.ID_client
WHERE t.date_new >= '2015-06-01' AND t.date_new <  '2016-06-01'
),
year_totals AS (
	SELECT
		COUNT(*)                  AS ops_year,        -- все операции за период
		SUM(Sum_payment)          AS amount_year,     -- вся сумма за период
		COUNT(DISTINCT ID_client) AS clients_year     -- все клиенты за период
    FROM base),
group_agg AS (
	SELECT
		age_group,
		COUNT(*)                    AS ops_group,      -- кол-во операций в группе
		SUM(Sum_payment)            AS amount_group,   -- сумма операций в группе
		SUM(Sum_payment) / COUNT(*) AS avg_check_group,
		COUNT(DISTINCT ID_client)   AS clients_group
    FROM base
    GROUP BY age_group)
SELECT
	g.age_group,
    g.ops_group,
    g.amount_group,
    g.avg_check_group,
    g.clients_group,
    g.ops_group    / yt.ops_year        AS share_ops_year,       -- % операций группы
    g.amount_group / yt.amount_year     AS share_amount_year,    -- % суммы группы
    g.clients_group / yt.clients_year   AS share_clients_year    -- % клиентов группы
FROM group_agg g
CROSS JOIN year_totals yt
ORDER BY g.age_group;


WITH base AS (
	SELECT
		t.ID_client,
		t.Sum_payment,
		t.date_new,
    CASE
		WHEN c.Age IS NULL THEN 'NA'
		WHEN c.Age < 20 THEN '0-19'
        WHEN c.Age BETWEEN 20 AND 29 THEN '20-29'
        WHEN c.Age BETWEEN 30 AND 39 THEN '30-39'
        WHEN c.Age BETWEEN 40 AND 49 THEN '40-49'
        WHEN c.Age BETWEEN 50 AND 59 THEN '50-59'
        WHEN c.Age BETWEEN 60 AND 69 THEN '60-69'
        WHEN c.Age BETWEEN 70 AND 79 THEN '70-79'
        ELSE '80+'
        END AS age_group,
	CASE
		WHEN t.date_new BETWEEN '2015-06-01' AND '2015-08-31' THEN '2015Q3'
        WHEN t.date_new BETWEEN '2015-09-01' AND '2015-11-30' THEN '2015Q4'
        WHEN t.date_new BETWEEN '2015-12-01' AND '2016-02-29' THEN '2016Q1'
        WHEN t.date_new BETWEEN '2016-03-01' AND '2016-05-31' THEN '2016Q2'
        END AS quarter
FROM transactions t
LEFT JOIN customers c ON c.Id_client = t.ID_client
WHERE t.date_new >= '2015-06-01' AND t.date_new <  '2016-06-01'),
quarter_totals AS (
	SELECT
		quarter,
		COUNT(*)                    AS ops_quarter,         -- операции в квартале
		SUM(Sum_payment)            AS amount_quarter,      -- сумма в квартале
		COUNT(DISTINCT ID_client)   AS clients_quarter      -- клиенты в квартале
    FROM base
    GROUP BY quarter)
SELECT
	b.quarter,
    b.age_group,
    COUNT(*)                              AS ops_group_quarter,          -- к-во операций в группе за квартал
    SUM(b.Sum_payment)                    AS amount_group_quarter,       -- сумма в группе за квартал
    SUM(b.Sum_payment) / COUNT(*)         AS avg_check_group_quarter,    -- средний чек в группе за квартал
    COUNT(DISTINCT b.ID_client)           AS clients_group_quarter,      -- клиенты группы в квартале
    COUNT(*) / qt.ops_quarter             AS share_ops_quarter,          -- % операций группы в квартале
    SUM(b.Sum_payment) / qt.amount_quarter AS share_amount_quarter,      -- % суммы группы в квартале
    COUNT(DISTINCT b.ID_client) / qt.clients_quarter AS share_clients_quarter -- % клиентов группы в квартале
FROM base b
JOIN quarter_totals qt ON qt.quarter = b.quarter
GROUP BY b.quarter, b.age_group
ORDER BY b.quarter, b.age_group;