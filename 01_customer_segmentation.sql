WITH customer_ltv AS(
SELECT
	customerkey,
	full_name,
	SUM(net_revenue) AS total_LTV
FROM cohort_analysis
GROUP BY 
	customerkey,
	full_Name
),
 customer_segments AS(
	SELECT
		PERCENTILE_CONT(0.25) WITHIN GROUP(ORDER BY total_LTV) AS ltv_25th_percentile,
		PERCENTILE_CONT(0.75) WITHIN GROUP(ORDER BY total_LTV) AS ltv_75th_percentile
	FROM customer_ltv
),
 segment_values AS (
 	SELECT
		cl.customerkey,
		cl.full_name,
		cl.total_LTV,
		CASE 
			 WHEN cl.total_LTV < cg.ltv_25th_percentile THEN '01 - low_value'
			 WHEN cl.total_LTV <= cg.ltv_75th_percentile THEN '02 - mid_value'
			 ELSE  '03 - high_value'
		END AS customer_segment
		FROM 
			customer_ltv cl,
			customer_segments cg
)
SELECT
	customer_segment,
	SUM(total_LTV) AS total_LTV,
	COUNT(customerkey) AS customer_count,
	SUM(total_LTV) / COUNT(customerkey) AS average_LTV
FROM segment_values
GROUP BY
	customer_segment;