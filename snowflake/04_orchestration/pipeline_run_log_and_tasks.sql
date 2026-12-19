-- ============================================================
-- Owner: Shared / Orchestration Lead
-- Purpose: Pipeline Audit Run Log & Snowflake Task DAG Skeleton
--          (Bronze -> Silver -> Gold -> Reconciliation)
-- Note: Tasks are created in SUSPENDED state to avoid idle credit usage.
-- For this college hackathon demo, manual sequential execution is recommended
-- (see docs/demo_checklist.md). Automated Task DAG scheduling is OPTIONAL.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- ============================================================
-- 1. Pipeline Run Audit & Watermark Log Table
-- ============================================================
CREATE TABLE IF NOT EXISTS AUDIT.PIPELINE_RUN_LOG (
    run_id          NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
    batch_id        STRING,                 -- e.g., 'DAY1', 'DAY2', 'DAY3'
    layer_name      STRING,                 -- 'BRONZE', 'SILVER', 'GOLD', 'RECON'
    task_name       STRING,
    status          STRING,                 -- 'STARTED', 'SUCCESS', 'FAILED'
    rows_affected   NUMBER,
    error_message   STRING,
    started_at      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    completed_at    TIMESTAMP_NTZ
);

-- ============================================================
-- 2. Optional Watermark Tracking Table (for incremental loads)
-- ============================================================
CREATE TABLE IF NOT EXISTS AUDIT.PIPELINE_WATERMARKS (
    stream_name        STRING PRIMARY KEY,  -- e.g., 'PRODUCTION_CDC', 'SALES_CDC'
    last_batch_id      STRING,
    last_change_ts     TIMESTAMP_NTZ,
    updated_at         TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- ============================================================
-- 3. Snowflake Task DAG Skeleton (Bronze -> Silver -> Gold -> Recon)
--    Tip: Wrap each layer's SQL from 01_bronze/, 02_silver/, 03_gold/
--    inside stored procedures (e.g., SP_LOAD_BRONZE()) before resuming.
-- ============================================================

-- Root Task: Runs daily at 06:00 IST (00:30 UTC)
CREATE OR REPLACE TASK AUDIT.TASK_01_BRONZE_INGEST
    WAREHOUSE = ABC_MOTORS_WH
    SCHEDULE = 'USING CRON 30 0 * * * UTC'
    COMMENT = 'Step 1: COPY INTO Bronze raw tables from S3 external stage'
AS
    INSERT INTO AUDIT.PIPELINE_RUN_LOG (batch_id, layer_name, task_name, status, completed_at)
    VALUES ('SCHEDULED', 'BRONZE', 'TASK_01_BRONZE_INGEST', 'SUCCESS', CURRENT_TIMESTAMP());
    -- TODO: Replace with CALL BRONZE.SP_LOAD_BRONZE();

-- Child Task 1: Depends on Bronze
CREATE OR REPLACE TASK AUDIT.TASK_02_SILVER_TRANSFORM
    WAREHOUSE = ABC_MOTORS_WH
    AFTER AUDIT.TASK_01_BRONZE_INGEST
    COMMENT = 'Step 2: Clean, standardize, quarantine, deduplicate Bronze -> Silver'
AS
    INSERT INTO AUDIT.PIPELINE_RUN_LOG (batch_id, layer_name, task_name, status, completed_at)
    VALUES ('SCHEDULED', 'SILVER', 'TASK_02_SILVER_TRANSFORM', 'SUCCESS', CURRENT_TIMESTAMP());
    -- TODO: Replace with CALL SILVER.SP_LOAD_SILVER();

-- Child Task 2: Depends on Silver
CREATE OR REPLACE TASK AUDIT.TASK_03_GOLD_MERGE
    WAREHOUSE = ABC_MOTORS_WH
    AFTER AUDIT.TASK_02_SILVER_TRANSFORM
    COMMENT = 'Step 3: Idempotent MERGE of 5 Dimensions + 2 Facts + Backfill'
AS
    INSERT INTO AUDIT.PIPELINE_RUN_LOG (batch_id, layer_name, task_name, status, completed_at)
    VALUES ('SCHEDULED', 'GOLD', 'TASK_03_GOLD_MERGE', 'SUCCESS', CURRENT_TIMESTAMP());
    -- TODO: Replace with CALL GOLD.SP_LOAD_GOLD();

-- Child Task 3: Depends on Gold
CREATE OR REPLACE TASK AUDIT.TASK_04_RECON_CHECK
    WAREHOUSE = ABC_MOTORS_WH
    AFTER AUDIT.TASK_03_GOLD_MERGE
    COMMENT = 'Step 4: Log reconciliation status from VW_RECON_FACT_COUNTS'
AS
    INSERT INTO AUDIT.PIPELINE_RUN_LOG (batch_id, layer_name, task_name, status, rows_affected, completed_at)
    SELECT
        'SCHEDULED',
        'RECON',
        'TASK_04_RECON_CHECK',
        CASE WHEN COUNT_IF(status = 'FAIL') = 0 THEN 'SUCCESS' ELSE 'FAILED' END,
        SUM(actual_gold_rows),
        CURRENT_TIMESTAMP()
    FROM GOLD.VW_RECON_FACT_COUNTS;

-- ============================================================
-- 4. Enabling / Running / Monitoring Commands (uncomment when ready)
-- ============================================================
-- Enable child tasks BEFORE the root task:
-- ALTER TASK AUDIT.TASK_04_RECON_CHECK RESUME;
-- ALTER TASK AUDIT.TASK_03_GOLD_MERGE RESUME;
-- ALTER TASK AUDIT.TASK_02_SILVER_TRANSFORM RESUME;
-- ALTER TASK AUDIT.TASK_01_BRONZE_INGEST RESUME;

-- Trigger one manual run for testing:
-- EXECUTE TASK AUDIT.TASK_01_BRONZE_INGEST;

-- Check task history & run log:
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY()) ORDER BY SCHEDULED_TIME DESC LIMIT 20;
-- SELECT * FROM AUDIT.PIPELINE_RUN_LOG ORDER BY run_id DESC;

-- Suspend root task after demo to stop scheduled credit usage:
-- ALTER TASK AUDIT.TASK_01_BRONZE_INGEST SUSPEND;
