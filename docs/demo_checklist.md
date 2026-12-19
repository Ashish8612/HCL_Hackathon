# Live Demo Checklist & Presentation Scripts — ABC Motors

Use this guide to run and present the **Car Manufacturing Data Engineering Pipeline** (`AWS S3 → Snowflake → Power BI`) cleanly during the hackathon.

---

## 1. Pre-Demo Checklist (5 Minutes Before Presenting)

- [ ] **AWS S3 (`ap-south-1`):** Confirm all 11 CSV files from `data/raw/` are uploaded under `s3://car-manufacturing-pipeline-webcoders/raw/` (see [`aws_s3/README.md`](../aws_s3/README.md)).
- [ ] **IAM Role & Trust Policy:** Confirm `iam_policy_template.json` is attached and the Trust Policy uses the real `STORAGE_AWS_IAM_USER_ARN` and `STORAGE_AWS_EXTERNAL_ID` from `DESC INTEGRATION S3_ABC_MOTORS_INT;`.
- [ ] **Snowflake Placeholders:** Confirm `<ACCOUNT_ID>` and `<SNOWFLAKE_S3_ROLE>` are replaced in `snowflake/00_setup/02_create_storage_integration.sql`.
- [ ] **Snowflake Scripts Executed:** Run all scripts in the exact sequential order below.
- [ ] **Power BI Desktop:** Open `power_bi/dashboards/ABC_Motors_Dashboard.pbix` and click **Refresh** against `ABC_MOTORS_DW.GOLD`.

---

## 2. Exact Snowflake Execution Order (Manual Sequential Run)

1. `snowflake/00_setup/01_create_database_and_schemas.sql`
2. `snowflake/00_setup/02_create_storage_integration.sql` *(run `DESC INTEGRATION` & update IAM Trust Policy before Step 3)*
3. `snowflake/00_setup/03_create_file_formats_and_stage.sql` *(verify `LIST @BRONZE.S3_RAW_STAGE;` shows all 11 CSVs)*
4. `snowflake/01_bronze/01_create_bronze_tables.sql`
5. `snowflake/01_bronze/02_copy_into_bronze.sql`
6. `snowflake/02_silver/01_create_silver_and_quarantine_tables.sql`
7. `snowflake/02_silver/02_load_silver_tables.sql`
8. `snowflake/02_silver/03_data_quality_checks.sql`
9. `snowflake/03_gold/01_create_dimensions.sql`
10. `snowflake/03_gold/02_create_facts.sql`
11. `snowflake/03_gold/03_load_gold_merge.sql`
12. `snowflake/03_gold/04_kpi_views.sql`
13. `snowflake/03_gold/05_reconciliation_views.sql`
14. *(Optional)* `snowflake/04_orchestration/pipeline_run_log_and_tasks.sql`

---

## 3. Expected Verification Numbers (Computed from Actual CSVs)

### Bronze Layer Raw Row Counts
| Table | Expected Rows |
| :--- | ---: |
| `BRONZE.RAW_VEHICLE_MASTER` | **20** |
| `BRONZE.RAW_PRODUCTION_ORDERS` | **20** *(18 `Completed`, 2 `In Progress`)* |
| `BRONZE.RAW_DEALER_SALES` | **13** (`INV00001`–`INV00013`, `INR`) |
| `BRONZE.RAW_REF_MODEL_CATALOG` | **4** |
| `BRONZE.RAW_REF_PLANT_MASTER` | **2** |
| `BRONZE.RAW_REF_DEALER_MASTER` | **3** |
| `BRONZE.RAW_REF_CALENDAR` | **75** |
| `BRONZE.RAW_FACT_PRODUCTION_CDC` | **6** *(3 Day 2 + 3 Day 3)* |
| `BRONZE.RAW_FACT_SALES_CDC` | **8** *(4 Day 2 + 4 Day 3)* |

### Day 1 → Day 2 → Day 3 Progression
| Batch | Production CDC | `FACT_PRODUCTION` | Sales CDC | `FACT_SALES` |
| :--- | :--- | :---: | :--- | :---: |
| **Day 1** | Initial completed orders (`PO00019`, `PO00020` in progress) | **18** | Initial posted invoices | **13** |
| **Day 2** | `2 INS`, `1 UPD` (`PO00006` → `PAINT`), `0 DEL` | **20** | `2 INS`, `1 UPD` (`INV00005`), `1 DEL` (`INV00008`) | **14** |
| **Day 3** | `0 INS`, `2 UPD` (`PO00020`, `PO00012`), `1 DEL` (`PO00018`) | **19** | `2 INS`, `1 UPD` (`INV00014`), `1 DEL` (`INV00010`) | **15** |

> **Arithmetic Note to Mention to Judges:** `README_Day3.txt` has a typo stating "14 sales" after Day 3. Checking the actual invoice keys proves `13 + 2 (INV00014, INV00015) − 1 (INV00008) + 2 (INV00016, INV00017) − 1 (INV00010) = 15`. Our dynamic reconciliation view catches this automatically!

### Gold Reconciliation Queries (All Should Return `PASS`)
```sql
SELECT * FROM GOLD.VW_RECON_CDC_DAILY;        -- All 4 rows = PASS
SELECT * FROM GOLD.VW_RECON_FACT_COUNTS;      -- FACT_PRODUCTION=19, FACT_SALES=15 = PASS
SELECT * FROM GOLD.VW_RECON_SALES_MONETARY;   -- net_variance=0.00, Net=22,059,000.00 INR = PASS
SELECT * FROM GOLD.VW_RECON_LAYER_COUNTS;
SELECT * FROM GOLD.VW_RECON_QUARANTINE_SUMMARY;
```

### Expected Final KPIs (After Day 3)
| KPI | Expected Value |
| :--- | ---: |
| Production Volume | **19** units |
| Avg Manufacturing Hours | **17.13** hrs |
| First-Pass Yield (%) | **84.21%** |
| Defects per 100 Vehicles | **26.32** *(5 total defects: 3 orders with `PAINT`)* |
| Rework Hours per Vehicle | **0.39** hrs *(7.50 total rework hrs)* |
| Total Vehicles Sold | **15** units |
| Gross Revenue / Total Discount / Net Revenue | **₹2,27,50,000 / ₹6,91,000 / ₹2,20,59,000** |
| Avg Selling Price | **₹14,70,600** |
| Discount Rate (%) | **3.04%** |
| Production-to-Sale Lead Time (15 matched VINs) | Avg **9.67** days *(Min 5, Max 17)* |

### Idempotency Re-Run Test
- [ ] Re-run `snowflake/02_silver/02_load_silver_tables.sql` **a second time**.
- [ ] Re-run `snowflake/03_gold/03_load_gold_merge.sql` **a second time**.
- [ ] Verify counts stay **`FACT_PRODUCTION = 19`** and **`FACT_SALES = 15`**, and Day 3 updates (`PO00020` = 18.6 hrs / 2 defects, `INV00014` = ₹52,000 discount) are NOT reverted!

---

## 4. Eight-Step Live Demo Flow

1. **Problem Statement:** Separate plant, vehicle, and dealer CSVs plus daily updates make analytics error-prone.
2. **Architecture:** Show the Mermaid diagram in [`README.md`](../README.md) (`S3 → Snowflake Bronze/Silver/Gold → Power BI`).
3. **Data Ingestion:** Show the S3 folder structure + `LIST @BRONZE.S3_RAW_STAGE;` (zero hardcoded AWS keys!).
4. **Bronze Layer:** Query row counts on `BRONZE.RAW_*` tables (raw `STRING` landing + `_source_file`).
5. **Silver Layer:** Show `03_data_quality_checks.sql` (17-char VIN check, deduplication, `AUDIT.QUARANTINE_RECORDS`, CDC ops by batch).
6. **Gold Layer:** Show the 5 dimensions (`DIM_DATE`, `DIM_VEHICLE`, `DIM_PLANT`, `DIM_DEALER`, `DIM_DEFECT` incl. `NONE`/`PAINT`/`-1`) and 2 facts (`FACT_PRODUCTION`, `FACT_SALES`).
7. **Validation:** Show `VW_RECON_CDC_DAILY`, `VW_RECON_FACT_COUNTS`, `VW_RECON_SALES_MONETARY` (all `PASS`), and mention the idempotency re-run test.
8. **Power BI Dashboard:** Walk through Pages 1–4 (*Executive Overview*, *Production Analysis*, *Sales Analysis*, *Vehicle & Business Insights*).

---

## 5. Two-Minute Presentation Script

> *"Good morning judges! Our project is the **ABC Motors Car Manufacturing Data Engineering Pipeline**. ABC Motors produces vehicles in Chennai and Pune and sells them through regional dealers in Chennai, Pune, and Delhi. Because production, vehicle, reference, and sales data arrive as separate CSV files with daily changes—new completions, rework defects, discount edits, and cancellations—manual reporting becomes unreliable.*
>
> *We built a simple, end-to-end cloud ELT pipeline using **AWS S3, Snowflake, SQL, and Power BI**. Raw Day 1, Day 2, and Day 3 CSV files land securely in **AWS S3** and connect to **Snowflake** using a read-only **IAM Role and Storage Integration**—zero hardcoded access keys.*
>
> *Inside Snowflake, we implemented the **Medallion Architecture**:*
> - ***Bronze*** *loads raw files as strings with source lineage so nothing fails during ingestion.*
> - ***Silver*** *cleans types, validates 17-character VINs and sales math, deduplicates CDC batches, and quarantines bad records in `AUDIT.QUARANTINE_RECORDS`.*
> - ***Gold*** *builds a Star Schema with **5 conformed dimensions** (`Date`, `Vehicle`, `Plant`, `Dealer`, `Defect`) and **2 fact tables** (`Production`, `Sales`), loaded with idempotent `MERGE` logic.*
>
> *We verified Day 1 through Day 3 CDC automatically: production moves **18 → 20 → 19** after 2 inserts, updates, and 1 delete, while sales moves **13 → 14 → 15**. In fact, our reconciliation view even caught a typo in the Day 3 README text that said 14 instead of 15! All reconciliation checks return **PASS**, net revenue variance is **₹0.00**, and re-running the pipeline creates zero duplicates.*
>
> *Finally, **Power BI** reads directly from `GOLD` to deliver 4 interactive pages covering executive KPIs, plant & defect quality, dealer revenue in INR, and vehicle/lead-time insights. Thank you!"*

---

## 6. Five-Minute Detailed Demo Script

- **0:00–0:45 — Problem & Architecture:** Open [`README.md`](../README.md). Explain the 4-member split (S3, Bronze, Silver, Gold/BI) and why S3 + Snowflake + Power BI fits cloud ELT.
- **0:45–1:30 — AWS S3 & Secure Ingestion:** Show `s3://car-manufacturing-pipeline-webcoders/raw/` (or `data/raw/`), explain read-only IAM Role + External ID trust policy, and run `LIST @BRONZE.S3_RAW_STAGE;`.
- **1:30–2:15 — Bronze & Silver DQ:** Show `BRONZE.RAW_PRODUCTION_ORDERS` (20 rows: 18 `Completed`, 2 `In Progress`). Run `03_data_quality_checks.sql` to show zero invalid VINs, zero duplicate keys, zero orphan FKs, and the CDC op counts.
- **2:15–3:15 — Gold Star Schema & CDC Merge:** Briefly show `01_create_dimensions.sql` (`-1` Unknown, `NONE`, `PAINT`) and explain how `03_load_gold_merge.sql` guards updates with `last_change_ts` for replay safety.
- **3:15–4:00 — Reconciliation & Idempotency:** Query `VW_RECON_CDC_DAILY`, `VW_RECON_FACT_COUNTS`, and `VW_RECON_SALES_MONETARY` (`PASS`, `net_variance = 0.00`). Highlight the `README_Day3.txt` `14` vs `15` catch and mention the re-run test keeps counts at `19` and `15`.
- **4:00–5:00 — Power BI Dashboard & Business Insights:** Walk through the 4 pages: ₹2.21 Cr net revenue, 84.2% first-pass yield (3 orders with `PAINT` defects), 9.67-day average lead time, and balanced 4-model/4-fuel-type portfolio.

---

## 7. Likely Judge Questions & Simple Answers

- **Q: Why use Bronze, Silver, and Gold instead of one big table?**
  *A:* Bronze keeps raw data untouched for replay, Silver handles cleaning and quarantining bad rows, and Gold gives a fast Star Schema built specifically for dashboards.
- **Q: How is AWS S3 connected securely to Snowflake?**
  *A:* Using a Snowflake **Storage Integration** with a read-only **AWS IAM Role** and External ID trust policy — no access keys or passwords are stored in code.
- **Q: What happens if a CSV has a bad VIN or wrong net sales amount?**
  *A:* Silver catches it before it reaches Gold and inserts it into `AUDIT.QUARANTINE_RECORDS` with the raw payload and exact error reason.
- **Q: What happens if Day 2 is loaded twice by mistake?**
  *A:* Silver deduplicates by business key + latest `change_timestamp`, and Gold uses timestamp-guarded `MERGE`, so counts stay `19` and `15` with zero duplicates.
- **Q: Why did you choose manual sequential SQL over Airflow/Terraform?**
  *A:* For a college hackathon, keeping the pipeline simple, transparent, and runnable in Snowflake makes it easier for all 4 members to understand, debug, and explain. We also included an optional Task DAG skeleton in `snowflake/04_orchestration/`.
- **Q: Why is `FACT_SALES` 15 rows when `README_Day3.txt` mentions 14?**
  *A:* We audited the actual CSVs: Day 1 has 13 invoices, Day 2 adds 2 and deletes 1 (= 14), and Day 3 adds 2 and deletes 1 (= **15**). Our reconciliation view computes the target dynamically from source data so it never hides discrepancies.
- **Q: What if a sale arrives before its vehicle exists in `DIM_VEHICLE`?**
  *A:* It links to surrogate key **`-1` (`Unknown`)** instead of failing or dropping the sale, and Part E of `03_load_gold_merge.sql` automatically backfills it once the vehicle arrives.
