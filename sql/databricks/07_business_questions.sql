-- Business questions answered from the gold layer

-- Q1: Monthly revenue
SELECT d.year, d.month,
       COUNT(DISTINCT f.order_id)  AS orders,
       ROUND(SUM(f.price), 2)      AS revenue
FROM workspace.gold.fact_sales f
JOIN workspace.gold.dim_date d ON f.purchase_date_key = d.date_key
WHERE f.order_status NOT IN ('canceled', 'unavailable')
GROUP BY d.year, d.month
ORDER BY d.year, d.month;

-- Q2: Does late delivery hurt review scores?
SELECT
    CASE
        WHEN delivery_delay_days <= 0 THEN '1. on time or early'
        WHEN delivery_delay_days <= 7 THEN '2. late 1-7 days'
        ELSE '3. late 8+ days'
    END AS delivery_status,
    COUNT(*)                       AS orders,
    ROUND(AVG(review_score), 2)    AS avg_review_score
FROM workspace.gold.fact_orders
WHERE order_status = 'delivered'
  AND delivery_delay_days IS NOT NULL
  AND review_score IS NOT NULL
GROUP BY 1
ORDER BY 1;

-- Q3: How do customers pay?
SELECT payment_type,
       COUNT(*)                                                  AS payments,
       ROUND(SUM(payment_value), 2)                              AS total_value,
       ROUND(100.0 * SUM(payment_value) / SUM(SUM(payment_value)) OVER (), 1) AS pct_of_value
FROM workspace.gold.fact_payments
GROUP BY payment_type
ORDER BY total_value DESC;

-- Q4: Do customers come back?
SELECT
    CASE WHEN total_orders = 1 THEN 'one order' ELSE 'repeat customer' END AS customer_type,
    COUNT(*)                                                               AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                     AS pct
FROM workspace.gold.dim_customer
GROUP BY 1;