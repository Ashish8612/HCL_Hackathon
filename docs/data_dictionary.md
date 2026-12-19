# Data Dictionary — ABC Motors

## 1. Source Datasets

| Source | Format | Key Fields |
| :--- | :--- | :--- |
| Vehicle Master | CSV | `VIN`, model code, variant, engine type, fuel type, model year |
| Plant & Production Orders | CSV / CDC | `production_order_id`, `VIN`, `plant_code`, planned/actual start & completion, status, units produced, standard/actual hours |
| Quality Inspection | JSON | `inspection_id`, `VIN`, `production_order_id`, defect count, defect details, inspection outcome, rework hours |
| Dealer & Sales | CSV / DB | `invoice_id`, `line_no`, `VIN`, `dealer_code`, `invoice_date`, quantity, gross sales, discount, net sales |
| Reference Data | CSV | model catalog, plant master, dealer master, calendar |

## 2. Gold Layer — Conformed Dimensions (5)

| Table | Primary Key | Representative Attributes |
| :--- | :--- | :--- |
| `Dim_Date` | `Date_Key` | `Full_Date`, `Day`, `Month`, `Quarter`, `Year`, `Week` |
| `Dim_Vehicle` | `Vehicle_Key` | `VIN` (business key), `Model_Code`, `Model_Name`, `Variant`, `Fuel_Type`, `Model_Year` |
| `Dim_Plant` | `Plant_Key` | `Plant_Code`, `Plant_Name`, `City`, `State`, `Country`, `Capacity` |
| `Dim_Dealer` | `Dealer_Key` | `Dealer_Code`, `Dealer_Name`, `Region`, `City`, `State` |
| `Dim_Defect` | `Defect_Key` | `Defect_Code`, `Defect_Category`, `Severity`, `Defect_Description` *(include `"No Defect"` member)* |

## 3. Gold Layer — Fact Tables (2)

| Table | Grain | Foreign Keys & Measures |
| :--- | :--- | :--- |
| `Fact_Production` | One row per production order per VIN | `Date_Key` (completion), `Vehicle_Key`, `Plant_Key`, `Defect_Key` (primary / "No Defect"), `Production_Order_ID` (degenerate), `Units_Produced`, `Actual_Hours`, `Rework_Hours`, `Defect_Count`, `First_Pass_Flag` |
| `Fact_Sales` | One row per invoice line per VIN | `Date_Key` (invoice), `Vehicle_Key`, `Dealer_Key`, `Invoice_ID` / `Line_No` (degenerate), `Units_Sold`, `Gross_Amount`, `Discount_Amount`, `Net_Sales_Amount` |

## 4. Core Business Rules

- **VIN:** Unique 17-character identifier; uppercase/trim; reject invalid or missing VINs to quarantine.
- **First_Pass_Flag:** `1` if vehicle passes initial inspection without rework, else `0`.
- **Net_Sales_Amount:** `Gross_Amount - Discount_Amount` (standardized currency).
- **Returns/Cancellations:** Negative `Units_Sold` for returns; distinguish cancellations from posted invoices.
- **No double counting:** Aggregate defect counts at production-order grain before loading `Fact_Production`.
- **Late-arriving dimensions:** Assign unknown surrogate key (e.g., `-1`) and backfill when the dimension arrives.
