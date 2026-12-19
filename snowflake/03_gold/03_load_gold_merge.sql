-- ============================================================
-- Owner: Member 4 (Gold Layer & Data Warehouse)
-- Purpose: Idempotent MERGE loads from SILVER -> GOLD
-- Sequence: Dimensions -> Day 1 Facts -> Day 2 CDC -> Day 3 CDC -> Backfill
-- Note: Physical DELETE assumption for CDC deletes (per README_Day2/Day3)
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- ============================================================
-- PART A: MERGE the 5 Conformed Dimensions from SILVER
-- ============================================================
MERGE INTO GOLD.DIM_DATE t
USING (
    SELECT date_key, full_date, day, month, quarter, year, week, day_name
    FROM SILVER.REF_CALENDAR
) s
ON t.date_key = s.date_key
WHEN MATCHED THEN UPDATE SET
    t.full_date  = s.full_date,
    t.day        = s.day,
    t.month      = s.month,
    t.quarter    = s.quarter,
    t.year       = s.year,
    t.week       = s.week,
    t.day_name   = s.day_name,
    t._loaded_at = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (date_key, full_date, day, month, quarter, year, week, day_name)
VALUES (s.date_key, s.full_date, s.day, s.month, s.quarter, s.year, s.week, s.day_name);

MERGE INTO GOLD.DIM_VEHICLE t
USING (
    SELECT
        v.vin,
        v.model_code,
        m.model_name,
        m.body_type,
        v.variant,
        COALESCE(v.engine_type, m.engine_type) AS engine_type,
        COALESCE(v.fuel_type, m.fuel_type)     AS fuel_type,
        v.model_year
    FROM SILVER.VEHICLE_MASTER v
    LEFT JOIN SILVER.REF_MODEL_CATALOG m
        ON v.model_code = m.model_code
) s
ON t.vin = s.vin
WHEN MATCHED THEN UPDATE SET
    t.model_code  = s.model_code,
    t.model_name  = s.model_name,
    t.body_type   = s.body_type,
    t.variant     = s.variant,
    t.engine_type = s.engine_type,
    t.fuel_type   = s.fuel_type,
    t.model_year  = s.model_year,
    t._loaded_at  = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (vin, model_code, model_name, body_type, variant, engine_type, fuel_type, model_year)
VALUES (s.vin, s.model_code, s.model_name, s.body_type, s.variant, s.engine_type, s.fuel_type, s.model_year);

MERGE INTO GOLD.DIM_PLANT t
USING (
    SELECT plant_code, plant_name, city, state, country, daily_capacity_units
    FROM SILVER.REF_PLANT_MASTER
) s
ON t.plant_code = s.plant_code
WHEN MATCHED THEN UPDATE SET
    t.plant_name           = s.plant_name,
    t.city                 = s.city,
    t.state                = s.state,
    t.country              = s.country,
    t.daily_capacity_units = s.daily_capacity_units,
    t._loaded_at           = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (plant_code, plant_name, city, state, country, daily_capacity_units)
VALUES (s.plant_code, s.plant_name, s.city, s.state, s.country, s.daily_capacity_units);

MERGE INTO GOLD.DIM_DEALER t
USING (
    SELECT dealer_code, dealer_name, region, city, state
    FROM SILVER.REF_DEALER_MASTER
) s
ON t.dealer_code = s.dealer_code
WHEN MATCHED THEN UPDATE SET
    t.dealer_name = s.dealer_name,
    t.region      = s.region,
    t.city        = s.city,
    t.state       = s.state,
    t._loaded_at  = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (dealer_code, dealer_name, region, city, state)
VALUES (s.dealer_code, s.dealer_name, s.region, s.city, s.state);

-- Register any newly arriving defect codes from CDC automatically
MERGE INTO GOLD.DIM_DEFECT t
USING (
    SELECT DISTINCT primary_defect_code AS defect_code
    FROM SILVER.FACT_PRODUCTION_CDC
    WHERE primary_defect_code IS NOT NULL
) s
ON t.defect_code = s.defect_code
WHEN NOT MATCHED THEN INSERT (defect_code, defect_category, severity, defect_description)
VALUES (s.defect_code, 'Unclassified', 'Unknown', 'Auto-registered from CDC stream');

-- ============================================================
-- PART B: DAY 1 Initial Load (Completed orders = 18, Sales = 13)
-- Note: Guarded so re-running Day 1 never overwrites Day 2/Day 3 updates
-- ============================================================
MERGE INTO GOLD.FACT_PRODUCTION t
USING (
    SELECT
        p.production_order_id,
        p.vin,
        COALESCE(dt.date_key, -1)    AS date_key,
        COALESCE(dv.vehicle_key, -1) AS vehicle_key,
        COALESCE(dp.plant_key, -1)   AS plant_key,
        COALESCE(dd.defect_key, 0)   AS defect_key, -- 'NONE' (No Defect) by default for Day 1
        p.units_produced,
        p.actual_hours,
        0::NUMBER(10,2)              AS rework_hours,
        0::INT                       AS defect_count,
        1::INT                       AS first_pass_flag,
        'DAY1'                       AS load_batch_id,
        p.actual_completion          AS last_change_ts
    FROM SILVER.PRODUCTION_ORDERS p
    LEFT JOIN GOLD.DIM_DATE    dt ON p.completion_date = dt.full_date
    LEFT JOIN GOLD.DIM_VEHICLE dv ON p.vin             = dv.vin
    LEFT JOIN GOLD.DIM_PLANT   dp ON p.plant_code      = dp.plant_code
    LEFT JOIN GOLD.DIM_DEFECT  dd ON dd.defect_code    = 'NONE'
    WHERE UPPER(TRIM(p.status)) = 'COMPLETED'
) s
ON t.production_order_id = s.production_order_id
AND t.vin = s.vin
WHEN MATCHED AND t.load_batch_id = 'DAY1' THEN UPDATE SET
    t.date_key        = s.date_key,
    t.vehicle_key     = s.vehicle_key,
    t.plant_key       = s.plant_key,
    t.units_produced  = s.units_produced,
    t.actual_hours    = s.actual_hours,
    t.last_change_ts  = s.last_change_ts,
    t._loaded_at      = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    production_order_id, vin, date_key, vehicle_key, plant_key, defect_key,
    units_produced, actual_hours, rework_hours, defect_count, first_pass_flag,
    load_batch_id, last_change_ts
)
VALUES (
    s.production_order_id, s.vin, s.date_key, s.vehicle_key, s.plant_key, s.defect_key,
    s.units_produced, s.actual_hours, s.rework_hours, s.defect_count, s.first_pass_flag,
    s.load_batch_id, s.last_change_ts
);

MERGE INTO GOLD.FACT_SALES t
USING (
    SELECT
        s.invoice_id,
        s.invoice_line_no,
        s.vin,
        COALESCE(dt.date_key, -1)    AS date_key,
        COALESCE(dv.vehicle_key, -1) AS vehicle_key,
        COALESCE(dl.dealer_key, -1)  AS dealer_key,
        s.units_sold,
        s.gross_amount,
        s.discount_amount,
        s.net_sales_amount,
        s.currency,
        'DAY1'                       AS load_batch_id,
        TO_TIMESTAMP_NTZ(s.invoice_date) AS last_change_ts
    FROM SILVER.DEALER_SALES s
    LEFT JOIN GOLD.DIM_DATE    dt ON s.invoice_date = dt.full_date
    LEFT JOIN GOLD.DIM_VEHICLE dv ON s.vin          = dv.vin
    LEFT JOIN GOLD.DIM_DEALER  dl ON s.dealer_code  = dl.dealer_code
) src
ON t.invoice_id = src.invoice_id
AND t.invoice_line_no = src.invoice_line_no
WHEN MATCHED AND t.load_batch_id = 'DAY1' THEN UPDATE SET
    t.vin              = src.vin,
    t.date_key         = src.date_key,
    t.vehicle_key      = src.vehicle_key,
    t.dealer_key       = src.dealer_key,
    t.units_sold       = src.units_sold,
    t.gross_amount     = src.gross_amount,
    t.discount_amount  = src.discount_amount,
    t.net_sales_amount = src.net_sales_amount,
    t.currency         = src.currency,
    t.last_change_ts   = src.last_change_ts,
    t._loaded_at       = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    invoice_id, invoice_line_no, vin, date_key, vehicle_key, dealer_key,
    units_sold, gross_amount, discount_amount, net_sales_amount, currency,
    load_batch_id, last_change_ts
)
VALUES (
    src.invoice_id, src.invoice_line_no, src.vin, src.date_key, src.vehicle_key, src.dealer_key,
    src.units_sold, src.gross_amount, src.discount_amount, src.net_sales_amount, src.currency,
    src.load_batch_id, src.last_change_ts
);

-- ============================================================
-- PART C: DAY 2 Incremental CDC (Expected: Prod=20, Sales=14)
-- Production: 2 INSERT (PO00019, PO00020), 1 UPDATE (PO00006), 0 DELETE
-- Sales:      2 INSERT (INV00014, INV00015), 1 UPDATE (INV00005), 1 DELETE (INV00008)
-- ============================================================
MERGE INTO GOLD.FACT_PRODUCTION t
USING (
    SELECT
        c.production_order_id,
        c.vin,
        COALESCE(dt.date_key, -1)    AS date_key,
        COALESCE(dv.vehicle_key, -1) AS vehicle_key,
        COALESCE(dp.plant_key, -1)   AS plant_key,
        COALESCE(dd.defect_key, -1)  AS defect_key,
        c.units_produced,
        c.actual_hours,
        c.rework_hours,
        c.defect_count,
        c.first_pass_flag,
        c.operation,
        c.batch_id,
        c.change_timestamp
    FROM SILVER.FACT_PRODUCTION_CDC c
    LEFT JOIN GOLD.DIM_DATE    dt ON c.completion_date     = dt.full_date
    LEFT JOIN GOLD.DIM_VEHICLE dv ON c.vin                 = dv.vin
    LEFT JOIN GOLD.DIM_PLANT   dp ON c.plant_code          = dp.plant_code
    LEFT JOIN GOLD.DIM_DEFECT  dd ON c.primary_defect_code = dd.defect_code
    WHERE c.batch_id = 'DAY2'
) s
ON t.production_order_id = s.production_order_id
AND t.vin = s.vin
WHEN MATCHED AND s.operation = 'DELETE'
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN DELETE
WHEN MATCHED AND s.operation IN ('INSERT', 'UPDATE')
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN UPDATE SET
        t.date_key        = s.date_key,
        t.vehicle_key     = s.vehicle_key,
        t.plant_key       = s.plant_key,
        t.defect_key      = s.defect_key,
        t.units_produced  = s.units_produced,
        t.actual_hours    = s.actual_hours,
        t.rework_hours    = s.rework_hours,
        t.defect_count    = s.defect_count,
        t.first_pass_flag = s.first_pass_flag,
        t.load_batch_id   = s.batch_id,
        t.last_change_ts  = s.change_timestamp,
        t._loaded_at      = CURRENT_TIMESTAMP()
WHEN NOT MATCHED AND s.operation IN ('INSERT', 'UPDATE')
    THEN INSERT (
        production_order_id, vin, date_key, vehicle_key, plant_key, defect_key,
        units_produced, actual_hours, rework_hours, defect_count, first_pass_flag,
        load_batch_id, last_change_ts
    )
    VALUES (
        s.production_order_id, s.vin, s.date_key, s.vehicle_key, s.plant_key, s.defect_key,
        s.units_produced, s.actual_hours, s.rework_hours, s.defect_count, s.first_pass_flag,
        s.batch_id, s.change_timestamp
    );

MERGE INTO GOLD.FACT_SALES t
USING (
    SELECT
        c.invoice_id,
        c.invoice_line_no,
        c.vin,
        COALESCE(dt.date_key, -1)    AS date_key,
        COALESCE(dv.vehicle_key, -1) AS vehicle_key,
        COALESCE(dl.dealer_key, -1)  AS dealer_key,
        c.units_sold,
        c.gross_amount,
        c.discount_amount,
        c.net_sales_amount,
        c.currency,
        c.operation,
        c.batch_id,
        c.change_timestamp
    FROM SILVER.FACT_SALES_CDC c
    LEFT JOIN GOLD.DIM_DATE    dt ON c.invoice_date = dt.full_date
    LEFT JOIN GOLD.DIM_VEHICLE dv ON c.vin          = dv.vin
    LEFT JOIN GOLD.DIM_DEALER  dl ON c.dealer_code  = dl.dealer_code
    WHERE c.batch_id = 'DAY2'
) s
ON t.invoice_id = s.invoice_id
AND t.invoice_line_no = s.invoice_line_no
WHEN MATCHED AND s.operation = 'DELETE'
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN DELETE
WHEN MATCHED AND s.operation IN ('INSERT', 'UPDATE')
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN UPDATE SET
        t.vin              = s.vin,
        t.date_key         = s.date_key,
        t.vehicle_key      = s.vehicle_key,
        t.dealer_key       = s.dealer_key,
        t.units_sold       = s.units_sold,
        t.gross_amount     = s.gross_amount,
        t.discount_amount  = s.discount_amount,
        t.net_sales_amount = s.net_sales_amount,
        t.currency         = s.currency,
        t.load_batch_id    = s.batch_id,
        t.last_change_ts   = s.change_timestamp,
        t._loaded_at       = CURRENT_TIMESTAMP()
WHEN NOT MATCHED AND s.operation IN ('INSERT', 'UPDATE')
    THEN INSERT (
        invoice_id, invoice_line_no, vin, date_key, vehicle_key, dealer_key,
        units_sold, gross_amount, discount_amount, net_sales_amount, currency,
        load_batch_id, last_change_ts
    )
    VALUES (
        s.invoice_id, s.invoice_line_no, s.vin, s.date_key, s.vehicle_key, s.dealer_key,
        s.units_sold, s.gross_amount, s.discount_amount, s.net_sales_amount, s.currency,
        s.batch_id, s.change_timestamp
    );

-- ============================================================
-- PART D: DAY 3 Incremental CDC (Expected: Prod=19, Sales=15)
-- Production: 0 INSERT, 2 UPDATE (PO00020, PO00012), 1 DELETE (PO00018) -> 20 - 1 = 19
-- Sales:      2 INSERT (INV00016, INV00017), 1 UPDATE (INV00014), 1 DELETE (INV00010) -> 14 + 2 - 1 = 15
--             (Note: README_Day3.txt prose contains a typo saying 14; actual row math is 15.)
-- ============================================================
MERGE INTO GOLD.FACT_PRODUCTION t
USING (
    SELECT
        c.production_order_id,
        c.vin,
        COALESCE(dt.date_key, -1)    AS date_key,
        COALESCE(dv.vehicle_key, -1) AS vehicle_key,
        COALESCE(dp.plant_key, -1)   AS plant_key,
        COALESCE(dd.defect_key, -1)  AS defect_key,
        c.units_produced,
        c.actual_hours,
        c.rework_hours,
        c.defect_count,
        c.first_pass_flag,
        c.operation,
        c.batch_id,
        c.change_timestamp
    FROM SILVER.FACT_PRODUCTION_CDC c
    LEFT JOIN GOLD.DIM_DATE    dt ON c.completion_date     = dt.full_date
    LEFT JOIN GOLD.DIM_VEHICLE dv ON c.vin                 = dv.vin
    LEFT JOIN GOLD.DIM_PLANT   dp ON c.plant_code          = dp.plant_code
    LEFT JOIN GOLD.DIM_DEFECT  dd ON c.primary_defect_code = dd.defect_code
    WHERE c.batch_id = 'DAY3'
) s
ON t.production_order_id = s.production_order_id
AND t.vin = s.vin
WHEN MATCHED AND s.operation = 'DELETE'
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN DELETE
WHEN MATCHED AND s.operation IN ('INSERT', 'UPDATE')
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN UPDATE SET
        t.date_key        = s.date_key,
        t.vehicle_key     = s.vehicle_key,
        t.plant_key       = s.plant_key,
        t.defect_key      = s.defect_key,
        t.units_produced  = s.units_produced,
        t.actual_hours    = s.actual_hours,
        t.rework_hours    = s.rework_hours,
        t.defect_count    = s.defect_count,
        t.first_pass_flag = s.first_pass_flag,
        t.load_batch_id   = s.batch_id,
        t.last_change_ts  = s.change_timestamp,
        t._loaded_at      = CURRENT_TIMESTAMP()
WHEN NOT MATCHED AND s.operation IN ('INSERT', 'UPDATE')
    THEN INSERT (
        production_order_id, vin, date_key, vehicle_key, plant_key, defect_key,
        units_produced, actual_hours, rework_hours, defect_count, first_pass_flag,
        load_batch_id, last_change_ts
    )
    VALUES (
        s.production_order_id, s.vin, s.date_key, s.vehicle_key, s.plant_key, s.defect_key,
        s.units_produced, s.actual_hours, s.rework_hours, s.defect_count, s.first_pass_flag,
        s.batch_id, s.change_timestamp
    );

MERGE INTO GOLD.FACT_SALES t
USING (
    SELECT
        c.invoice_id,
        c.invoice_line_no,
        c.vin,
        COALESCE(dt.date_key, -1)    AS date_key,
        COALESCE(dv.vehicle_key, -1) AS vehicle_key,
        COALESCE(dl.dealer_key, -1)  AS dealer_key,
        c.units_sold,
        c.gross_amount,
        c.discount_amount,
        c.net_sales_amount,
        c.currency,
        c.operation,
        c.batch_id,
        c.change_timestamp
    FROM SILVER.FACT_SALES_CDC c
    LEFT JOIN GOLD.DIM_DATE    dt ON c.invoice_date = dt.full_date
    LEFT JOIN GOLD.DIM_VEHICLE dv ON c.vin          = dv.vin
    LEFT JOIN GOLD.DIM_DEALER  dl ON c.dealer_code  = dl.dealer_code
    WHERE c.batch_id = 'DAY3'
) s
ON t.invoice_id = s.invoice_id
AND t.invoice_line_no = s.invoice_line_no
WHEN MATCHED AND s.operation = 'DELETE'
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN DELETE
WHEN MATCHED AND s.operation IN ('INSERT', 'UPDATE')
             AND (t.last_change_ts IS NULL OR s.change_timestamp >= t.last_change_ts)
    THEN UPDATE SET
        t.vin              = s.vin,
        t.date_key         = s.date_key,
        t.vehicle_key      = s.vehicle_key,
        t.dealer_key       = s.dealer_key,
        t.units_sold       = s.units_sold,
        t.gross_amount     = s.gross_amount,
        t.discount_amount  = s.discount_amount,
        t.net_sales_amount = s.net_sales_amount,
        t.currency         = s.currency,
        t.load_batch_id    = s.batch_id,
        t.last_change_ts   = s.change_timestamp,
        t._loaded_at       = CURRENT_TIMESTAMP()
WHEN NOT MATCHED AND s.operation IN ('INSERT', 'UPDATE')
    THEN INSERT (
        invoice_id, invoice_line_no, vin, date_key, vehicle_key, dealer_key,
        units_sold, gross_amount, discount_amount, net_sales_amount, currency,
        load_batch_id, last_change_ts
    )
    VALUES (
        s.invoice_id, s.invoice_line_no, s.vin, s.date_key, s.vehicle_key, s.dealer_key,
        s.units_sold, s.gross_amount, s.discount_amount, s.net_sales_amount, s.currency,
        s.batch_id, s.change_timestamp
    );

-- ============================================================
-- PART E: Late-Arriving Dimension Backfill (resolves any -1 FKs)
-- ============================================================
UPDATE GOLD.FACT_PRODUCTION f
SET f.vehicle_key = dv.vehicle_key,
    f._loaded_at  = CURRENT_TIMESTAMP()
FROM GOLD.DIM_VEHICLE dv
WHERE f.vehicle_key = -1
  AND f.vin = dv.vin
  AND dv.vehicle_key <> -1;

UPDATE GOLD.FACT_SALES f
SET f.vehicle_key = dv.vehicle_key,
    f._loaded_at  = CURRENT_TIMESTAMP()
FROM GOLD.DIM_VEHICLE dv
WHERE f.vehicle_key = -1
  AND f.vin = dv.vin
  AND dv.vehicle_key <> -1;

-- Quick post-load verification (Expect: FACT_PRODUCTION = 19, FACT_SALES = 15)
SELECT 'GOLD.FACT_PRODUCTION' AS table_name, COUNT(*) AS row_count FROM GOLD.FACT_PRODUCTION
UNION ALL
SELECT 'GOLD.FACT_SALES', COUNT(*) FROM GOLD.FACT_SALES;
