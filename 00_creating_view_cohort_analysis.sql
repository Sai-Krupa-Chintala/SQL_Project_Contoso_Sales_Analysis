CREATE VIEW cohort_analysis AS
WITH customer_revenue AS(
	SELECT
		S.orderkey,
		s.customerkey,
		c.givenname,
		c.surname,
		c.age,
		c.continent,
		s.orderdate,
		SUM(s.quantity * s.netprice * s.exchangerate) AS net_revenue,
		COUNT(orderkey) AS total_orders
		FROM
			sales s
		LEFT JOIN
			customer c 
			ON s.customerkey = c.customerkey
		GROUP BY 
			S.orderkey,
			s.customerkey,
			c.givenname,
			c.surname,
			c.age,
			c.continent,
			s.orderdate
)
SELECT
	cr.*,
	MIN(cr.orderdate) OVER (PARTITION BY cr.customerkey) AS first_purchase_date,
	EXTRACT(YEAR FROM MIN(cr.orderdate) OVER (PARTITION BY cr.customerkey)) AS cohort_year 
FROM customer_revenue cr
