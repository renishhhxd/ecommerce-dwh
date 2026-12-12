-- Gold layer: dimension tables of the star schema

-- dim_customer: one row per real person (customer_unique_id), latest city and state
CREATE OR REPLACE TABLE workspace.gold.dim_customer AS
WITH cust_orders AS (
    SELECT c.customer_unique_id, c.customer_id, c.customer_zip_code_prefix,
           c.customer_city, c.customer_state, o.order_purchase_timestamp
    FROM workspace.silver.customers c
    LEFT JOIN workspace.silver.orders o ON c.customer_id = o.customer_id
),
latest AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY customer_unique_id
               ORDER BY order_purchase_timestamp DESC NULLS LAST, customer_id
           ) AS rn
    FROM cust_orders
),
agg AS (
    SELECT customer_unique_id,
           COUNT(DISTINCT customer_id)     AS total_orders,
           MIN(order_purchase_timestamp)   AS first_order_date,
           MAX(order_purchase_timestamp)   AS last_order_date
    FROM cust_orders
    GROUP BY customer_unique_id
)
SELECT
    xxhash64(l.customer_unique_id) AS customer_key,
    l.customer_unique_id,
    l.customer_city,
    l.customer_state,
    l.customer_zip_code_prefix     AS zip_code_prefix,
    g.latitude,
    g.longitude,
    a.total_orders,
    a.first_order_date,
    a.last_order_date
FROM latest l
JOIN agg a ON l.customer_unique_id = a.customer_unique_id
LEFT JOIN workspace.silver.geolocation g ON l.customer_zip_code_prefix = g.zip_code_prefix
WHERE l.rn = 1;

-- dim_product
CREATE OR REPLACE TABLE workspace.gold.dim_product AS
SELECT
    xxhash64(product_id)             AS product_key,
    product_id,
    product_category_english         AS category,
    product_category_name            AS category_portuguese,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm,
    product_length_cm * product_height_cm * product_width_cm AS volume_cm3
FROM workspace.silver.products;

-- dim_seller
CREATE OR REPLACE TABLE workspace.gold.dim_seller AS
SELECT
    xxhash64(s.seller_id)       AS seller_key,
    s.seller_id,
    s.seller_city,
    s.seller_state,
    s.seller_zip_code_prefix    AS zip_code_prefix,
    g.latitude,
    g.longitude
FROM workspace.silver.sellers s
LEFT JOIN workspace.silver.geolocation g
       ON s.seller_zip_code_prefix = g.zip_code_prefix;

-- dim_date: one row per calendar day, 2016 to 2018
CREATE OR REPLACE TABLE workspace.gold.dim_date AS
SELECT
    CAST(date_format(d, 'yyyyMMdd') AS INT)   AS date_key,
    d                                          AS full_date,
    year(d)                                    AS year,
    quarter(d)                                 AS quarter,
    month(d)                                   AS month,
    date_format(d, 'MMMM')                     AS month_name,
    day(d)                                     AS day_of_month,
    weekofyear(d)                              AS week_of_year,
    dayofweek(d)                               AS day_of_week,
    date_format(d, 'EEEE')                     AS day_name,
    dayofweek(d) IN (1, 7)                     AS is_weekend
FROM (
    SELECT explode(sequence(DATE'2016-01-01', DATE'2018-12-31', INTERVAL 1 DAY)) AS d
);