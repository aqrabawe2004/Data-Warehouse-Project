-- =====================================================================
-- Superstore Data Warehouse  |  Script 03: prove the load worked
-- Screenshot these results for the report ("evidence of loading").
-- =====================================================================

-- A) Row counts of every table
SELECT 'stg_sales'     AS table_name, COUNT(*) AS row_count FROM stg_sales
UNION ALL SELECT 'fact_sales',    COUNT(*) FROM fact_sales
UNION ALL SELECT 'dim_date',      COUNT(*) FROM dim_date
UNION ALL SELECT 'dim_customer',  COUNT(*) FROM dim_customer
UNION ALL SELECT 'dim_product',   COUNT(*) FROM dim_product
UNION ALL SELECT 'dim_location',  COUNT(*) FROM dim_location
UNION ALL SELECT 'dim_ship_mode', COUNT(*) FROM dim_ship_mode;

-- B) Nothing was lost between staging and the fact table
SELECT (SELECT COUNT(*) FROM stg_sales)          AS staging_rows,
       (SELECT COUNT(*) FROM fact_sales)         AS fact_rows,
       (SELECT ROUND(SUM(sales),2) FROM stg_sales)  AS staging_sales,
       (SELECT ROUND(SUM(sales),2) FROM fact_sales) AS fact_sales_total;

-- C) Integration evidence: data from BOTH sources in one row
--    (CSV = order line, Excel = returned flag + regional manager)
SELECT f.order_id, d.full_date, p.product_name, l.region,
       l.regional_manager, f.sales, f.is_returned
FROM fact_sales f
JOIN dim_date     d ON d.date_key     = f.order_date_key
JOIN dim_product  p ON p.product_key  = f.product_key
JOIN dim_location l ON l.location_key = f.location_key
WHERE f.is_returned
ORDER BY d.full_date
LIMIT 10;

-- D) Cleaning evidence
SELECT COUNT(*) AS postal_codes_not_5_chars FROM dim_location WHERE LENGTH(postal_code) <> 5;  -- expect 0
SELECT COUNT(*) AS names_with_nbsp FROM dim_product WHERE product_name LIKE '%' || CHR(160) || '%'; -- expect 0
SELECT COUNT(*) AS orphan_facts FROM fact_sales f
LEFT JOIN dim_customer c ON c.customer_key = f.customer_key WHERE c.customer_key IS NULL;      -- expect 0

-- E) Shipping duration in calendar days
-- Both counts should be zero.
SELECT COUNT(*) AS incorrect_staging_days
FROM stg_sales
WHERE ship_days IS DISTINCT FROM (ship_date - order_date);

SELECT COUNT(*) AS incorrect_fact_days
FROM fact_sales f
JOIN dim_date od ON od.date_key = f.order_date_key
JOIN dim_date sd ON sd.date_key = f.ship_date_key
WHERE f.ship_days IS DISTINCT FROM (sd.full_date - od.full_date);
