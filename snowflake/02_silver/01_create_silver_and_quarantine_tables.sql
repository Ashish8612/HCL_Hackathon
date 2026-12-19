-- ============================================================
-- Owner: Member 3 (Silver Layer & Data Quality)
-- Purpose: Create cleaned Silver tables and Quarantine/Exception table
-- ============================================================

-- TODO: Define typed & conformed Silver tables:
-- 1. SILVER.VEHICLE_MASTER
-- 2. SILVER.PRODUCTION_ORDERS
-- 3. SILVER.QUALITY_INSPECTION_DETAIL  (retain detailed inspections here to avoid Gold double-counting)
-- 4. SILVER.DEALER_SALES
-- 5. SILVER.REF_MODEL_CATALOG, REF_PLANT_MASTER, REF_DEALER_MASTER

-- TODO: Define Quarantine table:
-- 6. AUDIT.QUARANTINE_RECORDS (source_table, raw_payload, error_reason, load_batch_id, quarantined_at)
