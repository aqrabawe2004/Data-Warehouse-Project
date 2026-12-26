-- =====================================================================
-- Superstore Data Warehouse  |  Script 04: OLAP operations + business questions
-- Run each query on its own in pgAdmin (select it, press F5) and screenshot it.
-- =====================================================================


-- =====================================================================
-- OLAP 1: ROLL-UP   (month -> quarter -> year -> grand total)
-- Business question Q1: How did sales and profit develop over time?
-- ROLLUP adds the subtotal rows automatically (NULL = "all").
-- =====================================================================
SELECT  d.year,
        d.quarter,
        ROUND(SUM(f.sales), 2)  AS total_sales,
        ROUND(SUM(f.profit), 2) AS total_profit,
        COUNT(DISTINCT f.order_id) AS orders
FROM fact_sales f
JOIN dim_date d ON d.date_key = f.order_date_key
GROUP BY ROLLUP (d.year, d.quarter)
ORDER BY d.year NULLS LAST, d.quarter NULLS LAST;


-- =====================================================================
-- OLAP 2: DRILL-DOWN   (year 2017 -> its 12 months)
-- Goes from the summary to the detail: which months drive the year?
-- =====================================================================
SELECT  d.month_num,
        d.month_name,
        ROUND(SUM(f.sales), 2)  AS total_sales,
        ROUND(SUM(f.profit), 2) AS total_profit
FROM fact_sales f
JOIN dim_date d ON d.date_key = f.order_date_key
WHERE d.year = 2017
GROUP BY d.month_num, d.month_name
ORDER BY d.month_num;


-- =====================================================================
-- OLAP 2b: DRILL-DOWN on the product hierarchy  (category -> sub-category)
-- Business question Q2: Which products make money and which lose money?
-- =====================================================================
SELECT  p.category,
        p.sub_category,
        ROUND(SUM(f.sales), 2)  AS total_sales,
        ROUND(SUM(f.profit), 2) AS total_profit,
        ROUND(100 * SUM(f.profit) / SUM(f.sales), 1) AS profit_margin_pct
FROM fact_sales f
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY ROLLUP (p.category, p.sub_category)
ORDER BY p.category NULLS LAST, (p.sub_category IS NULL), total_profit;


-- =====================================================================
-- Supporting query for the recommendation: where do the losses come from?
-- Average discount and profit per region for the loss-making sub-categories.
-- =====================================================================
SELECT  l.region,
        p.sub_category,
        ROUND(AVG(f.discount) * 100, 1) AS avg_discount_pct,
        ROUND(SUM(f.sales), 2)          AS total_sales,
        ROUND(SUM(f.profit), 2)         AS total_profit
FROM fact_sales f
JOIN dim_product  p ON p.product_key  = f.product_key
JOIN dim_location l ON l.location_key = f.location_key
WHERE p.sub_category IN ('Tables', 'Bookcases', 'Supplies')
GROUP BY l.region, p.sub_category
ORDER BY p.sub_category, total_profit;


-- =====================================================================
-- OLAP 3: SLICE   (fix ONE dimension to one value: year = 2017)
-- Business question Q4: How did each region and its manager perform in 2017,
-- and how many orders were returned? (manager + returns = Excel source)
-- =====================================================================
SELECT  l.region,
        l.regional_manager,
        ROUND(SUM(f.sales), 2)  AS total_sales,
        ROUND(SUM(f.profit), 2) AS total_profit,
        COUNT(DISTINCT f.order_id) AS orders,
        COUNT(DISTINCT f.order_id) FILTER (WHERE f.is_returned) AS returned_orders,
        ROUND(100.0 * COUNT(DISTINCT f.order_id) FILTER (WHERE f.is_returned)
                    / COUNT(DISTINCT f.order_id), 1) AS return_rate_pct
FROM fact_sales f
JOIN dim_date     d ON d.date_key     = f.order_date_key
JOIN dim_location l ON l.location_key = f.location_key
WHERE d.year = 2017                       -- <== the slice
GROUP BY l.region, l.regional_manager
ORDER BY total_profit DESC;


-- =====================================================================
-- OLAP 4: DICE   (fix SEVERAL dimensions at once -> a sub-cube)
-- Furniture + Technology, in the West and East regions, in 2016-2017,
-- for the Consumer segment.
-- =====================================================================
SELECT  d.year,
        l.region,
        p.category,
        ROUND(SUM(f.sales), 2)  AS total_sales,
        ROUND(SUM(f.profit), 2) AS total_profit
FROM fact_sales f
JOIN dim_date     d ON d.date_key     = f.order_date_key
JOIN dim_location l ON l.location_key = f.location_key
JOIN dim_product  p ON p.product_key  = f.product_key
JOIN dim_customer c ON c.customer_key = f.customer_key
WHERE d.year       IN (2016, 2017)
  AND l.region     IN ('West', 'East')
  AND p.category   IN ('Furniture', 'Technology')
  AND c.segment    = 'Consumer'
GROUP BY d.year, l.region, p.category
ORDER BY d.year, l.region, p.category;


-- =====================================================================
-- OLAP 5: PIVOT   (rotate: years become columns, categories stay as rows)
-- Business question Q5: compare each category across years side by side.
-- =====================================================================
SELECT  p.category,
        ROUND(SUM(f.sales) FILTER (WHERE d.year = 2014), 0) AS sales_2014,
        ROUND(SUM(f.sales) FILTER (WHERE d.year = 2015), 0) AS sales_2015,
        ROUND(SUM(f.sales) FILTER (WHERE d.year = 2016), 0) AS sales_2016,
        ROUND(SUM(f.sales) FILTER (WHERE d.year = 2017), 0) AS sales_2017,
        ROUND(SUM(f.sales), 0)                              AS sales_total
FROM fact_sales f
JOIN dim_date    d ON d.date_key    = f.order_date_key
JOIN dim_product p ON p.product_key = f.product_key
GROUP BY p.category
ORDER BY sales_total DESC;


-- =====================================================================
-- Business question Q3: Do big discounts destroy profit?
-- =====================================================================
SELECT  CASE
          WHEN f.discount = 0     THEN '1) No discount'
          WHEN f.discount <= 0.20 THEN '2) 1-20%'
          WHEN f.discount <= 0.40 THEN '3) 21-40%'
          ELSE                         '4) Over 40%'
        END                                   AS discount_band,
        COUNT(*)                              AS order_lines,
        ROUND(SUM(f.sales), 2)                AS total_sales,
        ROUND(SUM(f.profit), 2)               AS total_profit,
        ROUND(100 * SUM(f.profit) / SUM(f.sales), 1) AS profit_margin_pct
FROM fact_sales f
GROUP BY 1
ORDER BY 1;
