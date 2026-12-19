-- ============================================================
-- Owner: Member 2 (Snowflake Ingestion & Bronze)
-- Purpose: Load raw Day 1, Day 2, and Day 3 CSVs from AWS S3
--          into Snowflake BRONZE tables using COPY INTO
-- Note: Re-running COPY INTO skips already-loaded files by default.
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- Day 1: Vehicle Master (expected: 20 rows)
COPY INTO BRONZE.RAW_VEHICLE_MASTER (vin, model_code, variant, engine_type, fuel_type, model_year, _source_file)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, METADATA$FILENAME
    FROM @BRONZE.S3_RAW_STAGE/vehicle_master/vehicle_master.csv
)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);


COPY INTO BRONZE.RAW_PRODUCTION_ORDERS (
    production_order_id, vin, plant_code, planned_start, planned_completion,
    actual_start, actual_completion, status, units_produced, standard_hours, actual_hours, _source_file
)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, METADATA$FILENAME
    FROM @BRONZE.S3_RAW_STAGE/production_orders/production_orders_cdc.csv
)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);



COPY INTO BRONZE.RAW_DEALER_SALES (
    invoice_id, invoice_line_no, vin, dealer_code, invoice_date,
    quantity, gross_sales_amount, discount_amount, net_sales_amount, currency, _source_file
)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, METADATA$FILENAME
    FROM @BRONZE.S3_RAW_STAGE/dealer_sales/dealer_sales.csv
)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);



COPY INTO BRONZE.RAW_REF_MODEL_CATALOG (model_code, model_name, body_type, engine_type, fuel_type, _source_file)
FROM (SELECT $1, $2, $3, $4, $5, METADATA$FILENAME FROM @BRONZE.S3_RAW_STAGE/reference/model_catalog.csv)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);

COPY INTO BRONZE.RAW_REF_PLANT_MASTER (plant_code, plant_name, city, state, country, daily_capacity_units, _source_file)
FROM (SELECT $1, $2, $3, $4, $5, $6, METADATA$FILENAME FROM @BRONZE.S3_RAW_STAGE/reference/plant_master.csv)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);

COPY INTO BRONZE.RAW_REF_DEALER_MASTER (dealer_code, dealer_name, region, city, state, _source_file)
FROM (SELECT $1, $2, $3, $4, $5, METADATA$FILENAME FROM @BRONZE.S3_RAW_STAGE/reference/dealer_master.csv)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);

COPY INTO BRONZE.RAW_REF_CALENDAR (date_key, full_date, day, month, quarter, year, week, day_name, _source_file)
FROM (SELECT $1, $2, $3, $4, $5, $6, $7, $8, METADATA$FILENAME FROM @BRONZE.S3_RAW_STAGE/reference/calendar.csv)
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);


COPY INTO BRONZE.RAW_FACT_PRODUCTION_CDC (
    batch_id, change_timestamp, operation, production_order_id, vin, plant_code,
    completion_date, units_produced, actual_hours, rework_hours, defect_count, primary_defect_code, first_pass_flag, _source_file
)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13,
    METADATA$FILENAME
    FROM @BRONZE.S3_RAW_STAGE/incremental_cdc/
)
PATTERN = '.*fact_production_.*[.]csv'
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);

COPY INTO BRONZE.RAW_FACT_SALES_CDC (
    batch_id, change_timestamp, operation, invoice_id, invoice_line_no, vin,
    dealer_code, invoice_date, units_sold, gross_amount, discount_amount, net_sales_amount, currency, _source_file
)
FROM (
    SELECT $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13,
    METADATA$FILENAME
    FROM @BRONZE.S3_RAW_STAGE/incremental_cdc/
)
PATTERN = '.*fact_sales_.*[.]csv'
FILE_FORMAT = (FORMAT_NAME = BRONZE.FF_CSV);
