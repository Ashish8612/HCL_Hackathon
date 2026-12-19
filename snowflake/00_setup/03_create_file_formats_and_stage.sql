-- ============================================================
-- Owner: Member 2 (Snowflake Ingestion & Bronze)
-- Purpose: Create CSV / JSON File Formats and S3 External Stage
-- ============================================================

-- TODO:
-- 1. CREATE FILE FORMAT BRONZE.FF_CSV  (TYPE = 'CSV', SKIP_HEADER = 1, ...)
-- 2. CREATE FILE FORMAT BRONZE.FF_JSON (TYPE = 'JSON', STRIP_OUTER_ARRAY = TRUE, ...)
-- 3. CREATE STAGE BRONZE.S3_RAW_STAGE  (URL = 's3://<S3_BUCKET_NAME>/raw/', STORAGE_INTEGRATION = S3_ABC_MOTORS_INT)
-- 4. Verify access with: LIST @BRONZE.S3_RAW_STAGE;
