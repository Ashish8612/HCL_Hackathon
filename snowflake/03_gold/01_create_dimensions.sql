-- ============================================================
-- Owner: Member 4 (Gold Layer & Data Warehouse)
-- Purpose: Create the 5 Conformed Dimension Tables + Unknown (-1)
--          and required Defect members ('NONE', 'PAINT')
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- 1. DIM_DATE (Role-played for completion date & invoice date)
CREATE TABLE IF NOT EXISTS GOLD.DIM_DATE (
    date_key     INT PRIMARY KEY,          -- YYYYMMDD, -1 = Unknown
    full_date    DATE,
    day          INT,
    month        INT,
    quarter      INT,
    year         INT,
    week         INT,
    day_name     STRING,
    _loaded_at   TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 2. DIM_VEHICLE (Business key: VIN)
CREATE TABLE IF NOT EXISTS GOLD.DIM_VEHICLE (
    vehicle_key  NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
    vin          STRING UNIQUE NOT NULL,
    model_code   STRING,
    model_name   STRING,
    body_type    STRING,
    variant      STRING,
    engine_type  STRING,
    fuel_type    STRING,
    model_year   INT,
    _loaded_at   TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 3. DIM_PLANT (Business key: PLANT_CODE)
CREATE TABLE IF NOT EXISTS GOLD.DIM_PLANT (
    plant_key             NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
    plant_code            STRING UNIQUE NOT NULL,
    plant_name            STRING,
    city                  STRING,
    state                 STRING,
    country               STRING,
    daily_capacity_units  INT,
    _loaded_at            TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 4. DIM_DEALER (Business key: DEALER_CODE)
CREATE TABLE IF NOT EXISTS GOLD.DIM_DEALER (
    dealer_key   NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
    dealer_code  STRING UNIQUE NOT NULL,
    dealer_name  STRING,
    region       STRING,
    city         STRING,
    state        STRING,
    _loaded_at   TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 5. DIM_DEFECT (Includes Unknown = -1, 'NONE' = No Defect, 'PAINT')
CREATE TABLE IF NOT EXISTS GOLD.DIM_DEFECT (
    defect_key          NUMBER AUTOINCREMENT START 10 INCREMENT 1 PRIMARY KEY,
    defect_code         STRING UNIQUE NOT NULL,
    defect_category     STRING,
    severity            STRING,
    defect_description  STRING,
    _loaded_at          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- ============================================================
-- Seed static sentinel & known defect members (idempotent)
-- ============================================================
MERGE INTO GOLD.DIM_DATE t
USING (SELECT -1 AS date_key, NULL::DATE AS full_date, NULL::INT AS day, NULL::INT AS month,
              NULL::INT AS quarter, NULL::INT AS year, NULL::INT AS week, 'Unknown' AS day_name) s
ON t.date_key = s.date_key
WHEN NOT MATCHED THEN INSERT (date_key, full_date, day, month, quarter, year, week, day_name)
VALUES (s.date_key, s.full_date, s.day, s.month, s.quarter, s.year, s.week, s.day_name);

MERGE INTO GOLD.DIM_VEHICLE t
USING (SELECT -1 AS vehicle_key, 'UNKNOWN' AS vin, 'UNKNOWN' AS model_code, 'Unknown' AS model_name,
              'Unknown' AS body_type, 'Unknown' AS variant, 'Unknown' AS engine_type,
              'Unknown' AS fuel_type, NULL::INT AS model_year) s
ON t.vehicle_key = s.vehicle_key
WHEN NOT MATCHED THEN INSERT (vehicle_key, vin, model_code, model_name, body_type, variant, engine_type, fuel_type, model_year)
VALUES (s.vehicle_key, s.vin, s.model_code, s.model_name, s.body_type, s.variant, s.engine_type, s.fuel_type, s.model_year);

MERGE INTO GOLD.DIM_PLANT t
USING (SELECT -1 AS plant_key, 'UNKNOWN' AS plant_code, 'Unknown Plant' AS plant_name,
              'Unknown' AS city, 'Unknown' AS state, 'Unknown' AS country, NULL::INT AS daily_capacity_units) s
ON t.plant_key = s.plant_key
WHEN NOT MATCHED THEN INSERT (plant_key, plant_code, plant_name, city, state, country, daily_capacity_units)
VALUES (s.plant_key, s.plant_code, s.plant_name, s.city, s.state, s.country, s.daily_capacity_units);

MERGE INTO GOLD.DIM_DEALER t
USING (SELECT -1 AS dealer_key, 'UNKNOWN' AS dealer_code, 'Unknown Dealer' AS dealer_name,
              'Unknown' AS region, 'Unknown' AS city, 'Unknown' AS state) s
ON t.dealer_key = s.dealer_key
WHEN NOT MATCHED THEN INSERT (dealer_key, dealer_code, dealer_name, region, city, state)
VALUES (s.dealer_key, s.dealer_code, s.dealer_name, s.region, s.city, s.state);

MERGE INTO GOLD.DIM_DEFECT t
USING (
    SELECT -1 AS defect_key, 'UNKNOWN' AS defect_code, 'Unknown'  AS defect_category, 'Unknown' AS severity, 'Unclassified or late-arriving defect code' AS defect_description
    UNION ALL
    SELECT  0, 'NONE',  'None',     'None',     'No defect detected during inspection'
    UNION ALL
    SELECT  1, 'PAINT', 'Exterior', 'Moderate', 'Paint finish, coating, or blemish defect'
) s
ON t.defect_code = s.defect_code
WHEN MATCHED THEN UPDATE SET
    t.defect_category    = s.defect_category,
    t.severity           = s.severity,
    t.defect_description = s.defect_description,
    t._loaded_at         = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (defect_key, defect_code, defect_category, severity, defect_description)
VALUES (s.defect_key, s.defect_code, s.defect_category, s.severity, s.defect_description);
