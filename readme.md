# Contoso Sales Analysis

**SQL Project | PostgreSQL | Customer Intelligence | Cohort Analysis**

An end-to-end SQL analysis of the Contoso retail dataset, exploring customer lifetime value, cohort revenue patterns, and retention behavior. This project builds a reusable analytical view and answers four core business questions using advanced PostgreSQL techniques.

🔗 **[View Live Dashboard](https://sai-krupa-chintala.github.io/SQL_Project_Contoso_Sales_Analysis/)**

---

## Background

Contoso is a fictional global retail company whose dataset is widely used for business intelligence practice. This project simulates the work of a data analyst tasked with understanding customer behavior across a multi-year transaction history.

The analysis begins by engineering a foundational `cohort_analysis` view, then progressively layers complexity to answer strategic business questions around customer value, revenue trends, and churn.

**Four questions this project answers:**

1. Who are our most valuable customers, and how do we segment them?
2. How do customer cohorts generate revenue in their first year?
3. Which customers are active versus churned by cohort?
4. How can the underlying query be optimized for production performance?

---

## Tools Used

| Tool | Purpose |
|---|---|
| PostgreSQL | All querying, view creation, and analysis |
| VS Code | Query development and version control |
| Git / GitHub | Source control and repository management |
| GitHub Pages | Live dashboard deployment |
| Python (Matplotlib) | Chart generation for README visualizations |

---

## Project Structure

```
contoso-sales-analysis/
│
├── 00_creating_view_cohort_analysis.sql   # Foundational view
├── 01_customer_segmentation.sql           # LTV-based customer tiers
├── 02_cohort_revenue.sql                  # Revenue by cohort year
├── 03_retention_analysis.sql             # Active vs churned customers
├── 04_optimizing_query.sql               # Query performance tuning
│
├── assets/
│   ├── chart1_segmentation.png
│   ├── chart2_cohort.png
│   └── chart3_retention.png
│
├── index.html                             # Interactive dashboard
└── README.md
```

---

## How I Used SQL

This project is structured around progressive query complexity. The foundational view (`cohort_analysis`) handles all data enrichment once, so each analytical query stays clean and focused. Rather than repeating joins and date logic across files, the view acts as a single source of truth.

**Complexity progression across files:**

- `00` — Multi-table JOINs, window functions, date extraction, view creation
- `01` — Three-layer CTEs, statistical percentiles (`PERCENTILE_CONT`), conditional segmentation
- `02` — Cohort filtering with `WHERE orderdate = first_purchase_date`, aggregate ratios
- `03 + 04` — `ROW_NUMBER()` deduplication, interval-based churn logic, window aggregation for percentages, view optimization

---

## Analysis

### File 00: Creating the Cohort Analysis View

**`00_creating_view_cohort_analysis.sql`**

This file creates the foundational `cohort_analysis` view used across all subsequent queries. It combines sales and customer tables with enriched fields including customer demographics, per-order revenue, first purchase date (via window function), and cohort year.

```sql
CREATE VIEW cohort_analysis AS
WITH customer_revenue AS (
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
        customer c ON s.customerkey = c.customerkey
    GROUP BY
        S.orderkey, s.customerkey, c.givenname,
        c.surname, c.age, c.continent, s.orderdate
)
SELECT
    cr.*,
    MIN(cr.orderdate) OVER (PARTITION BY cr.customerkey) AS first_purchase_date,
    EXTRACT(YEAR FROM MIN(cr.orderdate) OVER (PARTITION BY cr.customerkey)) AS cohort_year
FROM customer_revenue cr
```

**Key techniques:** `MIN() OVER(PARTITION BY)` to assign each customer their earliest order date without collapsing rows, `EXTRACT(YEAR FROM ...)` for cohort assignment, and `LEFT JOIN` to retain all sales records even if customer data is missing.

---

### Query 01: Customer Segmentation by Lifetime Value

**`01_customer_segmentation.sql`**

**Business Question:** Who are our most valuable customers?

Segments all customers into three tiers (High, Mid, Low value) using the 25th and 75th percentiles of total lifetime value. Uses a three-CTE pipeline to cleanly separate the LTV calculation, threshold computation, and final segmentation logic.

```sql
WITH customer_ltv AS (
    SELECT
        customerkey,
        full_name,
        SUM(net_revenue) AS total_LTV
    FROM cohort_analysis
    GROUP BY customerkey, full_Name
),
customer_segments AS (
    SELECT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_LTV) AS ltv_25th_percentile,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_LTV) AS ltv_75th_percentile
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
            ELSE '03 - high_value'
        END AS customer_segment
    FROM customer_ltv cl, customer_segments cg
)
SELECT
    customer_segment,
    SUM(total_LTV)                          AS total_LTV,
    COUNT(customerkey)                      AS customer_count,
    SUM(total_LTV) / COUNT(customerkey)     AS average_LTV
FROM segment_values
GROUP BY customer_segment;
```

**Result:**

| Segment | Total LTV | Customers | Avg LTV |
|---|---|---|---|
| High Value (top 25%) | $135.4M | 12,372 | $10,946 |
| Mid Value (25-75%) | $66.6M | 24,743 | $2,693 |
| Low Value (bottom 25%) | $4.3M | 12,372 | $351 |

![Customer Segmentation Chart](assets\chart1_segmentation.png)

> **Finding:** High-value customers generate **31x more revenue per person** than low-value customers. The mid-value segment (24,743 customers) represents the largest opportunity for upsell and retention campaigns.

---

### Query 02: Cohort Revenue Analysis

**`02_cohort_revenue.sql`**

**Business Question:** How do customer cohorts generate revenue over time?

Groups customers by year of first purchase and measures the revenue generated on that first order. Filters strictly to `orderdate = first_purchase_date` to capture true acquisition-period spending behavior.

```sql
SELECT
    cohort_year,
    COUNT(DISTINCT customerkey)                             AS total_customers,
    SUM(net_revenue)                                        AS total_net_revenue,
    SUM(net_revenue) / COUNT(DISTINCT customerkey)         AS customer_revenue
FROM cohort_analysis
WHERE orderdate = first_purchase_date
GROUP BY
    cohort_year
ORDER BY
    cohort_year;
```

**Result:**

| Cohort Year | Customers | Total Revenue | Avg Rev / Customer |
|---|---|---|---|
| 2015 | 2,825 | $7.2M | $2,565 |
| 2016 | 3,397 | $9.8M | $2,896 |
| 2017 | 4,068 | $11.8M | $2,894 |
| 2018 | 7,446 | $19.8M | $2,656 |
| 2019 | 7,755 | $22.2M | $2,868 |
| 2020 | 3,031 | $7.1M | $2,329 |
| 2021 | 4,663 | $12.0M | $2,568 |
| 2022 | 9,010 | $21.5M | $2,387 |
| 2023 | 5,890 | $12.9M | $2,189 |
| 2024 | 1,402 | $2.8M | $1,972 |

![Cohort Revenue Chart](assets\chart2_cohort.png)

> **Finding:** 2019 and 2022 are the highest-volume cohorts by both customer count and total revenue. However, average revenue per customer has declined steadily from $2,896 (2016) to $1,972 (2024), signaling a drop in first-order engagement among newer customers.

---

### Queries 03 + 04: Retention Analysis and Query Optimization

**`03_retention_analysis.sql` + `04_optimizing_query.sql`**

**Business Question:** Which customers are active vs churned, and how can this run efficiently at scale?

First, the view is rebuilt using `CREATE OR REPLACE VIEW` with performance improvements: switching from `LEFT JOIN` to `INNER JOIN`, reducing `GROUP BY` columns, and using `MAX()` aggregates to collapse demographic fields. This cut execution time from **200ms to 160ms (20% reduction)**.

The retention query uses `ROW_NUMBER()` to isolate each customer's most recent purchase, applies a 6-month inactivity threshold to classify churn, and uses a window `SUM()` to compute cohort-level percentages in a single pass.

```sql
-- Optimized view rebuild (03)
CREATE OR REPLACE VIEW cohort_analysis AS
WITH customer_revenue AS (
    SELECT
        s.customerkey,
        MAX(c.givenname)  AS givenname,
        MAX(c.surname)    AS surname,
        MAX(c.age)        AS age,
        MAX(c.continent)  AS continent,
        s.orderdate,
        SUM(s.quantity::double precision * s.netprice * s.exchangerate) AS net_revenue,
        COUNT(s.orderkey) AS total_orders
    FROM
        sales s
    INNER JOIN customer c ON s.customerkey = c.customerkey
    GROUP BY s.orderdate, s.customerkey
)
SELECT
    customerkey,
    CONCAT(TRIM(BOTH FROM givenname), ' ', TRIM(BOTH FROM surname)) AS full_name,
    age, continent, orderdate, net_revenue, total_orders,
    MIN(orderdate) OVER (PARTITION BY customerkey) AS first_purchase_date,
    EXTRACT(YEAR FROM MIN(orderdate) OVER (PARTITION BY customerkey)) AS cohort_year
FROM customer_revenue cr;
```

```sql
-- Retention query (04)
WITH customer_last_purchase AS (
    SELECT
        customerkey, full_name, orderdate,
        ROW_NUMBER() OVER (PARTITION BY customerkey ORDER BY orderdate DESC) AS rn,
        first_purchase_date, cohort_year
    FROM cohort_analysis
),
churned_customers AS (
    SELECT
        customerkey, full_name, first_purchase_date,
        orderdate AS last_purchase_date,
        CASE
            WHEN orderdate < (SELECT MAX(orderdate) FROM sales) - INTERVAL '6 months'
            THEN 'Churned'
            ELSE 'Active'
        END AS customer_status,
        cohort_year
    FROM customer_last_purchase
    WHERE rn = 1
        AND first_purchase_date < (SELECT MAX(orderdate) FROM sales) - INTERVAL '6 months'
)
SELECT
    cohort_year,
    customer_status,
    COUNT(customerkey)                                          AS num_customers,
    SUM(COUNT(customerkey)) OVER (PARTITION BY cohort_year)    AS total_customers,
    ROUND(COUNT(customerkey) /
        SUM(COUNT(customerkey)) OVER (PARTITION BY cohort_year), 2) AS status_percentage
FROM churned_customers
GROUP BY cohort_year, customer_status;
```

**Result (sample):**

| Cohort Year | Status | Customers | % of Cohort |
|---|---|---|---|
| 2015 | Active | 237 | 8% |
| 2015 | Churned | 2,588 | 92% |
| 2019 | Active | 687 | 9% |
| 2019 | Churned | 7,068 | 91% |
| 2022 | Active | 937 | 10% |
| 2022 | Churned | 8,073 | 90% |

![Retention Analysis Chart](assets\chart3_retention.png)

> **Finding:** Churn rates are consistent at **90-92% across all cohorts** from 2015 to 2023. The rate barely improves over time, which suggests the churn challenge is structural, not cohort-specific. The 2022 cohort produced the highest absolute count of active customers (937) due to its large size.

---

## What I Learned

**SQL techniques applied in this project:**

- Building reusable analytical views to avoid repeating complex join logic across queries
- Using `PERCENTILE_CONT` with `WITHIN GROUP` for data-driven customer segmentation instead of arbitrary thresholds
- Applying `ROW_NUMBER() OVER(PARTITION BY)` to isolate the most recent row per customer without subquery duplication
- Computing group percentages in a single query pass using `SUM() OVER(PARTITION BY)` as a window denominator
- Measuring and improving query performance by switching join types and reducing GROUP BY column count

**Analytical thinking:**

- Separating acquisition revenue (first purchase only) from lifetime revenue to avoid conflating cohort size with customer quality
- Recognizing that a consistent churn rate across cohorts points to a product or retention system problem, not a targeting problem
- Using percentile-based segmentation to make thresholds self-adjusting as the customer base grows

---

## Key Insights

| # | Finding | Implication |
|---|---|---|
| 1 | High-value customers (12,372) generate 31x more revenue per person than low-value | Retention spend on top 25% has outsized ROI |
| 2 | 2022 cohort is the largest with 9,010 new customers | Strong acquisition, but avg spend declined to $2,387 |
| 3 | Avg first-purchase revenue declined from $2,896 (2016) to $1,972 (2024) | Newer customers are less engaged at acquisition |
| 4 | Churn rate is 90-92% across every cohort from 2015-2023 | Churn is structural, not a cohort quality issue |
| 5 | Only 8-10% of customers remain active 6+ months after first purchase | Re-engagement campaigns have a large addressable audience |
| 6 | Query optimization reduced execution time 20% (200ms to 160ms) | INNER JOIN and reduced GROUP BY columns improve view performance |

---

## Conclusion

This project demonstrates how a single well-engineered SQL view can power multiple analytical layers cleanly. The `cohort_analysis` view handles all complexity once, allowing each business question to be answered with focused, readable queries.

The consistent 90%+ churn rate across all cohorts is the most actionable finding: it signals that re-engagement and post-purchase nurture programs should be a priority regardless of which cohort is targeted. Pairing this with the LTV segmentation data allows marketing teams to prioritize high-ROI outreach rather than treating all churned customers equally.

**Recommended next steps based on the data:**
- Build a 30/60/90-day re-engagement email sequence targeting churned mid-value customers
- Investigate why the 2016 cohort had the highest average first-purchase value ($2,896) compared to recent cohorts
- Add product category breakdowns to the view to identify which categories drive high-value customer behavior

---

*Built with PostgreSQL, Python (Matplotlib), and GitHub Pages*
*[LinkedIn](https://linkedin.com/in/saikrupachintala) | [GitHub](https://github.com/Sai-Krupa-Chintala)*