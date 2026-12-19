-- ============================================================
-- Owner: Member 2 (Snowflake Ingestion & Bronze)
-- Purpose: Create raw Bronze landing tables (all STRING columns
--          so unexpected formats never break raw ingestion)
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

CREATE TABLE IF NOT EXISTS BRONZE.RAW_VEHICLE_MASTER (
    vin           STRING,
    model_code    STRING,
    variant       STRING,
    engine_type   STRING,
    fuel_type     STRING,
    model_year    STRING,
    _source_file  STRING,
    _ingested_at  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);
CREATE TABLE IF NOT EXISTS BRONZE.RAW_PRODUCTION_ORDERS (
    production_order_id STRING,
    vin                 STRING,
    plant_code          STRING,
    planned_start       STRING,
    planned_completion  STRING,
    actual_start        STRING,
    actual_completion   STRING,
    status              STRING,
    units_produced      STRING,
    standard_hours      STRING,
    actual_hours        STRING,
    _source_file        STRING,
    _ingested_at        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE TABLE IF NOT EXISTS BRONZE.RAW_DEALER_SALES (
    invoice_id          STRING,
    invoice_line_no     STRING,
    vin                 STRING,
    dealer_code         STRING,
    invoice_date        STRING,
    quantity            STRING,
    gross_sales_amount  STRING,
    discount_amount     STRING,
    net_sales_amount    STRING,
    currency            STRING,
    _source_file        STRING,
    _ingested_at        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);


CREATE TABLE IF NOT EXISTS BRONZE.RAW_REF_MODEL_CATALOG (
    model_code    STRING,
    model_name    STRING,
    body_type     STRING,
    engine_type   STRING,
    fuel_type     STRING,
    _source_file  STRING,
    _ingested_at  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);


CREATE TABLE IF NOT EXISTS BRONZE.RAW_REF_PLANT_MASTER (
    plant_code            STRING,
    plant_name            STRING,
    city                  STRING,
    state                 STRING,
    country               STRING,
    daily_capacity_units  STRING,
    _source_file          STRING,
    _ingested_at          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);


CREATE TABLE IF NOT EXISTS BRONZE.RAW_REF_DEALER_MASTER (
    dealer_code   STRING,
    dealer_name   STRING,
    region        STRING,
    city          STRING,
    state         STRING,
    _source_file  STRING,
    _ingested_at  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);


CREATE TABLE IF NOT EXISTS BRONZE.RAW_REF_CALENDAR (
    date_key      STRING,
    full_date     STRING,
    day           STRING,
    month         STRING,
    quarter       STRING,
    year          STRING,
    week          STRING,
    day_name      STRING,
    _source_file  STRING,
    _ingested_at  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);



CREATE TABLE IF NOT EXISTS BRONZE.RAW_FACT_PRODUCTION_CDC (
    batch_id            STRING,
    change_timestamp    STRING,
    operation           STRING,
    production_order_id STRING,
    vin                 STRING,
    plant_code          STRING,
    completion_date     STRING,
    units_produced      STRING,
    actual_hours        STRING,
    rework_hours        STRING,
    defect_count        STRING,
    primary_defect_code STRING,
    first_pass_flag     STRING,
    _source_file        STRING,
    _ingested_at        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);



CREATE TABLE IF NOT EXISTS BRONZE.RAW_FACT_SALES_CDC (
    batch_id         STRING,
    change_timestamp STRING,
    operation        STRING,
    invoice_id       STRING,
    invoice_line_no  STRING,
    vin              STRING,
    dealer_code      STRING,
    invoice_date     STRING,
    units_sold       STRING,
    gross_amount     STRING,
    discount_amount  STRING,
    net_sales_amount STRING,
    currency         STRING,
    _source_file     STRING,
    _ingested_at     TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);


