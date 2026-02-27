DROP VIEW cohort_analysis;

CREATE OR REPLACE VIEW cohort_analysis AS 
WITH customer_revenue AS (
	SELECT
		s.customerkey,
		MAX(c.givenname) AS givenname,
		MAX(c.surname) AS surname,
		MAX(c.age) AS age,
		MAX(c.continent) AS continent,
		s.orderdate,
		sum(s.quantity::double PRECISION * s.netprice * s.exchangerate) AS net_revenue,
		count(s.orderkey) AS total_orders
	FROM
		sales s
	INNER JOIN customer c ON
		s.customerkey = c.customerkey
	GROUP BY
		s.orderdate,
		s.customerkey
)
 SELECT
	customerkey,
	concat(TRIM(BOTH FROM givenname), ' ', TRIM(BOTH FROM surname)) AS full_name,
	age,
	continent,
	orderdate,
	net_revenue,
	total_orders,
	min(orderdate) OVER (
		PARTITION BY customerkey
	) AS first_purchase_date,
	EXTRACT(YEAR FROM min(orderdate) OVER (PARTITION BY customerkey)) AS cohort_year
FROM
	customer_revenue cr;