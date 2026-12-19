-- ============================================================
-- Owner: Member 3 (Silver Layer & Data Quality)
-- Purpose: Clean, standardize, validate, quarantine, and
--          deduplicate Bronze -> Silver (idempotent MERGE)
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- Clear quarantine table so re-runs do not duplicate DQ findings
TRUNCATE TABLE AUDIT.QUARANTINE_RECORDS;

-- 1. Reference Tables (Model, Plant, Dealer, Calendar)
MERGE INTO SILVER.REF_MODEL_CATALOG t
USING (
    SELECT
        UPPER(TRIM(model_code)) AS model_code,
        TRIM(model_name)        AS model_name,
        TRIM(body_type)         AS body_type,
        TRIM(engine_type)       AS engine_type,
        TRIM(fuel_type)         AS fuel_type,
        _source_file
    FROM BRONZE.RAW_REF_MODEL_CATALOG
    WHERE model_code IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(model_code)) ORDER BY _ingested_at DESC) = 1
) s
ON t.model_code = s.model_code
WHEN MATCHED THEN UPDATE SET
    t.model_name   = s.model_name,
    t.body_type    = s.body_type,
    t.engine_type  = s.engine_type,
    t.fuel_type    = s.fuel_type,
    t._source_file = s._source_file,
    t._loaded_at   = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (model_code, model_name, body_type, engine_type, fuel_type, _source_file)
VALUES (s.model_code, s.model_name, s.body_type, s.engine_type, s.fuel_type, s._source_file);

MERGE INTO SILVER.REF_PLANT_MASTER t
USING (
    SELECT
        UPPER(TRIM(plant_code))              AS plant_code,
        TRIM(plant_name)                     AS plant_name,
        TRIM(city)                           AS city,
        TRIM(state)                          AS state,
        TRIM(country)                        AS country,
        TRY_TO_NUMBER(daily_capacity_units)  AS daily_capacity_units,
        _source_file
    FROM BRONZE.RAW_REF_PLANT_MASTER
    WHERE plant_code IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(plant_code)) ORDER BY _ingested_at DESC) = 1
) s
ON t.plant_code = s.plant_code
WHEN MATCHED THEN UPDATE SET
    t.plant_name           = s.plant_name,
    t.city                 = s.city,
    t.state                = s.state,
    t.country              = s.country,
    t.daily_capacity_units = s.daily_capacity_units,
    t._source_file         = s._source_file,
    t._loaded_at           = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (plant_code, plant_name, city, state, country, daily_capacity_units, _source_file)
VALUES (s.plant_code, s.plant_name, s.city, s.state, s.country, s.daily_capacity_units, s._source_file);

MERGE INTO SILVER.REF_DEALER_MASTER t
USING (
    SELECT
        UPPER(TRIM(dealer_code)) AS dealer_code,
        TRIM(dealer_name)        AS dealer_name,
        TRIM(region)             AS region,
        TRIM(city)               AS city,
        TRIM(state)              AS state,
        _source_file
    FROM BRONZE.RAW_REF_DEALER_MASTER
    WHERE dealer_code IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(dealer_code)) ORDER BY _ingested_at DESC) = 1
) s
ON t.dealer_code = s.dealer_code
WHEN MATCHED THEN UPDATE SET
    t.dealer_name  = s.dealer_name,
    t.region       = s.region,
    t.city         = s.city,
    t.state        = s.state,
    t._source_file = s._source_file,
    t._loaded_at   = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (dealer_code, dealer_name, region, city, state, _source_file)
VALUES (s.dealer_code, s.dealer_name, s.region, s.city, s.state, s._source_file);

MERGE INTO SILVER.REF_CALENDAR t
USING (
    SELECT
        TRY_TO_NUMBER(date_key) AS date_key,
        TRY_TO_DATE(full_date)  AS full_date,
        TRY_TO_NUMBER(day)      AS day,
        TRY_TO_NUMBER(month)    AS month,
        TRY_TO_NUMBER(quarter)  AS quarter,
        TRY_TO_NUMBER(year)     AS year,
        TRY_TO_NUMBER(week)     AS week,
        TRIM(day_name)          AS day_name,
        _source_file
    FROM BRONZE.RAW_REF_CALENDAR
    WHERE TRY_TO_NUMBER(date_key) IS NOT NULL AND TRY_TO_DATE(full_date) IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY TRY_TO_NUMBER(date_key) ORDER BY _ingested_at DESC) = 1
) s
ON t.date_key = s.date_key
WHEN MATCHED THEN UPDATE SET
    t.full_date    = s.full_date,
    t.day          = s.day,
    t.month        = s.month,
    t.quarter      = s.quarter,
    t.year         = s.year,
    t.week         = s.week,
    t.day_name     = s.day_name,
    t._source_file = s._source_file,
    t._loaded_at   = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (date_key, full_date, day, month, quarter, year, week, day_name, _source_file)
VALUES (s.date_key, s.full_date, s.day, s.month, s.quarter, s.year, s.week, s.day_name, s._source_file);


-- 2. Vehicle Master (VIN must be 17 chars, valid model_year)
INSERT INTO AUDIT.QUARANTINE_RECORDS (source_table, business_key, error_reason, raw_payload, _source_file)
SELECT
    'BRONZE.RAW_VEHICLE_MASTER',
    vin,
    CASE
        WHEN vin IS NULL OR TRIM(vin) = '' THEN 'Missing VIN'
        WHEN LENGTH(UPPER(TRIM(vin))) <> 17 THEN 'Invalid VIN length (must be 17 chars)'
        WHEN TRY_TO_NUMBER(model_year) IS NULL THEN 'Invalid model_year'
    END,
    OBJECT_CONSTRUCT(*),
    _source_file
FROM BRONZE.RAW_VEHICLE_MASTER
WHERE vin IS NULL
   OR TRIM(vin) = ''
   OR LENGTH(UPPER(TRIM(vin))) <> 17
   OR TRY_TO_NUMBER(model_year) IS NULL;

MERGE INTO SILVER.VEHICLE_MASTER t
USING (
    SELECT
        UPPER(TRIM(vin))        AS vin,
        UPPER(TRIM(model_code)) AS model_code,
        TRIM(variant)           AS variant,
        TRIM(engine_type)       AS engine_type,
        TRIM(fuel_type)         AS fuel_type,
        TRY_TO_NUMBER(model_year) AS model_year,
        _source_file
    FROM BRONZE.RAW_VEHICLE_MASTER
    WHERE LENGTH(UPPER(TRIM(vin))) = 17
      AND TRY_TO_NUMBER(model_year) IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(vin)) ORDER BY _ingested_at DESC) = 1
) s
ON t.vin = s.vin
WHEN MATCHED THEN UPDATE SET
    t.model_code   = s.model_code,
    t.variant      = s.variant,
    t.engine_type  = s.engine_type,
    t.fuel_type    = s.fuel_type,
    t.model_year   = s.model_year,
    t._source_file = s._source_file,
    t._loaded_at   = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (vin, model_code, variant, engine_type, fuel_type, model_year, _source_file)
VALUES (s.vin, s.model_code, s.variant, s.engine_type, s.fuel_type, s.model_year, s._source_file);


-- 3. Production Orders (Day 1: keep Completed + In Progress; reject bad rows)
INSERT INTO AUDIT.QUARANTINE_RECORDS (source_table, business_key, error_reason, raw_payload, _source_file)
SELECT
    'BRONZE.RAW_PRODUCTION_ORDERS',
    COALESCE(production_order_id, 'NULL') || '|' || COALESCE(vin, 'NULL'),
    CASE
        WHEN production_order_id IS NULL OR TRIM(production_order_id) = '' THEN 'Missing production_order_id'
        WHEN LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17 THEN 'Invalid or missing VIN'
        WHEN UPPER(TRIM(status)) = 'COMPLETED' AND TRY_TO_TIMESTAMP_NTZ(actual_completion) IS NULL THEN 'Completed order missing actual_completion'
        WHEN UPPER(TRIM(status)) = 'COMPLETED' AND TRY_TO_NUMBER(actual_hours, 10, 2) < 0 THEN 'Negative actual_hours'
    END,
    OBJECT_CONSTRUCT(*),
    _source_file
FROM BRONZE.RAW_PRODUCTION_ORDERS
WHERE production_order_id IS NULL
   OR TRIM(production_order_id) = ''
   OR LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17
   OR (UPPER(TRIM(status)) = 'COMPLETED' AND TRY_TO_TIMESTAMP_NTZ(actual_completion) IS NULL)
   OR (UPPER(TRIM(status)) = 'COMPLETED' AND TRY_TO_NUMBER(actual_hours, 10, 2) < 0);

MERGE INTO SILVER.PRODUCTION_ORDERS t
USING (
    SELECT
        UPPER(TRIM(production_order_id))          AS production_order_id,
        UPPER(TRIM(vin))                          AS vin,
        UPPER(TRIM(plant_code))                   AS plant_code,
        TRY_TO_TIMESTAMP_NTZ(planned_start)       AS planned_start,
        TRY_TO_TIMESTAMP_NTZ(planned_completion)  AS planned_completion,
        TRY_TO_TIMESTAMP_NTZ(actual_start)        AS actual_start,
        TRY_TO_TIMESTAMP_NTZ(actual_completion)   AS actual_completion,
        TO_DATE(TRY_TO_TIMESTAMP_NTZ(actual_completion)) AS completion_date,
        TRIM(status)                              AS status,
        COALESCE(TRY_TO_NUMBER(units_produced), 0) AS units_produced,
        TRY_TO_NUMBER(standard_hours, 10, 2)      AS standard_hours,
        TRY_TO_NUMBER(actual_hours, 10, 2)        AS actual_hours,
        _source_file
    FROM BRONZE.RAW_PRODUCTION_ORDERS
    WHERE production_order_id IS NOT NULL
      AND LENGTH(UPPER(TRIM(COALESCE(vin, '')))) = 17
      AND NOT (UPPER(TRIM(status)) = 'COMPLETED' AND TRY_TO_TIMESTAMP_NTZ(actual_completion) IS NULL)
      AND NOT (UPPER(TRIM(status)) = 'COMPLETED' AND COALESCE(TRY_TO_NUMBER(actual_hours, 10, 2), 0) < 0)
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY UPPER(TRIM(production_order_id)), UPPER(TRIM(vin))
        ORDER BY _ingested_at DESC
    ) = 1
) s
ON t.production_order_id = s.production_order_id AND t.vin = s.vin
WHEN MATCHED THEN UPDATE SET
    t.plant_code         = s.plant_code,
    t.planned_start      = s.planned_start,
    t.planned_completion = s.planned_completion,
    t.actual_start       = s.actual_start,
    t.actual_completion  = s.actual_completion,
    t.completion_date    = s.completion_date,
    t.status             = s.status,
    t.units_produced     = s.units_produced,
    t.standard_hours     = s.standard_hours,
    t.actual_hours       = s.actual_hours,
    t._source_file       = s._source_file,
    t._loaded_at         = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    production_order_id, vin, plant_code, planned_start, planned_completion,
    actual_start, actual_completion, completion_date, status, units_produced,
    standard_hours, actual_hours, _source_file
)
VALUES (
    s.production_order_id, s.vin, s.plant_code, s.planned_start, s.planned_completion,
    s.actual_start, s.actual_completion, s.completion_date, s.status, s.units_produced,
    s.standard_hours, s.actual_hours, s._source_file
);


-- 4. Dealer Sales (Day 1: standardize INR & check net = gross - discount)
INSERT INTO AUDIT.QUARANTINE_RECORDS (source_table, business_key, error_reason, raw_payload, _source_file)
SELECT
    'BRONZE.RAW_DEALER_SALES',
    COALESCE(invoice_id, 'NULL') || '|' || COALESCE(invoice_line_no, 'NULL'),
    CASE
        WHEN invoice_id IS NULL OR TRIM(invoice_id) = '' THEN 'Missing invoice_id'
        WHEN LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17 THEN 'Invalid or missing VIN'
        WHEN TRY_TO_DATE(invoice_date) IS NULL THEN 'Invalid invoice_date'
        WHEN TRY_TO_NUMBER(gross_sales_amount, 14, 2) IS NULL
          OR TRY_TO_NUMBER(discount_amount, 14, 2) IS NULL
          OR TRY_TO_NUMBER(net_sales_amount, 14, 2) IS NULL THEN 'Invalid numeric sales amount'
        WHEN ABS((TRY_TO_NUMBER(gross_sales_amount, 14, 2) - TRY_TO_NUMBER(discount_amount, 14, 2))
                 - TRY_TO_NUMBER(net_sales_amount, 14, 2)) > 0.01 THEN 'Net sales mismatch (gross - discount <> net)'
    END,
    OBJECT_CONSTRUCT(*),
    _source_file
FROM BRONZE.RAW_DEALER_SALES
WHERE invoice_id IS NULL
   OR TRIM(invoice_id) = ''
   OR LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17
   OR TRY_TO_DATE(invoice_date) IS NULL
   OR TRY_TO_NUMBER(gross_sales_amount, 14, 2) IS NULL
   OR TRY_TO_NUMBER(discount_amount, 14, 2) IS NULL
   OR TRY_TO_NUMBER(net_sales_amount, 14, 2) IS NULL
   OR ABS((TRY_TO_NUMBER(gross_sales_amount, 14, 2) - TRY_TO_NUMBER(discount_amount, 14, 2))
          - TRY_TO_NUMBER(net_sales_amount, 14, 2)) > 0.01;

MERGE INTO SILVER.DEALER_SALES t
USING (
    SELECT
        UPPER(TRIM(invoice_id))                        AS invoice_id,
        TRY_TO_NUMBER(invoice_line_no)                 AS invoice_line_no,
        UPPER(TRIM(vin))                               AS vin,
        UPPER(TRIM(dealer_code))                       AS dealer_code,
        TRY_TO_DATE(invoice_date)                      AS invoice_date,
        TRY_TO_NUMBER(quantity)                        AS units_sold,
        TRY_TO_NUMBER(gross_sales_amount, 14, 2)       AS gross_amount,
        TRY_TO_NUMBER(discount_amount, 14, 2)          AS discount_amount,
        TRY_TO_NUMBER(gross_sales_amount, 14, 2)
            - TRY_TO_NUMBER(discount_amount, 14, 2)    AS net_sales_amount,
        COALESCE(UPPER(TRIM(currency)), 'INR')         AS currency,
        _source_file
    FROM BRONZE.RAW_DEALER_SALES
    WHERE invoice_id IS NOT NULL
      AND LENGTH(UPPER(TRIM(COALESCE(vin, '')))) = 17
      AND TRY_TO_DATE(invoice_date) IS NOT NULL
      AND ABS((TRY_TO_NUMBER(gross_sales_amount, 14, 2) - TRY_TO_NUMBER(discount_amount, 14, 2))
              - TRY_TO_NUMBER(net_sales_amount, 14, 2)) <= 0.01
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY UPPER(TRIM(invoice_id)), TRY_TO_NUMBER(invoice_line_no)
        ORDER BY _ingested_at DESC
    ) = 1
) s
ON t.invoice_id = s.invoice_id AND t.invoice_line_no = s.invoice_line_no
WHEN MATCHED THEN UPDATE SET
    t.vin              = s.vin,
    t.dealer_code      = s.dealer_code,
    t.invoice_date     = s.invoice_date,
    t.units_sold       = s.units_sold,
    t.gross_amount     = s.gross_amount,
    t.discount_amount  = s.discount_amount,
    t.net_sales_amount = s.net_sales_amount,
    t.currency         = s.currency,
    t._source_file     = s._source_file,
    t._loaded_at       = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    invoice_id, invoice_line_no, vin, dealer_code, invoice_date,
    units_sold, gross_amount, discount_amount, net_sales_amount, currency, _source_file
)
VALUES (
    s.invoice_id, s.invoice_line_no, s.vin, s.dealer_code, s.invoice_date,
    s.units_sold, s.gross_amount, s.discount_amount, s.net_sales_amount, s.currency, s._source_file
);




-- 5. Day 2 & Day 3 Incremental CDC (dedup by latest change_timestamp)
INSERT INTO AUDIT.QUARANTINE_RECORDS (source_table, business_key, error_reason, raw_payload, _source_file)
SELECT
    'BRONZE.RAW_FACT_PRODUCTION_CDC',
    COALESCE(batch_id, 'NULL') || '|' || COALESCE(production_order_id, 'NULL'),
    CASE
        WHEN LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17 THEN 'Invalid or missing VIN'
        WHEN UPPER(TRIM(operation)) NOT IN ('INSERT', 'UPDATE', 'DELETE') THEN 'Invalid CDC operation'
        WHEN TRY_TO_TIMESTAMP_NTZ(change_timestamp) IS NULL THEN 'Invalid change_timestamp'
    END,
    OBJECT_CONSTRUCT(*),
    _source_file
FROM BRONZE.RAW_FACT_PRODUCTION_CDC
WHERE LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17
   OR UPPER(TRIM(operation)) NOT IN ('INSERT', 'UPDATE', 'DELETE')
   OR TRY_TO_TIMESTAMP_NTZ(change_timestamp) IS NULL;

MERGE INTO SILVER.FACT_PRODUCTION_CDC t
USING (
    SELECT
        UPPER(TRIM(batch_id))                                    AS batch_id,
        TRY_TO_TIMESTAMP_NTZ(change_timestamp)                   AS change_timestamp,
        UPPER(TRIM(operation))                                   AS operation,
        UPPER(TRIM(production_order_id))                         AS production_order_id,
        UPPER(TRIM(vin))                                         AS vin,
        UPPER(TRIM(plant_code))                                  AS plant_code,
        TRY_TO_DATE(completion_date)                             AS completion_date,
        TRY_TO_NUMBER(units_produced)                            AS units_produced,
        TRY_TO_NUMBER(actual_hours, 10, 2)                       AS actual_hours,
        COALESCE(TRY_TO_NUMBER(rework_hours, 10, 2), 0)          AS rework_hours,
        COALESCE(TRY_TO_NUMBER(defect_count), 0)                 AS defect_count,
        COALESCE(NULLIF(UPPER(TRIM(primary_defect_code)), ''), 'NONE') AS primary_defect_code,
        TRY_TO_NUMBER(first_pass_flag)                           AS first_pass_flag,
        _source_file
    FROM BRONZE.RAW_FACT_PRODUCTION_CDC
    WHERE LENGTH(UPPER(TRIM(COALESCE(vin, '')))) = 17
      AND UPPER(TRIM(operation)) IN ('INSERT', 'UPDATE', 'DELETE')
      AND TRY_TO_TIMESTAMP_NTZ(change_timestamp) IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY UPPER(TRIM(batch_id)), UPPER(TRIM(production_order_id)), UPPER(TRIM(vin))
        ORDER BY TRY_TO_TIMESTAMP_NTZ(change_timestamp) DESC, _ingested_at DESC
    ) = 1
) s
ON t.batch_id = s.batch_id
AND t.production_order_id = s.production_order_id
AND t.vin = s.vin
WHEN MATCHED THEN UPDATE SET
    t.change_timestamp    = s.change_timestamp,
    t.operation           = s.operation,
    t.plant_code          = s.plant_code,
    t.completion_date     = s.completion_date,
    t.units_produced      = s.units_produced,
    t.actual_hours        = s.actual_hours,
    t.rework_hours        = s.rework_hours,
    t.defect_count        = s.defect_count,
    t.primary_defect_code = s.primary_defect_code,
    t.first_pass_flag     = s.first_pass_flag,
    t._source_file        = s._source_file,
    t._loaded_at          = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    batch_id, change_timestamp, operation, production_order_id, vin, plant_code,
    completion_date, units_produced, actual_hours, rework_hours, defect_count,
    primary_defect_code, first_pass_flag, _source_file
)
VALUES (
    s.batch_id, s.change_timestamp, s.operation, s.production_order_id, s.vin, s.plant_code,
    s.completion_date, s.units_produced, s.actual_hours, s.rework_hours, s.defect_count,
    s.primary_defect_code, s.first_pass_flag, s._source_file
);

INSERT INTO AUDIT.QUARANTINE_RECORDS (source_table, business_key, error_reason, raw_payload, _source_file)
SELECT
    'BRONZE.RAW_FACT_SALES_CDC',
    COALESCE(batch_id, 'NULL') || '|' || COALESCE(invoice_id, 'NULL'),
    CASE
        WHEN LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17 THEN 'Invalid or missing VIN'
        WHEN UPPER(TRIM(operation)) NOT IN ('INSERT', 'UPDATE', 'DELETE') THEN 'Invalid CDC operation'
        WHEN TRY_TO_TIMESTAMP_NTZ(change_timestamp) IS NULL THEN 'Invalid change_timestamp'
        WHEN TRY_TO_NUMBER(gross_amount, 14, 2) IS NULL
          OR TRY_TO_NUMBER(discount_amount, 14, 2) IS NULL
          OR TRY_TO_NUMBER(net_sales_amount, 14, 2) IS NULL THEN 'Invalid numeric sales amount'
        WHEN ABS((TRY_TO_NUMBER(gross_amount, 14, 2) - TRY_TO_NUMBER(discount_amount, 14, 2))
                 - TRY_TO_NUMBER(net_sales_amount, 14, 2)) > 0.01 THEN 'Net sales mismatch (gross - discount <> net)'
    END,
    OBJECT_CONSTRUCT(*),
    _source_file
FROM BRONZE.RAW_FACT_SALES_CDC
WHERE LENGTH(UPPER(TRIM(COALESCE(vin, '')))) <> 17
   OR UPPER(TRIM(operation)) NOT IN ('INSERT', 'UPDATE', 'DELETE')
   OR TRY_TO_TIMESTAMP_NTZ(change_timestamp) IS NULL
   OR TRY_TO_NUMBER(gross_amount, 14, 2) IS NULL
   OR TRY_TO_NUMBER(discount_amount, 14, 2) IS NULL
   OR TRY_TO_NUMBER(net_sales_amount, 14, 2) IS NULL
   OR ABS((TRY_TO_NUMBER(gross_amount, 14, 2) - TRY_TO_NUMBER(discount_amount, 14, 2))
          - TRY_TO_NUMBER(net_sales_amount, 14, 2)) > 0.01;

MERGE INTO SILVER.FACT_SALES_CDC t
USING (
    SELECT
        UPPER(TRIM(batch_id))                     AS batch_id,
        TRY_TO_TIMESTAMP_NTZ(change_timestamp)    AS change_timestamp,
        UPPER(TRIM(operation))                    AS operation,
        UPPER(TRIM(invoice_id))                   AS invoice_id,
        TRY_TO_NUMBER(invoice_line_no)            AS invoice_line_no,
        UPPER(TRIM(vin))                          AS vin,
        UPPER(TRIM(dealer_code))                  AS dealer_code,
        TRY_TO_DATE(invoice_date)                 AS invoice_date,
        TRY_TO_NUMBER(units_sold)                 AS units_sold,
        TRY_TO_NUMBER(gross_amount, 14, 2)        AS gross_amount,
        TRY_TO_NUMBER(discount_amount, 14, 2)     AS discount_amount,
        TRY_TO_NUMBER(gross_amount, 14, 2)
            - TRY_TO_NUMBER(discount_amount, 14, 2) AS net_sales_amount,
        COALESCE(UPPER(TRIM(currency)), 'INR')    AS currency,
        _source_file
    FROM BRONZE.RAW_FACT_SALES_CDC
    WHERE LENGTH(UPPER(TRIM(COALESCE(vin, '')))) = 17
      AND UPPER(TRIM(operation)) IN ('INSERT', 'UPDATE', 'DELETE')
      AND TRY_TO_TIMESTAMP_NTZ(change_timestamp) IS NOT NULL
      AND ABS((TRY_TO_NUMBER(gross_amount, 14, 2) - TRY_TO_NUMBER(discount_amount, 14, 2))
              - TRY_TO_NUMBER(net_sales_amount, 14, 2)) <= 0.01
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY UPPER(TRIM(batch_id)), UPPER(TRIM(invoice_id)), TRY_TO_NUMBER(invoice_line_no)
        ORDER BY TRY_TO_TIMESTAMP_NTZ(change_timestamp) DESC, _ingested_at DESC
    ) = 1
) s
ON t.batch_id = s.batch_id
AND t.invoice_id = s.invoice_id
AND t.invoice_line_no = s.invoice_line_no
WHEN MATCHED THEN UPDATE SET
    t.change_timestamp = s.change_timestamp,
    t.operation        = s.operation,
    t.vin              = s.vin,
    t.dealer_code      = s.dealer_code,
    t.invoice_date     = s.invoice_date,
    t.units_sold       = s.units_sold,
    t.gross_amount     = s.gross_amount,
    t.discount_amount  = s.discount_amount,
    t.net_sales_amount = s.net_sales_amount,
    t.currency         = s.currency,
    t._source_file     = s._source_file,
    t._loaded_at       = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    batch_id, change_timestamp, operation, invoice_id, invoice_line_no, vin,
    dealer_code, invoice_date, units_sold, gross_amount, discount_amount,
    net_sales_amount, currency, _source_file
)
VALUES (
    s.batch_id, s.change_timestamp, s.operation, s.invoice_id, s.invoice_line_no, s.vin,
    s.dealer_code, s.invoice_date, s.units_sold, s.gross_amount, s.discount_amount,
    s.net_sales_amount, s.currency, s._source_file
);
