-- ============================================================
-- Owner: Member 3 (Silver Layer & Data Quality)
-- Purpose: Create typed Silver tables and Quarantine log table
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- Quarantine / Exception table (invalid & rejected records)
CREATE TABLE IF NOT EXISTS AUDIT.QUARANTINE_RECORDS (
    quarantine_id   NUMBER AUTOINCREMENT START 1 INCREMENT 1,
    source_table    STRING,
    business_key    STRING,
    error_reason    STRING,
    raw_payload     VARIANT,
    _source_file    STRING,
    quarantined_at  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Day 1: Reference tables
CREATE TABLE IF NOT EXISTS SILVER.REF_MODEL_CATALOG (
    model_code      STRING PRIMARY KEY,
    model_name      STRING,
    body_type       STRING,
    engine_type     STRING,
    fuel_type       STRING,
    _source_file    STRING,
    _loaded_at      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE TABLE IF NOT EXISTS SILVER.REF_PLANT_MASTER (
    plant_code            STRING PRIMARY KEY,
    plant_name            STRING,
    city                  STRING,
    state                 STRING,
    country               STRING,
    daily_capacity_units  INT,
    _source_file          STRING,
    _loaded_at            TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE TABLE IF NOT EXISTS SILVER.REF_DEALER_MASTER (
    dealer_code     STRING PRIMARY KEY,
    dealer_name     STRING,
    region          STRING,
    city            STRING,
    state           STRING,
    _source_file    STRING,
    _loaded_at      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE TABLE IF NOT EXISTS SILVER.REF_CALENDAR (
    date_key        INT PRIMARY KEY,
    full_date       DATE,
    day             INT,
    month           INT,
    quarter         INT,
    year            INT,
    week            INT,
    day_name        STRING,
    _source_file    STRING,
    _loaded_at      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Day 1: Master & Transaction tables
CREATE TABLE IF NOT EXISTS SILVER.VEHICLE_MASTER (
    vin             STRING PRIMARY KEY,
    model_code      STRING,
    variant         STRING,
    engine_type     STRING,
    fuel_type       STRING,
    model_year      INT,
    _source_file    STRING,
    _loaded_at      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE TABLE IF NOT EXISTS SILVER.PRODUCTION_ORDERS (
    production_order_id  STRING,
    vin                  STRING,
    plant_code           STRING,
    planned_start        TIMESTAMP_NTZ,
    planned_completion   TIMESTAMP_NTZ,
    actual_start         TIMESTAMP_NTZ,
    actual_completion    TIMESTAMP_NTZ,
    completion_date      DATE,
    status               STRING,
    units_produced       INT,
    standard_hours       NUMBER(10,2),
    actual_hours         NUMBER(10,2),
    _source_file         STRING,
    _loaded_at           TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (production_order_id, vin)
);

CREATE TABLE IF NOT EXISTS SILVER.DEALER_SALES (
    invoice_id          STRING,
    invoice_line_no     INT,
    vin                 STRING,
    dealer_code         STRING,
    invoice_date        DATE,
    units_sold          INT,
    gross_amount        NUMBER(14,2),
    discount_amount     NUMBER(14,2),
    net_sales_amount    NUMBER(14,2),
    currency            STRING,
    _source_file        STRING,
    _loaded_at          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (invoice_id, invoice_line_no)
);

-- Day 2 & Day 3: Cleaned & Deduplicated CDC Fact Staging tables
CREATE TABLE IF NOT EXISTS SILVER.FACT_PRODUCTION_CDC (
    batch_id             STRING,
    change_timestamp     TIMESTAMP_NTZ,
    operation            STRING,
    production_order_id  STRING,
    vin                  STRING,
    plant_code           STRING,
    completion_date      DATE,
    units_produced       INT,
    actual_hours         NUMBER(10,2),
    rework_hours         NUMBER(10,2),
    defect_count         INT,
    primary_defect_code  STRING,
    first_pass_flag      INT,
    _source_file         STRING,
    _loaded_at           TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (batch_id, production_order_id, vin)
);

CREATE TABLE IF NOT EXISTS SILVER.FACT_SALES_CDC (
    batch_id          STRING,
    change_timestamp  TIMESTAMP_NTZ,
    operation         STRING,
    invoice_id        STRING,
    invoice_line_no   INT,
    vin               STRING,
    dealer_code       STRING,
    invoice_date      DATE,
    units_sold        INT,
    gross_amount      NUMBER(14,2),
    discount_amount   NUMBER(14,2),
    net_sales_amount  NUMBER(14,2),
    currency          STRING,
    _source_file      STRING,
    _loaded_at        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (batch_id, invoice_id, invoice_line_no)
);
