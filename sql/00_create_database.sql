-- =====================================================================
-- Superstore Data Warehouse  |  Script 00: create the database
-- Run this ONCE in pgAdmin while connected to the default "postgres" db.
-- (Or create it from the GUI: right-click Databases > Create > Database)
-- =====================================================================

CREATE DATABASE superstore_dw
    WITH ENCODING = 'UTF8'
    TEMPLATE = template0;

-- After it is created: refresh "Databases" in pgAdmin, select
-- superstore_dw, open a NEW Query Tool on it, and run script 01.
