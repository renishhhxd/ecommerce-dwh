# E-commerce Data Warehouse (PostgreSQL + Databricks SQL)

An end-to-end SQL data engineering project. A PostgreSQL source database is loaded into a Databricks medallion architecture (bronze, silver, gold), and the gold layer is modeled as a star schema for analytics.

## Architecture

```
CSV files -> PostgreSQL (source) -> CSV export -> Databricks bronze -> silver -> gold
```

| Layer | Purpose |
|---|---|
| Source (PostgreSQL) | Simulates the shop's operational database (9 tables) |
| Bronze | Raw copy of the source data. All columns kept as text, plus a load timestamp |
| Silver | Cleaned and properly typed data (deduplicated, trimmed, dates and numbers converted) |
| Gold | Star schema: fact and dimension tables ready for analytics |

## Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle): about 100,000 orders from 2016 to 2018, in 9 related tables. The data is not included in this repository. Download it from Kaggle.

## Data model (gold layer)

```mermaid
erDiagram
    dim_customer ||--o{ fact_sales : "customer_key"
    dim_product  ||--o{ fact_sales : "product_key"
    dim_seller   ||--o{ fact_sales : "seller_key"
    dim_date     ||--o{ fact_sales : "purchase_date_key"
    dim_customer ||--o{ fact_orders : "customer_key"
    dim_date     ||--o{ fact_orders : "purchase_date_key"
    dim_customer ||--o{ fact_payments : "customer_key"
    dim_date     ||--o{ fact_payments : "purchase_date_key"

    fact_sales {
        string order_id
        int order_item_id
        decimal price
        decimal freight_value
        int delivery_days
    }
    fact_orders {
        string order_id
        decimal order_total
        int review_score
        string main_payment_type
    }
    fact_payments {
        string order_id
        int payment_sequential
        string payment_type
        decimal payment_value
    }
```

| Table | Grain (one row per...) |
|---|---|
| `fact_sales` | order item |
| `fact_orders` | order |
| `fact_payments` | payment |
| `dim_customer` | real customer (`customer_unique_id`) |
| `dim_product` | product |
| `dim_seller` | seller |
| `dim_date` | calendar day (2016 to 2018) |

## Data quality decisions

- **Customers:** `customer_id` is created per order, so `dim_customer` is built on `customer_unique_id` (the real person).
- **Missing delivery dates:** 8 orders marked `delivered` have no delivery date. They are kept and flagged (`is_delivery_date_missing`), not deleted.
- **Geolocation:** reduced from about 1 million rows to one row per zip code (average coordinates, most common city).
- **Missing geolocation:** 278 customers have a zip code with no geolocation match. They are kept, with NULL coordinates.
- **Reviews:** duplicate review rows removed in silver. The latest review per order is used in gold.
- **Payments:** kept in their own fact table, so item revenue is never duplicated by joining payments to items.
- **Reconciliation:** every fact table is checked against silver (row counts and money totals). See `sql/databricks/06_quality_checks.sql`, where every check must return PASS.
- **Partial months:** The source has almost no orders in Sep 2016, Dec 2016 and Sep 2018, and none in Nov 2016. Trend analysis should use Jan 2017 to Aug 2018.
- **Undefined payments:** 3 payments have type `not_defined` with a value of 0. They are kept and have no effect on revenue.

## Key findings

- **Monthly revenue:** Revenue grew from about 120k (Jan 2017) to a peak of about 1.0M in Nov 2017 (+52% vs. Oct, coinciding with Black Friday), then stayed between about 850k and 990k per month through Aug 2018. Revenue excludes cancelled and unavailable orders and counts item prices only (no freight).
- **Delivery vs. reviews:** Orders delivered on time or early average 4.29 stars. Orders 1 to 7 days late average 2.72, and orders 8 or more days late average 1.70. About 6.7% of delivered orders arrived late. This is an association, not proof of causation.
- **Payment methods:** Credit cards account for 78.3% of payment value, followed by boleto (bank slip) at 17.9%. Vouchers (2.4%) and debit cards (1.4%) are minor.
- **Customer retention:** 96.9% of customers (93,099 of 96,096) ordered only once. Only 3.1% made a repeat purchase within the dataset's two-year window.

## Project structure

```
ecommerce-dwh/
├── sql/
│   ├── postgres/
│   │   └── 01_create_source_tables.sql
│   └── databricks/
│       ├── 01_create_schemas_volume.sql
│       ├── 02_bronze_tables.sql
│       ├── 03_silver_tables.sql
│       ├── 04_gold_dimensions.sql
│       ├── 05_gold_facts.sql
│       ├── 06_quality_checks.sql
│       └── 07_business_questions.sql
├── data/            (not in the repo)
├── docs/
└── README.md
```

## How to run

1. Download the dataset from Kaggle and put the 9 CSV files in `data/raw/`.
2. Create a database `ecommerce_source` in PostgreSQL, run `sql/postgres/01_create_source_tables.sql`, and import the CSVs (pgAdmin Import/Export, header on).
3. Export the 9 tables to CSV and upload them to the Databricks volume `workspace.bronze.raw_files`.
4. Run the scripts in `sql/databricks/` in order, from `01` to `07`.

## Tools

PostgreSQL, pgAdmin, Databricks SQL (Free Edition), VS Code, Git