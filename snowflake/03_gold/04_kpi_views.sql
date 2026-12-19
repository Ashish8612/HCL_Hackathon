-- ============================================================
-- Owner: Member 4 (Gold Layer & Data Warehouse)
-- Purpose: Business KPI Views for Power BI Dashboard (10 Core KPIs)
-- Currency: INR
-- ============================================================

USE WAREHOUSE ABC_MOTORS_WH;
USE DATABASE ABC_MOTORS_DW;

-- ============================================================
-- 1. Executive Manufacturing & Quality KPIs (Overall)
--    Covers KPIs 1-5: Production Volume, Avg Mfg Hours,
--    First-Pass Yield %, Defects per 100 Vehicles, Rework Hours/Vehicle
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_KPI_PRODUCTION_SUMMARY AS
SELECT
    SUM(fp.units_produced)                                                              AS production_volume,
    ROUND(
        SUM(CASE WHEN fp.units_produced > 0 THEN fp.actual_hours ELSE 0 END)
        / NULLIF(SUM(CASE WHEN fp.units_produced > 0 THEN fp.units_produced ELSE 0 END), 0),
        2
    )                                                                                   AS avg_manufacturing_hours,
    ROUND(
        100.0 * SUM(fp.first_pass_flag) / NULLIF(COUNT(*), 0),
        2
    )                                                                                   AS first_pass_yield_pct,
    ROUND(
        100.0 * SUM(fp.defect_count) / NULLIF(SUM(fp.units_produced), 0),
        2
    )                                                                                   AS defects_per_100_vehicles,
    ROUND(
        SUM(fp.rework_hours) / NULLIF(SUM(fp.units_produced), 0),
        2
    )                                                                                   AS rework_hours_per_vehicle,
    SUM(fp.defect_count)                                                                AS total_defects,
    SUM(fp.rework_hours)                                                                AS total_rework_hours
FROM GOLD.FACT_PRODUCTION fp;

-- ============================================================
-- 2. Manufacturing & Quality KPIs by Date, Plant, Model & Defect
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_KPI_PRODUCTION_DETAIL AS
SELECT
    dd.full_date                                                                        AS completion_date,
    dd.year,
    dd.quarter,
    dd.month,
    dp.plant_code,
    dp.plant_name,
    dp.city                                                                             AS plant_city,
    dv.model_code,
    dv.model_name,
    dv.fuel_type,
    df.defect_code,
    df.defect_category,
    df.severity                                                                         AS defect_severity,
    SUM(fp.units_produced)                                                              AS production_volume,
    ROUND(
        SUM(CASE WHEN fp.units_produced > 0 THEN fp.actual_hours ELSE 0 END)
        / NULLIF(SUM(CASE WHEN fp.units_produced > 0 THEN fp.units_produced ELSE 0 END), 0),
        2
    )                                                                                   AS avg_manufacturing_hours,
    ROUND(
        100.0 * SUM(fp.first_pass_flag) / NULLIF(COUNT(*), 0),
        2
    )                                                                                   AS first_pass_yield_pct,
    ROUND(
        100.0 * SUM(fp.defect_count) / NULLIF(SUM(fp.units_produced), 0),
        2
    )                                                                                   AS defects_per_100_vehicles,
    ROUND(
        SUM(fp.rework_hours) / NULLIF(SUM(fp.units_produced), 0),
        2
    )                                                                                   AS rework_hours_per_vehicle
FROM GOLD.FACT_PRODUCTION fp
LEFT JOIN GOLD.DIM_DATE    dd ON fp.date_key    = dd.date_key
LEFT JOIN GOLD.DIM_PLANT   dp ON fp.plant_key   = dp.plant_key
LEFT JOIN GOLD.DIM_VEHICLE dv ON fp.vehicle_key = dv.vehicle_key
LEFT JOIN GOLD.DIM_DEFECT  df ON fp.defect_key  = df.defect_key
GROUP BY
    dd.full_date, dd.year, dd.quarter, dd.month,
    dp.plant_code, dp.plant_name, dp.city,
    dv.model_code, dv.model_name, dv.fuel_type,
    df.defect_code, df.defect_category, df.severity;

-- ============================================================
-- 3. Executive Sales & Distribution KPIs (Overall, INR)
--    Covers KPIs 6-9: Total Vehicles Sold, Net Revenue,
--    Avg Selling Price, Discount Rate %
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_KPI_SALES_SUMMARY AS
SELECT
    fs.currency,
    SUM(fs.units_sold)                                                                  AS total_vehicles_sold,
    ROUND(SUM(fs.gross_amount), 2)                                                      AS gross_revenue,
    ROUND(SUM(fs.discount_amount), 2)                                                   AS total_discount,
    ROUND(SUM(fs.net_sales_amount), 2)                                                  AS net_revenue,
    ROUND(
        SUM(CASE WHEN fs.units_sold > 0 THEN fs.net_sales_amount ELSE 0 END)
        / NULLIF(SUM(CASE WHEN fs.units_sold > 0 THEN fs.units_sold ELSE 0 END), 0),
        2
    )                                                                                   AS avg_selling_price,
    ROUND(
        100.0 * SUM(fs.discount_amount) / NULLIF(SUM(fs.gross_amount), 0),
        2
    )                                                                                   AS discount_rate_pct
FROM GOLD.FACT_SALES fs
GROUP BY fs.currency;

-- ============================================================
-- 4. Sales & Distribution KPIs by Month, Region, Dealer & Model
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_KPI_SALES_DETAIL AS
SELECT
    dd.year,
    dd.quarter,
    dd.month,
    dl.region,
    dl.dealer_code,
    dl.dealer_name,
    dl.city                                                                             AS dealer_city,
    dv.model_code,
    dv.model_name,
    dv.fuel_type,
    fs.currency,
    SUM(fs.units_sold)                                                                  AS total_vehicles_sold,
    ROUND(SUM(fs.gross_amount), 2)                                                      AS gross_revenue,
    ROUND(SUM(fs.discount_amount), 2)                                                   AS total_discount,
    ROUND(SUM(fs.net_sales_amount), 2)                                                  AS net_revenue,
    ROUND(
        SUM(CASE WHEN fs.units_sold > 0 THEN fs.net_sales_amount ELSE 0 END)
        / NULLIF(SUM(CASE WHEN fs.units_sold > 0 THEN fs.units_sold ELSE 0 END), 0),
        2
    )                                                                                   AS avg_selling_price,
    ROUND(
        100.0 * SUM(fs.discount_amount) / NULLIF(SUM(fs.gross_amount), 0),
        2
    )                                                                                   AS discount_rate_pct
FROM GOLD.FACT_SALES fs
LEFT JOIN GOLD.DIM_DATE    dd ON fs.date_key    = dd.date_key
LEFT JOIN GOLD.DIM_DEALER  dl ON fs.dealer_key  = dl.dealer_key
LEFT JOIN GOLD.DIM_VEHICLE dv ON fs.vehicle_key = dv.vehicle_key
GROUP BY
    dd.year, dd.quarter, dd.month,
    dl.region, dl.dealer_code, dl.dealer_name, dl.city,
    dv.model_code, dv.model_name, dv.fuel_type,
    fs.currency;

-- ============================================================
-- 5. KPI 10: Production-to-Sale Lead Time (VIN grain)
--    Deduplicates to 1st positive sale & latest completion per VIN
--    to avoid double-counting returned or resold vehicles.
-- ============================================================
CREATE OR REPLACE VIEW GOLD.VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME AS
WITH prod_per_vin AS (
    SELECT
        fp.vin,
        MAX(fp.vehicle_key) AS vehicle_key,
        MAX(fp.plant_key)   AS plant_key,
        MAX(dd.full_date)   AS production_completion_date
    FROM GOLD.FACT_PRODUCTION fp
    INNER JOIN GOLD.DIM_DATE dd
        ON fp.date_key = dd.date_key
    WHERE fp.units_produced > 0
      AND dd.full_date IS NOT NULL
    GROUP BY fp.vin
),
first_sale_per_vin AS (
    SELECT
        fs.vin,
        MIN(dd.full_date)   AS first_invoice_date
    FROM GOLD.FACT_SALES fs
    INNER JOIN GOLD.DIM_DATE dd
        ON fs.date_key = dd.date_key
    WHERE fs.units_sold > 0
      AND dd.full_date IS NOT NULL
    GROUP BY fs.vin
)
SELECT
    p.vin,
    dv.model_code,
    dv.model_name,
    dp.plant_code,
    dp.plant_name,
    p.production_completion_date,
    s.first_invoice_date,
    DATEDIFF('day', p.production_completion_date, s.first_invoice_date)                 AS lead_time_days
FROM prod_per_vin p
INNER JOIN first_sale_per_vin s ON p.vin = s.vin
LEFT JOIN GOLD.DIM_VEHICLE dv   ON p.vehicle_key = dv.vehicle_key
LEFT JOIN GOLD.DIM_PLANT   dp   ON p.plant_key   = dp.plant_key;

CREATE OR REPLACE VIEW GOLD.VW_KPI_LEAD_TIME_SUMMARY AS
SELECT
    COUNT(*)                                                                            AS matched_sold_vins,
    ROUND(AVG(lead_time_days), 2)                                                       AS avg_lead_time_days,
    MIN(lead_time_days)                                                                 AS min_lead_time_days,
    MAX(lead_time_days)                                                                 AS max_lead_time_days
FROM GOLD.VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME;
