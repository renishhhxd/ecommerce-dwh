-- Gold layer: fact tables of the star schema

-- fact_sales: grain = one row per order item
CREATE OR REPLACE TABLE workspace.gold.fact_sales AS
WITH latest_review AS (
    SELECT order_id, review_score
    FROM (
        SELECT order_id, review_score,
               ROW_NUMBER() OVER (
                   PARTITION BY order_id
                   ORDER BY review_creation_date DESC NULLS LAST,
                            review_answer_timestamp DESC NULLS LAST
               ) AS rn
        FROM workspace.silver.order_reviews
    )
    WHERE rn = 1
)
SELECT
    oi.order_id,
    oi.order_item_id,
    xxhash64(c.customer_unique_id)                                              AS customer_key,
    xxhash64(oi.product_id)                                                     AS product_key,
    xxhash64(oi.seller_id)                                                      AS seller_key,
    CAST(date_format(o.order_purchase_timestamp,      'yyyyMMdd') AS INT)       AS purchase_date_key,
    CAST(date_format(o.order_delivered_customer_date, 'yyyyMMdd') AS INT)       AS delivered_date_key,
    CAST(date_format(o.order_estimated_delivery_date, 'yyyyMMdd') AS INT)       AS estimated_delivery_date_key,
    o.order_status,
    oi.price,
    oi.freight_value,
    oi.price + oi.freight_value                                                 AS total_item_amount,
    datediff(CAST(o.order_delivered_customer_date AS DATE),
             CAST(o.order_purchase_timestamp AS DATE))                          AS delivery_days,
    datediff(CAST(o.order_delivered_customer_date AS DATE),
             CAST(o.order_estimated_delivery_date AS DATE))                     AS delivery_delay_days,
    (o.order_status = 'delivered' AND o.order_delivered_customer_date IS NULL)  AS is_delivery_date_missing,
    r.review_score
FROM workspace.silver.order_items oi
JOIN workspace.silver.orders     o ON oi.order_id    = o.order_id
JOIN workspace.silver.customers  c ON o.customer_id  = c.customer_id
LEFT JOIN latest_review          r ON oi.order_id    = r.order_id;

-- fact_payments: grain = one row per payment
CREATE OR REPLACE TABLE workspace.gold.fact_payments AS
SELECT
    p.order_id,
    p.payment_sequential,
    xxhash64(c.customer_unique_id)                                        AS customer_key,
    CAST(date_format(o.order_purchase_timestamp, 'yyyyMMdd') AS INT)      AS purchase_date_key,
    p.payment_type,
    p.payment_installments,
    p.payment_value
FROM workspace.silver.order_payments p
JOIN workspace.silver.orders    o ON p.order_id   = o.order_id
JOIN workspace.silver.customers c ON o.customer_id = c.customer_id;

-- fact_orders: grain = one row per order (children are aggregated BEFORE joining to avoid fan-out)
CREATE OR REPLACE TABLE workspace.gold.fact_orders AS
WITH items AS (
    SELECT order_id,
           COUNT(*)            AS items_count,
           SUM(price)          AS items_revenue,
           SUM(freight_value)  AS freight_total
    FROM workspace.silver.order_items
    GROUP BY order_id
),
pay AS (
    SELECT order_id,
           SUM(payment_value)        AS payment_total,
           COUNT(*)                  AS payment_count,
           MAX(payment_installments) AS max_installments
    FROM workspace.silver.order_payments
    GROUP BY order_id
),
main_pay AS (
    SELECT order_id, payment_type AS main_payment_type
    FROM (
        SELECT order_id, payment_type,
               ROW_NUMBER() OVER (PARTITION BY order_id
                                  ORDER BY payment_value DESC, payment_sequential) AS rn
        FROM workspace.silver.order_payments
    )
    WHERE rn = 1
),
rev AS (
    SELECT order_id, review_score
    FROM (
        SELECT order_id, review_score,
               ROW_NUMBER() OVER (PARTITION BY order_id
                                  ORDER BY review_creation_date DESC NULLS LAST,
                                           review_answer_timestamp DESC NULLS LAST) AS rn
        FROM workspace.silver.order_reviews
    )
    WHERE rn = 1
)
SELECT
    o.order_id,
    xxhash64(c.customer_unique_id)                                              AS customer_key,
    CAST(date_format(o.order_purchase_timestamp,      'yyyyMMdd') AS INT)       AS purchase_date_key,
    CAST(date_format(o.order_delivered_customer_date, 'yyyyMMdd') AS INT)       AS delivered_date_key,
    o.order_status,
    COALESCE(i.items_count, 0)                                                  AS items_count,
    i.items_revenue,
    i.freight_total,
    i.items_revenue + i.freight_total                                           AS order_total,
    pay.payment_total,
    pay.payment_count,
    pay.max_installments,
    mp.main_payment_type,
    r.review_score,
    datediff(CAST(o.order_delivered_customer_date AS DATE),
             CAST(o.order_purchase_timestamp AS DATE))                          AS delivery_days,
    datediff(CAST(o.order_delivered_customer_date AS DATE),
             CAST(o.order_estimated_delivery_date AS DATE))                     AS delivery_delay_days,
    (o.order_status = 'delivered' AND o.order_delivered_customer_date IS NULL)  AS is_delivery_date_missing
FROM workspace.silver.orders o
JOIN workspace.silver.customers c ON o.customer_id = c.customer_id
LEFT JOIN items    i  ON o.order_id = i.order_id
LEFT JOIN pay         ON o.order_id = pay.order_id
LEFT JOIN main_pay mp ON o.order_id = mp.order_id
LEFT JOIN rev      r  ON o.order_id = r.order_id;