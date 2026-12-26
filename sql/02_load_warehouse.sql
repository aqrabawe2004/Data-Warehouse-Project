-- =====================================================================
-- Superstore Data Warehouse  |  Script 02: load the Star Schema
-- Moves the cleaned rows from stg_sales into the dimensions and the fact.
-- Runs at the end of the Pentaho job (SQL entry), or manually in pgAdmin.
-- Full refresh: empties the warehouse and reloads it every run.
-- =====================================================================

-- Use calendar days, independent of the time zone used by Pentaho.
UPDATE stg_sales
SET ship_days = ship_date - order_date
WHERE ship_days IS DISTINCT FROM (ship_date - order_date);

TRUNCATE fact_sales, dim_date, dim_customer, dim_product,
         dim_location, dim_ship_mode RESTART IDENTITY CASCADE;

-- 1) dim_date: every calendar day of the years covered by the data
INSERT INTO dim_date
SELECT  TO_CHAR(d, 'YYYYMMDD')::INT,
        d::DATE,
        EXTRACT(DAY     FROM d),
        EXTRACT(MONTH   FROM d),
        TRIM(TO_CHAR(d, 'Month')),
        EXTRACT(QUARTER FROM d),
        EXTRACT(YEAR    FROM d),
        EXTRACT(ISODOW  FROM d),
        TRIM(TO_CHAR(d, 'Day')),
        EXTRACT(ISODOW  FROM d) IN (6, 7)
FROM generate_series(
        (SELECT MAKE_DATE(EXTRACT(YEAR FROM MIN(order_date))::INT, 1, 1)  FROM stg_sales)::TIMESTAMP,
        (SELECT MAKE_DATE(EXTRACT(YEAR FROM MAX(ship_date))::INT, 12, 31) FROM stg_sales)::TIMESTAMP,
        INTERVAL '1 day') AS d;

-- 2) dim_customer
INSERT INTO dim_customer (customer_id, customer_name, segment)
SELECT DISTINCT customer_id, customer_name, segment
FROM stg_sales
ORDER BY customer_id;

-- 3) dim_product  (natural key = product_id + product_name)
INSERT INTO dim_product (product_id, product_name, category, sub_category)
SELECT DISTINCT product_id, product_name, category, sub_category
FROM stg_sales
ORDER BY product_id, product_name;

-- 4) dim_location  (regional_manager comes from the Excel source)
INSERT INTO dim_location (postal_code, city, state, region, regional_manager)
SELECT DISTINCT postal_code, city, state, region, regional_manager
FROM stg_sales
ORDER BY state, city, postal_code;

-- 5) dim_ship_mode
INSERT INTO dim_ship_mode (ship_mode)
SELECT DISTINCT ship_mode FROM stg_sales ORDER BY ship_mode;

-- 6) fact_sales: look up the surrogate key of every dimension
INSERT INTO fact_sales (source_row_id, order_id, order_date_key, ship_date_key,
                        customer_key, product_key, location_key, ship_mode_key,
                        sales, quantity, discount, profit, ship_days, is_returned)
SELECT  s.row_id,
        s.order_id,
        TO_CHAR(s.order_date, 'YYYYMMDD')::INT,
        TO_CHAR(s.ship_date,  'YYYYMMDD')::INT,
        c.customer_key,
        p.product_key,
        l.location_key,
        m.ship_mode_key,
        s.sales, s.quantity, s.discount, s.profit, s.ship_days,
        (s.returned = 'Yes')
FROM stg_sales s
JOIN dim_customer  c ON c.customer_id = s.customer_id
JOIN dim_product   p ON p.product_id  = s.product_id AND p.product_name = s.product_name
JOIN dim_location  l ON l.postal_code = s.postal_code AND l.city = s.city AND l.state = s.state
JOIN dim_ship_mode m ON m.ship_mode   = s.ship_mode;
