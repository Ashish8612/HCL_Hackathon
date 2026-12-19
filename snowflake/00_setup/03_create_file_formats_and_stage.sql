-- ============================================================
-- Owner: Member 2 (Snowflake Ingestion & Bronze)
-- Purpose: Create CSV File Format and S3 External Stage
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;
USE SCHEMA BRONZE;

CREATE OR REPLACE FILE FORMAT BRONZE.FF_CSV
    TYPE = 'CSV'
    FIELD_DELIMITER = ','
    SKIP_HEADER = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    TRIM_SPACE = TRUE
    EMPTY_FIELD_AS_NULL = TRUE
    NULL_IF = ('', 'NULL', 'null');

CREATE OR REPLACE STAGE BRONZE.S3_RAW_STAGE
    URL = 's3://car-manufacturing-pipeline-webcoders/raw/'
    STORAGE_INTEGRATION = S3_ABC_MOTORS_INT
    FILE_FORMAT = BRONZE.FF_CSV;

-- Verify Snowflake can see all uploaded Day 1 / Day 2 / Day 3 CSV files
LIST @BRONZE.S3_RAW_STAGE;
