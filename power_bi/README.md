# Power BI Dashboard Guide — ABC Motors

> **Status Note:** Power BI Desktop is not installed in the development environment used to prepare this repository, so **no `.pbix` file has been auto-generated** (and no fake file was placed in `power_bi/dashboards/`). Follow the exact copy-paste guide below in **Power BI Desktop** (Windows) to build and save `power_bi/dashboards/ABC_Motors_Dashboard.pbix`.

---

## 1. Connect Power BI Desktop to Snowflake

1. Open **Power BI Desktop → Get Data → Database → Snowflake**.
2. **Server:** `<orgname-accountname>.snowflakecomputing.com`
3. **Warehouse:** `ABC_MOTORS_WH`
4. **Data Connectivity mode:** `Import` *(recommended for fast, reliable hackathon demos)*
5. Select Database **`ABC_MOTORS_DW`** → Schema **`GOLD`** and load:
   - **Dimensions (5):** `DIM_DATE`, `DIM_VEHICLE`, `DIM_PLANT`, `DIM_DEALER`, `DIM_DEFECT`
   - **Facts (2):** `FACT_PRODUCTION`, `FACT_SALES`
   - **Views (for Lead Time & optional Reconciliation page):**
     - `VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME`
     - `VW_RECON_LAYER_COUNTS`
     - `VW_RECON_CDC_DAILY`
     - `VW_RECON_FACT_COUNTS`
     - `VW_RECON_SALES_MONETARY`
     - `VW_RECON_QUARANTINE_SUMMARY`

---

## 2. Star Schema Relationships (Model View)

Create **Single-direction (`1 → *`)** relationships:

| From (1 — Dimension) | To (* — Fact) | Meaning |
| :--- | :--- | :--- |
| `DIM_DATE[date_key]` | `FACT_PRODUCTION[date_key]` | Production Completion Date |
| `DIM_VEHICLE[vehicle_key]` | `FACT_PRODUCTION[vehicle_key]` | Vehicle Produced |
| `DIM_PLANT[plant_key]` | `FACT_PRODUCTION[plant_key]` | Manufacturing Plant |
| `DIM_DEFECT[defect_key]` | `FACT_PRODUCTION[defect_key]` | Primary Defect (`NONE` / `PAINT`) |
| `DIM_DATE[date_key]` | `FACT_SALES[date_key]` | Sales Invoice Date |
| `DIM_VEHICLE[vehicle_key]` | `FACT_SALES[vehicle_key]` | Vehicle Sold |
| `DIM_DEALER[dealer_key]` | `FACT_SALES[dealer_key]` | Dealership |

> **Setup Tips:**
> - Select `DIM_DATE` → **Mark as date table** → pick `full_date`.
> - Add a report-level or slicer filter excluding `date_key = -1` and `model_code = "UNKNOWN"` so sentinel rows stay out of charts.

---

## 3. Copy-Paste DAX Measures (Create a `_Measures` Table)

Click **Home → Enter Data**, name the table `_Measures`, then create these measures using **only columns that exist in `ABC_MOTORS_DW.GOLD`**:

```dax
// --- Core Executive & Production Measures ---

Total Production =
SUM ( FACT_PRODUCTION[units_produced] )

Vehicle Models =
CALCULATE (
    DISTINCTCOUNT ( DIM_VEHICLE[model_code] ),
    DIM_VEHICLE[vehicle_key] <> -1
)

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

Total Defects =
SUM ( FACT_PRODUCTION[defect_count] )

Defects per 100 Vehicles =
100 * DIVIDE (
    SUM ( FACT_PRODUCTION[defect_count] ),
    SUM ( FACT_PRODUCTION[units_produced] ),
    0
)

Total Rework Hours =
SUM ( FACT_PRODUCTION[rework_hours] )

Rework Hours per Vehicle =
DIVIDE (
    SUM ( FACT_PRODUCTION[rework_hours] ),
    SUM ( FACT_PRODUCTION[units_produced] ),
    0
)

// --- Core Sales & Revenue Measures (Currency: INR) ---

Total Sales =
SUM ( FACT_SALES[units_sold] )

Total Revenue (INR) =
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

// --- Supply Chain & Inventory Proxy Measure ---

Avg Lead Time (Days) =
AVERAGE ( VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME[lead_time_days] )

Sell-Through % =
DIVIDE ( [Total Sales], [Total Production], 0 )
```

### Number Formatting
- **Currency (`₹ INR`):** `Total Revenue (INR)`, `Gross Revenue (INR)`, `Total Discount (INR)`, `Avg Selling Price (INR)`
- **Percentage (`0.0%`):** `First-Pass Yield %`, `Discount Rate %`, `Sell-Through %`
- **Decimal (`0.00`):** `Avg Mfg Hours`, `Defects per 100 Vehicles`, `Rework Hours per Vehicle`, `Avg Lead Time (Days)`
- **Whole Number:** `Total Production`, `Total Sales`, `Vehicle Models`, `Total Defects`

---

## 4. Exact 4-Page Dashboard Build Instructions

> **Expected Headline Values (after Day 3 CDC load):**
> `Total Production` = **19** · `Total Sales` = **15** · `Total Revenue (INR)` = **₹2,20,59,000** · `Vehicle Models` = **4** · `First-Pass Yield %` = **84.2%** · `Avg Lead Time (Days)` = **9.67**

### Page 1 — Executive Overview
- **Title:** *ABC Motors — Executive Manufacturing & Sales Overview*
- **KPI Cards (Top Row):**
  1. `Total Production` (`19`)
  2. `Total Sales` (`15`)
  3. `Total Revenue (INR)` (`₹2.21 Cr` / `₹22,059,000`)
  4. `Vehicle Models` (`4`)
  5. `Sell-Through %` (`78.9%`)
- **Charts:**
  - **Clustered Column Chart:** `Total Production` vs. `Total Sales` by `DIM_VEHICLE[model_name]`
  - **Line Chart:** `Total Revenue (INR)` over `DIM_DATE[full_date]` (or `month`)
  - **Clustered Bar Chart:** `Total Revenue (INR)` by `DIM_DEALER[region]`
- **Slicers:** `DIM_DATE[year]`, `DIM_VEHICLE[model_name]`, `DIM_DEALER[region]`

### Page 2 — Production Analysis
- **Title:** *Manufacturing Performance & Quality Analysis*
- **KPI Cards (Top Row):** `Total Production`, `Avg Mfg Hours` (`17.13`), `First-Pass Yield %` (`84.2%`), `Defects per 100 Vehicles` (`26.32`), `Rework Hours per Vehicle` (`0.39`)
- **Charts:**
  - **Bar Chart:** `Total Production` by `DIM_VEHICLE[model_name]`
  - **Line / Area Chart:** `Total Production` by `DIM_DATE[full_date]` (trend over completion dates)
  - **Stacked Column Chart:** `Total Production` by `DIM_VEHICLE[variant]` (Base / Plus / Premium)
  - **Clustered Bar Chart:** `Total Production` & `Avg Mfg Hours` by `DIM_PLANT[plant_name]` (Chennai vs. Pune)
  - **Donut Chart:** `Total Defects` by `DIM_DEFECT[defect_code]` (`NONE` vs. `PAINT`)
  - *(Note: `planned_hours` and `planned_completion` exist in `SILVER.PRODUCTION_ORDERS` only — not in `GOLD.FACT_PRODUCTION`. Keep Gold visuals strictly on actual production metrics to preserve the clean Star Schema!)*
- **Slicers:** `DIM_PLANT[plant_name]`, `DIM_VEHICLE[model_name]`, `DIM_DEFECT[defect_code]`

### Page 3 — Sales Analysis
- **Title:** *Dealer Sales & Revenue Analysis (INR)*
- **KPI Cards (Top Row):** `Total Sales` (`15`), `Total Revenue (INR)`, `Avg Selling Price (INR)` (`₹14,70,600`), `Discount Rate %` (`3.04%`)
- **Charts:**
  - **Bar Chart:** `Total Sales` by `DIM_VEHICLE[model_name]`
  - **Column Chart:** `Total Revenue (INR)` by `DIM_VEHICLE[model_name]`
  - **Line Chart:** Monthly `Total Sales` & `Total Revenue (INR)` by `DIM_DATE[month]`
  - **Clustered Bar Chart:** `Total Revenue (INR)` & `Discount Rate %` by `DIM_DEALER[dealer_name]` (Chennai, Pune, Delhi)
- **Slicers:** `DIM_DEALER[region]`, `DIM_DEALER[dealer_name]`, `DIM_DATE[month]`

### Page 4 — Vehicle and Business Insights
- **Title:** *Vehicle Portfolio & Operational Insights*
- **KPI Cards (Top Row):** `Vehicle Models` (`4`), `Avg Lead Time (Days)` (`9.67`), `Total Rework Hours` (`7.50`), `Total Defects` (`5`)
- **Charts:**
  - **Clustered Bar Chart:** `Total Production` & `Total Sales` by `DIM_VEHICLE[model_name]` + `DIM_VEHICLE[variant]`
  - **Donut Chart:** Vehicle count (`COUNTROWS(DIM_VEHICLE)` excluding `-1`) by `DIM_VEHICLE[fuel_type]` (Petrol / Diesel / Electric / Hybrid — 5 each)
  - **Bar Chart:** Vehicle count by `DIM_VEHICLE[engine_type]` (`1.5L I4`, `2.0L I4`, `Electric Motor`, `1.5L Hybrid` — 5 each)
  - **Bar Chart:** `lead_time_days` by `VW_KPI_PRODUCTION_TO_SALE_LEAD_TIME[model_name]` (days from factory completion to first dealer sale)
  - **Small Summary Table (Bonus Reconciliation Proof):** Put `VW_RECON_FACT_COUNTS` or `VW_RECON_SALES_MONETARY` at the bottom — or create an optional **Page 5: Reconciliation & Audit** showing all 5 `VW_RECON_*` views (`PASS` badges!).

---

## 5. Save & Verify
1. Use consistent clean colors (e.g., Navy `#1B365D`, Teal `#008080`, Amber `#E69F00` for defects/warnings, Green `#2E7D32` for `PASS`).
2. Save the file as: `power_bi/dashboards/ABC_Motors_Dashboard.pbix`.
3. Click **Refresh** right before your demo to confirm live Snowflake connectivity.
