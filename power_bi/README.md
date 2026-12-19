# Power BI Dashboard Guide — ABC Motors

Connect Power BI Desktop to Snowflake:
- **Connector:** Snowflake (`<orgname-accountname>.snowflakecomputing.com`)
- **Warehouse:** `ABC_MOTORS_WH`
- **Database / Schema:** `ABC_MOTORS_DW` → `GOLD`
- **Import these tables/views:**
  - Dimensions: `DIM_DATE`, `DIM_VEHICLE`, `DIM_PLANT`, `DIM_DEALER`, `DIM_DEFECT`
  - Facts: `FACT_PRODUCTION`, `FACT_SALES`
  - Pre-aggregated views (optional / verification): `VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME`, `VW_RECON_LAYER_COUNTS`, `VW_RECON_CDC_DAILY`, `VW_RECON_FACT_COUNTS`, `VW_RECON_SALES_MONETARY`, `VW_RECON_QUARANTINE_SUMMARY`

---

## 1. Star Schema Relationships (Model View)

Create **Single-direction (1 → \*)** relationships:

| From (1 - Dimension) | To (\* - Fact) | Column |
| :--- | :--- | :--- |
| `DIM_DATE[date_key]` | `FACT_PRODUCTION[date_key]` | Completion Date |
| `DIM_VEHICLE[vehicle_key]` | `FACT_PRODUCTION[vehicle_key]` | Vehicle |
| `DIM_PLANT[plant_key]` | `FACT_PRODUCTION[plant_key]` | Plant |
| `DIM_DEFECT[defect_key]` | `FACT_PRODUCTION[defect_key]` | Primary Defect (`NONE` / `PAINT`) |
| `DIM_DATE[date_key]` | `FACT_SALES[date_key]` | Invoice Date |
| `DIM_VEHICLE[vehicle_key]` | `FACT_SALES[vehicle_key]` | Vehicle |
| `DIM_DEALER[dealer_key]` | `FACT_SALES[dealer_key]` | Dealer |

> **Tip:** Mark `DIM_DATE` as a Date Table using `full_date` (filter out `date_key = -1` from slicers).

---

## 2. Copy-Paste DAX Measures (Create a `_Measures` Table)

```dax
// --- Manufacturing & Quality KPIs (1–5) ---

Production Volume =
SUM ( FACT_PRODUCTION[units_produced] )

Avg Mfg Hours =
DIVIDE (
    CALCULATE ( SUM ( FACT_PRODUCTION[actual_hours] ), FACT_PRODUCTION[units_produced] > 0 ),
    CALCULATE ( SUM ( FACT_PRODUCTION[units_produced] ), FACT_PRODUCTION[units_produced] > 0 ),
    0
)

First-Pass Yield % =
DIVIDE (
    SUM ( FACT_PRODUCTION[first_pass_flag] ),
    COUNTROWS ( FACT_PRODUCTION ),
    0
)

Defects per 100 Vehicles =
100 * DIVIDE (
    SUM ( FACT_PRODUCTION[defect_count] ),
    SUM ( FACT_PRODUCTION[units_produced] ),
    0
)

Rework Hours per Vehicle =
DIVIDE (
    SUM ( FACT_PRODUCTION[rework_hours] ),
    SUM ( FACT_PRODUCTION[units_produced] ),
    0
)

// --- Sales & Distribution KPIs (6–9, format currency as ₹ INR) ---

Total Vehicles Sold =
SUM ( FACT_SALES[units_sold] )

Net Revenue (INR) =
SUM ( FACT_SALES[net_sales_amount] )

Gross Revenue (INR) =
SUM ( FACT_SALES[gross_amount] )

Total Discount (INR) =
SUM ( FACT_SALES[discount_amount] )

Avg Selling Price (INR) =
DIVIDE (
    CALCULATE ( SUM ( FACT_SALES[net_sales_amount] ), FACT_SALES[units_sold] > 0 ),
    CALCULATE ( SUM ( FACT_SALES[units_sold] ), FACT_SALES[units_sold] > 0 ),
    0
)

Discount Rate % =
DIVIDE (
    SUM ( FACT_SALES[discount_amount] ),
    SUM ( FACT_SALES[gross_amount] ),
    0
)

// --- Supply Chain KPI (10) ---

Avg Lead Time (Days) =
AVERAGE ( VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME[lead_time_days] )
```

*(Format `First-Pass Yield %` and `Discount Rate %` as **Percentage** (`0.0%`), monetary measures as **₹ Indian Rupee**, and `Avg Mfg Hours` / `Defects per 100 Vehicles` / `Rework Hours per Vehicle` / `Avg Lead Time (Days)` as **Decimal (`0.00`)**.)*

---

## 3. Recommended 4-Page Dashboard Layout

### Page 1: Executive Overview
- **Top KPI Cards:** `Production Volume` (`19`), `Total Vehicles Sold` (`14`), `Net Revenue (INR)`, `First-Pass Yield %`, `Avg Lead Time (Days)`
- **Visuals:** Clustered bar of Production vs. Sales by `DIM_VEHICLE[model_name]`, Line chart of Net Revenue by `DIM_DATE[month]`, Slicers (`year`, `model_name`, `region`)

### Page 2: Manufacturing & Quality
- **Top KPI Cards:** `Avg Mfg Hours`, `First-Pass Yield %`, `Defects per 100 Vehicles`, `Rework Hours per Vehicle`
- **Visuals:** Bar chart by `DIM_PLANT[plant_name]` (Chennai vs. Pune), Donut chart of `FACT_PRODUCTION[defect_count]` by `DIM_DEFECT[defect_code]` (`NONE` vs. `PAINT`), Table of orders (`production_order_id`, `vin`, `actual_hours`, `rework_hours`, `defect_count`)

### Page 3: Sales & Distribution
- **Top KPI Cards:** `Total Vehicles Sold`, `Net Revenue (INR)`, `Avg Selling Price (INR)`, `Discount Rate %`
- **Visuals:** Map/Bar by `DIM_DEALER[region]` & `dealer_name`, Stacked column of `Net Revenue` by `DIM_VEHICLE[fuel_type]`, Histogram/Bar of `lead_time_days` from `VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME`

### Page 4: Data Quality & Reconciliation *(Judge Favorite!)*
- **Visuals:**
  - Table: `VW_RECON_LAYER_COUNTS` (`Bronze` vs `Quarantine` vs `Silver` vs `Gold`)
  - Table: `VW_RECON_CDC_DAILY` (`DAY2`/`DAY3` `INSERT`/`UPDATE`/`DELETE` + `PASS` badge)
  - Table: `VW_RECON_FACT_COUNTS` (`19` Production, `14` Sales + `PASS` badge)
  - Table: `VW_RECON_SALES_MONETARY` (`net_variance = 0.00` + `PASS` badge)
  - Table: `VW_RECON_QUARANTINE_SUMMARY`

Save your finished `.pbix` file inside `power_bi/dashboards/`.
