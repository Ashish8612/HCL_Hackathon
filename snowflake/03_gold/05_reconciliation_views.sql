-- ============================================================
-- Owner: Member 4 (Gold Layer & Data Warehouse)
-- Purpose: Source -> Bronze -> Silver -> Gold & CDC Reconciliation Views
-- Expected targets (README_Day2.txt & README_Day3.txt):
--   Day 1 : FACT_PRODUCTION = 18 completed | FACT_SALES = 13
--   Day 2 : Prod 2 INS / 1 UPD / 0 DEL -> 20 | Sales 2 INS / 1 UPD / 1 DEL -> 14
--   Day 3 : Prod 0 INS / 2 UPD / 1 DEL -> 19 | Sales 2 INS / 1 UPD / 1 DEL -> 15
--           (Note: README_Day3.txt prose says "14 sales", but actual math is 13 + 2 - 1 + 2 - 1 = 15.)
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- ============================================================
-- 1. Layer-by-Layer Row Count Reconciliation
--    (BRONZE vs QUARANTINE vs SILVER vs GOLD)
--    Note: For Production (26 Bronze -> 24 Silver Completed+CDC -> 19 Gold net),
--    differences reflect 2 'In Progress' Day 1 orders + CDC updates & 1 delete.
--    For Sales (21 Bronze -> 21 Silver Day1+CDC -> 15 Gold net),
--    differences reflect CDC updates & 2 deletes (INV00008, INV00010).
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_RECON_LAYER_COUNTS AS
SELECT
    'VEHICLE_MASTER'                                                                    AS entity,
    (SELECT COUNT(*) FROM BRONZE.RAW_VEHICLE_MASTER)                                    AS bronze_cnt,
    (SELECT COUNT(*) FROM AUDIT.QUARANTINE_RECORDS WHERE source_table = 'BRONZE.RAW_VEHICLE_MASTER') AS quarantine_cnt,
    (SELECT COUNT(*) FROM SILVER.VEHICLE_MASTER)                                        AS silver_cnt,
    (SELECT COUNT(*) FROM GOLD.DIM_VEHICLE WHERE vehicle_key <> -1)                     AS gold_cnt
UNION ALL
SELECT
    'REF_PLANT_MASTER',
    (SELECT COUNT(*) FROM BRONZE.RAW_REF_PLANT_MASTER),
    0,
    (SELECT COUNT(*) FROM SILVER.REF_PLANT_MASTER),
    (SELECT COUNT(*) FROM GOLD.DIM_PLANT WHERE plant_key <> -1)
UNION ALL
SELECT
    'REF_DEALER_MASTER',
    (SELECT COUNT(*) FROM BRONZE.RAW_REF_DEALER_MASTER),
    0,
    (SELECT COUNT(*) FROM SILVER.REF_DEALER_MASTER),
    (SELECT COUNT(*) FROM GOLD.DIM_DEALER WHERE dealer_key <> -1)
UNION ALL
SELECT
    'REF_CALENDAR',
    (SELECT COUNT(*) FROM BRONZE.RAW_REF_CALENDAR),
    0,
    (SELECT COUNT(*) FROM SILVER.REF_CALENDAR),
    (SELECT COUNT(*) FROM GOLD.DIM_DATE WHERE date_key <> -1)
UNION ALL
SELECT
    'PRODUCTION_ORDERS_DAY1_PLUS_CDC',
    (SELECT COUNT(*) FROM BRONZE.RAW_PRODUCTION_ORDERS)
      + (SELECT COUNT(*) FROM BRONZE.RAW_FACT_PRODUCTION_CDC),
    (SELECT COUNT(*) FROM AUDIT.QUARANTINE_RECORDS
      WHERE source_table IN ('BRONZE.RAW_PRODUCTION_ORDERS', 'BRONZE.RAW_FACT_PRODUCTION_CDC')),
    (SELECT COUNT(*) FROM SILVER.PRODUCTION_ORDERS WHERE UPPER(TRIM(status)) = 'COMPLETED')
      + (SELECT COUNT(*) FROM SILVER.FACT_PRODUCTION_CDC),
    (SELECT COUNT(*) FROM GOLD.FACT_PRODUCTION)
UNION ALL
SELECT
    'DEALER_SALES_DAY1_PLUS_CDC',
    (SELECT COUNT(*) FROM BRONZE.RAW_DEALER_SALES)
      + (SELECT COUNT(*) FROM BRONZE.RAW_FACT_SALES_CDC),
    (SELECT COUNT(*) FROM AUDIT.QUARANTINE_RECORDS
      WHERE source_table IN ('BRONZE.RAW_DEALER_SALES', 'BRONZE.RAW_FACT_SALES_CDC')),
    (SELECT COUNT(*) FROM SILVER.DEALER_SALES)
      + (SELECT COUNT(*) FROM SILVER.FACT_SALES_CDC),
    (SELECT COUNT(*) FROM GOLD.FACT_SALES);

-- ============================================================
-- 2. Day-over-Day CDC Operation Summary (INSERT / UPDATE / DELETE)
--    Compared against README_Day2.txt & README_Day3.txt expectations
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_RECON_CDC_DAILY AS
WITH actual_cdc AS (
    SELECT
        'PRODUCTION_CDC'                                                                AS stream,
        batch_id,
        SUM(CASE WHEN operation = 'INSERT' THEN 1 ELSE 0 END)                           AS actual_inserts,
        SUM(CASE WHEN operation = 'UPDATE' THEN 1 ELSE 0 END)                           AS actual_updates,
        SUM(CASE WHEN operation = 'DELETE' THEN 1 ELSE 0 END)                           AS actual_deletes
    FROM SILVER.FACT_PRODUCTION_CDC
    GROUP BY batch_id
    UNION ALL
    SELECT
        'SALES_CDC',
        batch_id,
        SUM(CASE WHEN operation = 'INSERT' THEN 1 ELSE 0 END),
        SUM(CASE WHEN operation = 'UPDATE' THEN 1 ELSE 0 END),
        SUM(CASE WHEN operation = 'DELETE' THEN 1 ELSE 0 END)
    FROM SILVER.FACT_SALES_CDC
    GROUP BY batch_id
),
expected_cdc AS (
    SELECT 'PRODUCTION_CDC' AS stream, 'DAY2' AS batch_id, 2 AS expected_inserts, 1 AS expected_updates, 0 AS expected_deletes
    UNION ALL
    SELECT 'PRODUCTION_CDC', 'DAY3', 0, 2, 1
    UNION ALL
    SELECT 'SALES_CDC',      'DAY2', 2, 1, 1
    UNION ALL
    SELECT 'SALES_CDC',      'DAY3', 2, 1, 1
)
SELECT
    e.stream,
    e.batch_id,
    e.expected_inserts,
    COALESCE(a.actual_inserts, 0)                                                       AS actual_inserts,
    e.expected_updates,
    COALESCE(a.actual_updates, 0)                                                       AS actual_updates,
    e.expected_deletes,
    COALESCE(a.actual_deletes, 0)                                                       AS actual_deletes,
    CASE
        WHEN COALESCE(a.actual_inserts, 0) = e.expected_inserts
         AND COALESCE(a.actual_updates, 0) = e.expected_updates
         AND COALESCE(a.actual_deletes, 0) = e.expected_deletes
        THEN 'PASS'
        ELSE 'FAIL'
    END                                                                                 AS status
FROM expected_cdc e
LEFT JOIN actual_cdc a
    ON e.stream = a.stream AND e.batch_id = a.batch_id
ORDER BY e.stream, e.batch_id;

-- ============================================================
-- 3. Final Fact Count Reconciliation (Source After-Images vs GOLD)
--    Expected after Day 3: FACT_PRODUCTION = 19, FACT_SALES = 15
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_RECON_FACT_COUNTS AS
WITH expected_prod AS (
    SELECT production_order_id, vin, operation
    FROM (
        SELECT
            production_order_id,
            vin,
            'INSERT' AS operation,
            actual_completion AS eff_ts,
            1 AS prio
        FROM SILVER.PRODUCTION_ORDERS
        WHERE UPPER(TRIM(status)) = 'COMPLETED'
        UNION ALL
        SELECT
            production_order_id,
            vin,
            operation,
            change_timestamp AS eff_ts,
            2 AS prio
        FROM SILVER.FACT_PRODUCTION_CDC
    )
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY production_order_id, vin
        ORDER BY prio DESC, eff_ts DESC
    ) = 1
),
expected_sales AS (
    SELECT invoice_id, invoice_line_no, operation
    FROM (
        SELECT
            invoice_id,
            invoice_line_no,
            'INSERT' AS operation,
            TO_TIMESTAMP_NTZ(invoice_date) AS eff_ts,
            1 AS prio
        FROM SILVER.DEALER_SALES
        UNION ALL
        SELECT
            invoice_id,
            invoice_line_no,
            operation,
            change_timestamp AS eff_ts,
            2 AS prio
        FROM SILVER.FACT_SALES_CDC
    )
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY invoice_id, invoice_line_no
        ORDER BY prio DESC, eff_ts DESC
    ) = 1
)
SELECT
    'GOLD.FACT_PRODUCTION'                                                              AS fact_table,
    (SELECT COUNT(*) FROM expected_prod WHERE operation <> 'DELETE')                    AS expected_final_rows,
    (SELECT COUNT(*) FROM GOLD.FACT_PRODUCTION)                                         AS actual_gold_rows,
    (SELECT COUNT(*) FROM GOLD.FACT_PRODUCTION)
      - (SELECT COUNT(*) FROM expected_prod WHERE operation <> 'DELETE')                AS row_variance,
    CASE
        WHEN (SELECT COUNT(*) FROM GOLD.FACT_PRODUCTION)
           = (SELECT COUNT(*) FROM expected_prod WHERE operation <> 'DELETE')
        THEN 'PASS' ELSE 'FAIL'
    END                                                                                 AS status
UNION ALL
SELECT
    'GOLD.FACT_SALES',
    (SELECT COUNT(*) FROM expected_sales WHERE operation <> 'DELETE'),
    (SELECT COUNT(*) FROM GOLD.FACT_SALES),
    (SELECT COUNT(*) FROM GOLD.FACT_SALES)
      - (SELECT COUNT(*) FROM expected_sales WHERE operation <> 'DELETE'),
    CASE
        WHEN (SELECT COUNT(*) FROM GOLD.FACT_SALES)
           = (SELECT COUNT(*) FROM expected_sales WHERE operation <> 'DELETE')
        THEN 'PASS' ELSE 'FAIL'
    END;

-- ============================================================
-- 4. Sales Monetary Reconciliation (Expected Silver+CDC vs GOLD)
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_RECON_SALES_MONETARY AS
WITH expected_sales_final AS (
    SELECT
        invoice_id,
        invoice_line_no,
        currency,
        gross_amount,
        discount_amount,
        net_sales_amount,
        operation
    FROM (
        SELECT
            invoice_id,
            invoice_line_no,
            currency,
            gross_amount,
            discount_amount,
            net_sales_amount,
            'INSERT' AS operation,
            TO_TIMESTAMP_NTZ(invoice_date) AS eff_ts,
            1 AS prio
        FROM SILVER.DEALER_SALES
        UNION ALL
        SELECT
            invoice_id,
            invoice_line_no,
            currency,
            gross_amount,
            discount_amount,
            net_sales_amount,
            operation,
            change_timestamp AS eff_ts,
            2 AS prio
        FROM SILVER.FACT_SALES_CDC
    )
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY invoice_id, invoice_line_no
        ORDER BY prio DESC, eff_ts DESC
    ) = 1
),
expected_totals AS (
    SELECT
        currency,
        COUNT(*)                         AS expected_invoice_lines,
        ROUND(SUM(gross_amount), 2)      AS expected_gross_amount,
        ROUND(SUM(discount_amount), 2)   AS expected_discount_amount,
        ROUND(SUM(net_sales_amount), 2)  AS expected_net_sales_amount
    FROM expected_sales_final
    WHERE operation <> 'DELETE'
    GROUP BY currency
),
gold_totals AS (
    SELECT
        currency,
        COUNT(*)                         AS gold_invoice_lines,
        ROUND(SUM(gross_amount), 2)      AS gold_gross_amount,
        ROUND(SUM(discount_amount), 2)   AS gold_discount_amount,
        ROUND(SUM(net_sales_amount), 2)  AS gold_net_sales_amount
    FROM GOLD.FACT_SALES
    GROUP BY currency
)
SELECT
    COALESCE(e.currency, g.currency)                                                    AS currency,
    COALESCE(e.expected_invoice_lines, 0)                                               AS expected_invoice_lines,
    COALESCE(g.gold_invoice_lines, 0)                                                   AS gold_invoice_lines,
    COALESCE(e.expected_gross_amount, 0)                                                AS expected_gross_amount,
    COALESCE(g.gold_gross_amount, 0)                                                    AS gold_gross_amount,
    COALESCE(e.expected_discount_amount, 0)                                             AS expected_discount_amount,
    COALESCE(g.gold_discount_amount, 0)                                                 AS gold_discount_amount,
    COALESCE(e.expected_net_sales_amount, 0)                                            AS expected_net_sales_amount,
    COALESCE(g.gold_net_sales_amount, 0)                                                AS gold_net_sales_amount,
    ROUND(COALESCE(g.gold_net_sales_amount, 0) - COALESCE(e.expected_net_sales_amount, 0), 2) AS net_variance,
    CASE
        WHEN COALESCE(e.expected_invoice_lines, 0) = COALESCE(g.gold_invoice_lines, 0)
         AND ABS(COALESCE(g.gold_net_sales_amount, 0) - COALESCE(e.expected_net_sales_amount, 0)) < 0.01
        THEN 'PASS' ELSE 'FAIL'
    END                                                                                 AS status
FROM expected_totals e
FULL OUTER JOIN gold_totals g
    ON e.currency = g.currency;

-- ============================================================
-- 5. Quarantine & Exception Summary
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_RECON_QUARANTINE_SUMMARY AS
SELECT
    source_table,
    error_reason,
    COUNT(*)                                                                            AS quarantined_cnt,
    MAX(quarantined_at)                                                                 AS last_quarantined_at
FROM AUDIT.QUARANTINE_RECORDS
GROUP BY source_table, error_reason
ORDER BY source_table, error_reason;
