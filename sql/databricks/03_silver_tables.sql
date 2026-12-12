-- Silver layer: cleans bronze data, converts text columns to proper types

-- silver.customers
CREATE OR REPLACE TABLE workspace.silver.customers AS
SELECT
    trim(customer_id)                      AS customer_id,
    trim(customer_unique_id)               AS customer_unique_id,
    lpad(trim(customer_zip_code_prefix), 5, '0') AS customer_zip_code_prefix,
    lower(trim(customer_city))             AS customer_city,
    upper(trim(customer_state))            AS customer_state,
    _ingested_at
FROM workspace.bronze.customers;

-- silver.sellers
CREATE OR REPLACE TABLE workspace.silver.sellers AS
SELECT
    trim(seller_id)                        AS seller_id,
    lpad(trim(seller_zip_code_prefix), 5, '0') AS seller_zip_code_prefix,
    lower(trim(seller_city))               AS seller_city,
    upper(trim(seller_state))              AS seller_state,
    _ingested_at
FROM workspace.bronze.sellers;

-- silver.orders: date strings become timestamps
CREATE OR REPLACE TABLE workspace.silver.orders AS
SELECT
    trim(order_id)                                          AS order_id,
    trim(customer_id)                                       AS customer_id,
    lower(trim(order_status))                               AS order_status,
    try_cast(order_purchase_timestamp      AS TIMESTAMP)    AS order_purchase_timestamp,
    try_cast(order_approved_at             AS TIMESTAMP)    AS order_approved_at,
    try_cast(order_delivered_carrier_date  AS TIMESTAMP)    AS order_delivered_carrier_date,
    try_cast(order_delivered_customer_date AS TIMESTAMP)    AS order_delivered_customer_date,
    try_cast(order_estimated_delivery_date AS TIMESTAMP)    AS order_estimated_delivery_date,
    _ingested_at
FROM workspace.bronze.orders;

-- silver.order_items
CREATE OR REPLACE TABLE workspace.silver.order_items AS
SELECT
    trim(order_id)                                  AS order_id,
    try_cast(order_item_id AS INT)                  AS order_item_id,
    trim(product_id)                                AS product_id,
    trim(seller_id)                                 AS seller_id,
    try_cast(shipping_limit_date AS TIMESTAMP)      AS shipping_limit_date,
    try_cast(price AS DECIMAL(10,2))                AS price,
    try_cast(freight_value AS DECIMAL(10,2))        AS freight_value,
    _ingested_at
FROM workspace.bronze.order_items;

-- silver.order_payments
CREATE OR REPLACE TABLE workspace.silver.order_payments AS
SELECT
    trim(order_id)                                  AS order_id,
    try_cast(payment_sequential AS INT)             AS payment_sequential,
    lower(trim(payment_type))                       AS payment_type,
    try_cast(payment_installments AS INT)           AS payment_installments,
    try_cast(payment_value AS DECIMAL(10,2))        AS payment_value,
    _ingested_at
FROM workspace.bronze.order_payments;

-- silver.products: adds English category names, fixes the "lenght" typo
CREATE OR REPLACE TABLE workspace.silver.products AS
SELECT
    trim(p.product_id)                                   AS product_id,
    trim(p.product_category_name)                        AS product_category_name,
    COALESCE(trim(t.product_category_name_english),
             trim(p.product_category_name),
             'unknown')                                  AS product_category_english,
    try_cast(p.product_name_lenght        AS INT)        AS product_name_length,
    try_cast(p.product_description_lenght AS INT)        AS product_description_length,
    try_cast(p.product_photos_qty         AS INT)        AS product_photos_qty,
    try_cast(p.product_weight_g           AS INT)        AS product_weight_g,
    try_cast(p.product_length_cm          AS INT)        AS product_length_cm,
    try_cast(p.product_height_cm          AS INT)        AS product_height_cm,
    try_cast(p.product_width_cm           AS INT)        AS product_width_cm,
    p._ingested_at
FROM workspace.bronze.products p
LEFT JOIN workspace.bronze.product_category_translation t
       ON trim(p.product_category_name) = trim(t.product_category_name);

-- silver.order_reviews: removes exact duplicates, keeps the latest answer
CREATE OR REPLACE TABLE workspace.silver.order_reviews AS
SELECT review_id, order_id, review_score, review_comment_title,
       review_comment_message, review_creation_date, review_answer_timestamp, _ingested_at
FROM (
    SELECT
        trim(review_id)                                       AS review_id,
        trim(order_id)                                        AS order_id,
        try_cast(review_score AS INT)                         AS review_score,
        nullif(trim(review_comment_title), '')                AS review_comment_title,
        nullif(trim(review_comment_message), '')              AS review_comment_message,
        try_cast(review_creation_date AS TIMESTAMP)           AS review_creation_date,
        try_cast(review_answer_timestamp AS TIMESTAMP)        AS review_answer_timestamp,
        _ingested_at,
        ROW_NUMBER() OVER (
            PARTITION BY trim(review_id), trim(order_id)
            ORDER BY try_cast(review_answer_timestamp AS TIMESTAMP) DESC
        ) AS rn
    FROM workspace.bronze.order_reviews
)
WHERE rn = 1;

-- silver.geolocation: one row per zip code (average coordinates, most common city)
CREATE OR REPLACE TABLE workspace.silver.geolocation AS
WITH city_counts AS (
    SELECT
        lpad(trim(geolocation_zip_code_prefix), 5, '0') AS zip_code_prefix,
        lower(trim(geolocation_city))                   AS city,
        upper(trim(geolocation_state))                  AS state,
        COUNT(*)                                        AS cnt
    FROM workspace.bronze.geolocation
    GROUP BY 1, 2, 3
),
top_city AS (
    SELECT zip_code_prefix, city, state,
           ROW_NUMBER() OVER (PARTITION BY zip_code_prefix ORDER BY cnt DESC, city) AS rn
    FROM city_counts
),
coords AS (
    SELECT
        lpad(trim(geolocation_zip_code_prefix), 5, '0') AS zip_code_prefix,
        AVG(try_cast(geolocation_lat AS DOUBLE))        AS latitude,
        AVG(try_cast(geolocation_lng AS DOUBLE))        AS longitude,
        COUNT(*)                                        AS source_rows
    FROM workspace.bronze.geolocation
    GROUP BY 1
)
SELECT c.zip_code_prefix, t.city, t.state, c.latitude, c.longitude, c.source_rows
FROM coords c
JOIN top_city t
  ON c.zip_code_prefix = t.zip_code_prefix AND t.rn = 1;