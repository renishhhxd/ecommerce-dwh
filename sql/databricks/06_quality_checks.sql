-- Quality checks: every row must say PASS (reconciles gold against silver)

SELECT 'dim_customer: unique keys' AS check_name,
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.dim_customer) = (SELECT COUNT(DISTINCT customer_key) FROM workspace.gold.dim_customer) THEN 'PASS' ELSE 'FAIL' END AS result
UNION ALL SELECT 'dim_customer: orders add up to silver',
  CASE WHEN (SELECT SUM(total_orders) FROM workspace.gold.dim_customer) = (SELECT COUNT(*) FROM workspace.silver.orders) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'dim_product: rows = silver, unique keys',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.dim_product) = (SELECT COUNT(*) FROM workspace.silver.products)
        AND (SELECT COUNT(DISTINCT product_key) FROM workspace.gold.dim_product) = (SELECT COUNT(*) FROM workspace.gold.dim_product) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'dim_seller: rows = silver, unique keys',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.dim_seller) = (SELECT COUNT(*) FROM workspace.silver.sellers)
        AND (SELECT COUNT(DISTINCT seller_key) FROM workspace.gold.dim_seller) = (SELECT COUNT(*) FROM workspace.gold.dim_seller) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'dim_date: 1096 days',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.dim_date) = 1096 THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_sales: rows = silver order_items',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.fact_sales) = (SELECT COUNT(*) FROM workspace.silver.order_items) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_sales: no duplicate grain rows',
  CASE WHEN (SELECT COUNT(DISTINCT order_id, order_item_id) FROM workspace.gold.fact_sales) = (SELECT COUNT(*) FROM workspace.gold.fact_sales) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_sales: price total = silver',
  CASE WHEN (SELECT SUM(price) FROM workspace.gold.fact_sales) = (SELECT SUM(price) FROM workspace.silver.order_items) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_sales: freight total = silver',
  CASE WHEN (SELECT SUM(freight_value) FROM workspace.gold.fact_sales) = (SELECT SUM(freight_value) FROM workspace.silver.order_items) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_sales: no orphan customer/product/seller/date keys',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.fact_sales f
             WHERE NOT EXISTS (SELECT 1 FROM workspace.gold.dim_customer d WHERE d.customer_key = f.customer_key)
                OR NOT EXISTS (SELECT 1 FROM workspace.gold.dim_product  d WHERE d.product_key  = f.product_key)
                OR NOT EXISTS (SELECT 1 FROM workspace.gold.dim_seller   d WHERE d.seller_key   = f.seller_key)
                OR NOT EXISTS (SELECT 1 FROM workspace.gold.dim_date     d WHERE d.date_key     = f.purchase_date_key)) = 0
       THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_payments: rows and total = silver',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.fact_payments) = (SELECT COUNT(*) FROM workspace.silver.order_payments)
        AND (SELECT SUM(payment_value) FROM workspace.gold.fact_payments) = (SELECT SUM(payment_value) FROM workspace.silver.order_payments) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_orders: one row per order',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.fact_orders) = (SELECT COUNT(*) FROM workspace.silver.orders)
        AND (SELECT COUNT(DISTINCT order_id) FROM workspace.gold.fact_orders) = (SELECT COUNT(*) FROM workspace.gold.fact_orders) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_orders: item revenue = silver (no fan-out)',
  CASE WHEN (SELECT SUM(items_revenue) FROM workspace.gold.fact_orders) = (SELECT SUM(price) FROM workspace.silver.order_items) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_orders: payment total = silver (no fan-out)',
  CASE WHEN (SELECT SUM(payment_total) FROM workspace.gold.fact_orders) = (SELECT SUM(payment_value) FROM workspace.silver.order_payments) THEN 'PASS' ELSE 'FAIL' END
UNION ALL SELECT 'fact_orders: 8 delivered orders without date flagged',
  CASE WHEN (SELECT COUNT(*) FROM workspace.gold.fact_orders WHERE is_delivery_date_missing) = 8 THEN 'PASS' ELSE 'FAIL' END;