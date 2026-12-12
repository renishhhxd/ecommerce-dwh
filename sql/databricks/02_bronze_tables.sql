

-- Bronze layer: loads the raw CSV files into tables (all columns kept as text, plus load timestamp)

CREATE OR REPLACE TABLE workspace.bronze.customers AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/customers.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.sellers AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/sellers.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.products AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/products.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.product_category_translation AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/product_category_translation.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.orders AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/orders.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.order_items AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/order_items.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.order_payments AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/order_payments.csv',
                format => 'csv', header => true, inferColumnTypes => false);

CREATE OR REPLACE TABLE workspace.bronze.order_reviews AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/order_reviews.csv',
                format => 'csv', header => true, inferColumnTypes => false,
                multiLine => true, escape => '"');

CREATE OR REPLACE TABLE workspace.bronze.geolocation AS
SELECT *, current_timestamp() AS _ingested_at
FROM read_files('/Volumes/workspace/bronze/raw_files/geolocation.csv',
                format => 'csv', header => true, inferColumnTypes => false);