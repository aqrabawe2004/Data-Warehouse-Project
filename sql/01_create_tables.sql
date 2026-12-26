-- =====================================================================
-- Superstore Data Warehouse  |  Script 01: create all tables
-- Run in pgAdmin Query Tool while connected to the superstore_dw database.
-- Re-running this script drops the existing warehouse tables and their data.
--
-- Layers:
--   1) stg_sales  = staging table. Pentaho writes the CLEANED and
--                   INTEGRATED rows here (CSV orders + Excel returns/managers).
--   2) dim_* + fact_sales = the Star Schema used for analysis.
-- =====================================================================

DROP TABLE IF EXISTS fact_sales    CASCADE;
DROP TABLE IF EXISTS dim_date      CASCADE;
DROP TABLE IF EXISTS dim_customer  CASCADE;
DROP TABLE IF EXISTS dim_product   CASCADE;
DROP TABLE IF EXISTS dim_location  CASCADE;
DROP TABLE IF EXISTS dim_ship_mode CASCADE;
DROP TABLE IF EXISTS stg_sales     CASCADE;

-- ---------------------------------------------------------------------
-- 1) STAGING  (one row per cleaned order line, filled by Pentaho)
-- ---------------------------------------------------------------------
CREATE TABLE stg_sales (
    row_id            INTEGER,
    order_id          VARCHAR(20),
    order_date        DATE,
    ship_date         DATE,
    ship_mode         VARCHAR(20),
    customer_id       VARCHAR(20),
    customer_name     VARCHAR(100),
    segment           VARCHAR(20),
    city              VARCHAR(60),
    state             VARCHAR(60),
    postal_code       VARCHAR(5),
    region            VARCHAR(20),
    product_id        VARCHAR(20),
    product_name      VARCHAR(255),
    category          VARCHAR(30),
    sub_category      VARCHAR(30),
    sales             NUMERIC(12,4),
    quantity          INTEGER,
    discount          NUMERIC(4,2),
    profit            NUMERIC(12,4),
    ship_days         INTEGER,          -- derived in Pentaho: ship_date - order_date
    returned          VARCHAR(3),       -- from Excel "Returns" sheet: Yes / No
    regional_manager  VARCHAR(60)       -- from Excel "People" sheet
);

-- ---------------------------------------------------------------------
-- 2) DIMENSIONS
-- ---------------------------------------------------------------------

-- Date dimension (used twice by the fact: order date and ship date)
CREATE TABLE dim_date (
    date_key      INTEGER     PRIMARY KEY,      -- yyyymmdd, e.g. 20161108
    full_date     DATE        NOT NULL UNIQUE,
    day_of_month  SMALLINT    NOT NULL,
    month_num     SMALLINT    NOT NULL,
    month_name    VARCHAR(10) NOT NULL,
    quarter       SMALLINT    NOT NULL,
    year          SMALLINT    NOT NULL,
    day_of_week   SMALLINT    NOT NULL,          -- 1 = Monday ... 7 = Sunday
    day_name      VARCHAR(10) NOT NULL,
    is_weekend    BOOLEAN     NOT NULL
);

CREATE TABLE dim_customer (
    customer_key   SERIAL       PRIMARY KEY,     -- surrogate key
    customer_id    VARCHAR(20)  NOT NULL UNIQUE, -- natural (business) key
    customer_name  VARCHAR(100) NOT NULL,
    segment        VARCHAR(20)  NOT NULL
);

-- NOTE: in the source, the same Product ID was re-used for different
-- products (32 IDs). So the natural key is (product_id, product_name).
CREATE TABLE dim_product (
    product_key    SERIAL       PRIMARY KEY,
    product_id     VARCHAR(20)  NOT NULL,
    product_name   VARCHAR(255) NOT NULL,
    category       VARCHAR(30)  NOT NULL,
    sub_category   VARCHAR(30)  NOT NULL,
    CONSTRAINT uq_product UNIQUE (product_id, product_name)
);

-- Location includes the regional manager, integrated from the Excel source.
CREATE TABLE dim_location (
    location_key      SERIAL      PRIMARY KEY,
    postal_code       VARCHAR(5)  NOT NULL,
    city              VARCHAR(60) NOT NULL,
    state             VARCHAR(60) NOT NULL,
    region            VARCHAR(20) NOT NULL,
    regional_manager  VARCHAR(60) NOT NULL,
    CONSTRAINT uq_location UNIQUE (postal_code, city, state)
);

CREATE TABLE dim_ship_mode (
    ship_mode_key  SERIAL      PRIMARY KEY,
    ship_mode      VARCHAR(20) NOT NULL UNIQUE
);

-- ---------------------------------------------------------------------
-- 3) FACT TABLE
-- Grain: ONE ROW = ONE PRODUCT LINE INSIDE ONE CUSTOMER ORDER
-- ---------------------------------------------------------------------
CREATE TABLE fact_sales (
    sales_key       BIGSERIAL     PRIMARY KEY,
    source_row_id   INTEGER       NOT NULL UNIQUE,   -- traceability to the CSV
    order_id        VARCHAR(20)   NOT NULL,          -- degenerate dimension
    order_date_key  INTEGER       NOT NULL REFERENCES dim_date(date_key),
    ship_date_key   INTEGER       NOT NULL REFERENCES dim_date(date_key),
    customer_key    INTEGER       NOT NULL REFERENCES dim_customer(customer_key),
    product_key     INTEGER       NOT NULL REFERENCES dim_product(product_key),
    location_key    INTEGER       NOT NULL REFERENCES dim_location(location_key),
    ship_mode_key   INTEGER       NOT NULL REFERENCES dim_ship_mode(ship_mode_key),
    -- measures
    sales           NUMERIC(12,4) NOT NULL,
    quantity        INTEGER       NOT NULL CHECK (quantity > 0),
    discount        NUMERIC(4,2)  NOT NULL CHECK (discount BETWEEN 0 AND 1),
    profit          NUMERIC(12,4) NOT NULL,
    ship_days       INTEGER       NOT NULL CHECK (ship_days >= 0),
    is_returned     BOOLEAN       NOT NULL
);

-- Indexes on foreign keys make the analytical joins fast
CREATE INDEX ix_fact_order_date ON fact_sales(order_date_key);
CREATE INDEX ix_fact_ship_date  ON fact_sales(ship_date_key);
CREATE INDEX ix_fact_customer   ON fact_sales(customer_key);
CREATE INDEX ix_fact_product    ON fact_sales(product_key);
CREATE INDEX ix_fact_location   ON fact_sales(location_key);
CREATE INDEX ix_fact_ship_mode  ON fact_sales(ship_mode_key);
