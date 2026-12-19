-- ============================================================
-- Owner: Member 4 (Gold Layer & Data Warehouse)
-- Purpose: Create the 2 Gold Fact Tables at exact required grains
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- 1. FACT_PRODUCTION
--    Grain: One row per (production_order_id, vin)
--    Foreign keys: Date_Key (completion), Vehicle_Key, Plant_Key, Defect_Key (primary / 'NONE')
CREATE TABLE IF NOT EXISTS GOLD.FACT_PRODUCTION (
    production_order_id  STRING NOT NULL,      -- Degenerate dimension
    vin                  STRING NOT NULL,      -- Natural key retained for audit & backfill
    date_key             INT NOT NULL,         -- FK -> GOLD.DIM_DATE (completion date)
    vehicle_key          NUMBER NOT NULL,      -- FK -> GOLD.DIM_VEHICLE (-1 if late-arriving)
    plant_key            NUMBER NOT NULL,      -- FK -> GOLD.DIM_PLANT   (-1 if late-arriving)
    defect_key           NUMBER NOT NULL,      -- FK -> GOLD.DIM_DEFECT  (0 = 'NONE', -1 = Unknown)
    units_produced       INT,
    actual_hours         NUMBER(10,2),
    rework_hours         NUMBER(10,2),
    defect_count         INT,
    first_pass_flag      INT,                  -- 1 if passed initial inspection without rework, else 0
    load_batch_id        STRING,               -- 'DAY1', 'DAY2', 'DAY3'
    last_change_ts       TIMESTAMP_NTZ,
    _loaded_at           TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (production_order_id, vin)
);

-- 2. FACT_SALES
--    Grain: One row per (invoice_id, invoice_line_no)
--    Foreign keys: Date_Key (invoice), Vehicle_Key, Dealer_Key
CREATE TABLE IF NOT EXISTS GOLD.FACT_SALES (
    invoice_id        STRING NOT NULL,         -- Degenerate dimension
    invoice_line_no   INT NOT NULL,            -- Degenerate dimension
    vin               STRING NOT NULL,         -- Natural key retained for audit & backfill
    date_key          INT NOT NULL,            -- FK -> GOLD.DIM_DATE    (invoice date)
    vehicle_key       NUMBER NOT NULL,         -- FK -> GOLD.DIM_VEHICLE (-1 if late-arriving)
    dealer_key        NUMBER NOT NULL,         -- FK -> GOLD.DIM_DEALER  (-1 if late-arriving)
    units_sold        INT,                     -- Positive for sales, negative for returns
    gross_amount      NUMBER(14,2),
    discount_amount   NUMBER(14,2),
    net_sales_amount  NUMBER(14,2),
    currency          STRING,                  -- Standardized reporting currency ('INR')
    load_batch_id     STRING,                  -- 'DAY1', 'DAY2', 'DAY3'
    last_change_ts    TIMESTAMP_NTZ,
    _loaded_at        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (invoice_id, invoice_line_no)
);
