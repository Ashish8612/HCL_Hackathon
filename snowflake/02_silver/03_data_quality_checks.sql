-- ============================================================
-- Owner: Member 3 (Silver Layer & Data Quality)
-- Purpose: Data quality validation & audit queries after Silver load
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- 1. Bronze vs Silver row count check
SELECT 'VEHICLE_MASTER'      AS entity, (SELECT COUNT(*) FROM BRONZE.RAW_VEHICLE_MASTER)      AS bronze_cnt, (SELECT COUNT(*) FROM SILVER.VEHICLE_MASTER)      AS silver_cnt
UNION ALL
SELECT 'PRODUCTION_ORDERS',  (SELECT COUNT(*) FROM BRONZE.RAW_PRODUCTION_ORDERS),  (SELECT COUNT(*) FROM SILVER.PRODUCTION_ORDERS)
UNION ALL
SELECT 'DEALER_SALES',       (SELECT COUNT(*) FROM BRONZE.RAW_DEALER_SALES),       (SELECT COUNT(*) FROM SILVER.DEALER_SALES)
UNION ALL
SELECT 'REF_MODEL_CATALOG',  (SELECT COUNT(*) FROM BRONZE.RAW_REF_MODEL_CATALOG),  (SELECT COUNT(*) FROM SILVER.REF_MODEL_CATALOG)
UNION ALL
SELECT 'REF_PLANT_MASTER',   (SELECT COUNT(*) FROM BRONZE.RAW_REF_PLANT_MASTER),   (SELECT COUNT(*) FROM SILVER.REF_PLANT_MASTER)
UNION ALL
SELECT 'REF_DEALER_MASTER',  (SELECT COUNT(*) FROM BRONZE.RAW_REF_DEALER_MASTER),  (SELECT COUNT(*) FROM SILVER.REF_DEALER_MASTER)
UNION ALL
SELECT 'REF_CALENDAR',       (SELECT COUNT(*) FROM BRONZE.RAW_REF_CALENDAR),       (SELECT COUNT(*) FROM SILVER.REF_CALENDAR)
UNION ALL
SELECT 'FACT_PRODUCTION_CDC',(SELECT COUNT(*) FROM BRONZE.RAW_FACT_PRODUCTION_CDC),(SELECT COUNT(*) FROM SILVER.FACT_PRODUCTION_CDC)
UNION ALL
SELECT 'FACT_SALES_CDC',     (SELECT COUNT(*) FROM BRONZE.RAW_FACT_SALES_CDC),     (SELECT COUNT(*) FROM SILVER.FACT_SALES_CDC);

-- 2. Invalid or missing VINs in Silver (expected: 0 rows)
SELECT 'VEHICLE_MASTER' AS tbl, vin FROM SILVER.VEHICLE_MASTER WHERE vin IS NULL OR LENGTH(vin) <> 17
UNION ALL
SELECT 'PRODUCTION_ORDERS', vin FROM SILVER.PRODUCTION_ORDERS WHERE vin IS NULL OR LENGTH(vin) <> 17
UNION ALL
SELECT 'DEALER_SALES', vin FROM SILVER.DEALER_SALES WHERE vin IS NULL OR LENGTH(vin) <> 17;

-- 3. Duplicate business keys in Silver (expected: 0 rows)
SELECT 'VEHICLE_MASTER' AS tbl, vin AS key_val, COUNT(*) AS cnt FROM SILVER.VEHICLE_MASTER GROUP BY vin HAVING COUNT(*) > 1
UNION ALL
SELECT 'PRODUCTION_ORDERS', production_order_id || '|' || vin, COUNT(*) FROM SILVER.PRODUCTION_ORDERS GROUP BY production_order_id, vin HAVING COUNT(*) > 1
UNION ALL
SELECT 'DEALER_SALES', invoice_id || '|' || invoice_line_no, COUNT(*) FROM SILVER.DEALER_SALES GROUP BY invoice_id, invoice_line_no HAVING COUNT(*) > 1;

-- 4. Day 1 Production Order status breakdown (expect: 18 Completed, 2 In Progress)
SELECT status, COUNT(*) AS order_cnt
FROM SILVER.PRODUCTION_ORDERS
GROUP BY status;

-- 5. Timestamp & monetary sanity checks (expected: 0 rows)
SELECT production_order_id, actual_start, actual_completion
FROM SILVER.PRODUCTION_ORDERS
WHERE actual_completion IS NOT NULL AND actual_completion < actual_start;

SELECT invoice_id, gross_amount, discount_amount, net_sales_amount
FROM SILVER.DEALER_SALES
WHERE ABS((gross_amount - discount_amount) - net_sales_amount) > 0.01;

-- 6. Orphan reference key checks (expected: 0 rows)
SELECT 'PRODUCTION_UNKNOWN_PLANT' AS check_name, COUNT(*) AS issue_cnt
FROM SILVER.PRODUCTION_ORDERS p
LEFT JOIN SILVER.REF_PLANT_MASTER pl ON p.plant_code = pl.plant_code
WHERE pl.plant_code IS NULL
UNION ALL
SELECT 'SALES_UNKNOWN_DEALER', COUNT(*)
FROM SILVER.DEALER_SALES s
LEFT JOIN SILVER.REF_DEALER_MASTER d ON s.dealer_code = d.dealer_code
WHERE d.dealer_code IS NULL
UNION ALL
SELECT 'VEHICLE_UNKNOWN_MODEL', COUNT(*)
FROM SILVER.VEHICLE_MASTER v
LEFT JOIN SILVER.REF_MODEL_CATALOG m ON v.model_code = m.model_code
WHERE m.model_code IS NULL;

-- 7. CDC operation summary by batch
-- Expect Production: DAY2 = 2 INS / 1 UPD, DAY3 = 2 UPD / 1 DEL
-- Expect Sales:      DAY2 = 2 INS / 1 UPD / 1 DEL, DAY3 = 2 INS / 1 UPD / 1 DEL
SELECT 'PRODUCTION_CDC' AS stream, batch_id, operation, COUNT(*) AS cnt
FROM SILVER.FACT_PRODUCTION_CDC
GROUP BY batch_id, operation
UNION ALL
SELECT 'SALES_CDC', batch_id, operation, COUNT(*)
FROM SILVER.FACT_SALES_CDC
GROUP BY batch_id, operation
ORDER BY 1, 2, 3;

-- 8. Quarantine summary by source table & error reason
SELECT source_table, error_reason, COUNT(*) AS quarantined_cnt
FROM AUDIT.QUARANTINE_RECORDS
GROUP BY source_table, error_reason
ORDER BY 1, 2;
