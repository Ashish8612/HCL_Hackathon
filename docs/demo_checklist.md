# Live Demo Checklist — ABC Motors (AWS S3 + Snowflake + Power BI)

Use this step-by-step script during your hackathon presentation to verify and demonstrate every requirement cleanly.

---

## 1. Pre-Demo Setup (5 Minutes Before Presenting)

- [ ] **AWS S3 (`ap-south-1`):** Confirm `data/raw/` is uploaded under `s3://<S3_BUCKET_NAME>/raw/` matching [aws_s3/README.md](../aws_s3/README.md).
- [ ] **IAM Role & Trust Policy:** Confirm read-only policy from `aws_s3/iam_policy_template.json` and Snowflake Trust Policy (`STORAGE_AWS_IAM_USER_ARN`, `STORAGE_AWS_EXTERNAL_ID`) are applied.
- [ ] **Snowflake Placeholders:** Replace `<ACCOUNT_ID>`, `<SNOWFLAKE_S3_ROLE>`, and `<S3_BUCKET_NAME>` in `snowflake/00_setup/02_*.sql` and `03_*.sql`.
- [ ] **Power BI Desktop:** Open saved `.pbix` in `power_bi/dashboards/` and refresh against `ABC_MOTORS_DW.GOLD`.

---

## 2. Exact Snowflake Execution Order

1. `snowflake/00_setup/01_create_database_and_schemas.sql`
2. `snowflake/00_setup/02_create_storage_integration.sql` *(verify `DESC INTEGRATION`)*
3. `snowflake/00_setup/03_create_file_formats_and_stage.sql` *(verify `LIST @BRONZE.S3_RAW_STAGE;` shows all CSVs)*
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

## 3. Expected Verification Numbers (Check During Demo)

### Bronze Row Counts
- `RAW_VEHICLE_MASTER`: **20**
- `RAW_PRODUCTION_ORDERS`: **20** *(18 `Completed`, 2 `In Progress` — `PO00019`, `PO00020`)*
- `RAW_DEALER_SALES`: **13** (`INV00001`–`INV00013`, `INR`)
- `RAW_REF_MODEL_CATALOG`: **4** | `RAW_REF_PLANT_MASTER`: **2** | `RAW_REF_DEALER_MASTER`: **3** | `RAW_REF_CALENDAR`: **75**
- `RAW_FACT_PRODUCTION_CDC`: **6** *(3 Day 2 + 3 Day 3)*
- `RAW_FACT_SALES_CDC`: **8** *(4 Day 2 + 4 Day 3)*

### Day 1 → Day 2 → Day 3 Progression
| Batch | `FACT_PRODUCTION` | `FACT_SALES` | Key CDC Proof |
| :--- | :---: | :---: | :--- |
| **Day 1** | **18** | **13** | `PO00019`, `PO00020` excluded while `In Progress` |
| **Day 2** | **20** | **14** | Prod: `2 INS, 1 UPD, 0 DEL` · Sales: `2 INS, 1 UPD, 1 DEL` (`INV00008` deleted) |
| **Day 3** | **19** | **14** | Prod: `0 INS, 2 UPD, 1 DEL` (`PO00018` deleted) · Sales: `2 INS, 1 UPD, 1 DEL` (`INV00010` deleted) |

### Reconciliation Views (All Should Show `PASS`)
```sql
SELECT * FROM GOLD.VW_RECON_CDC_DAILY;        -- All 4 rows = PASS
SELECT * FROM GOLD.VW_RECON_FACT_COUNTS;      -- 19 prod, 14 sales = PASS
SELECT * FROM GOLD.VW_RECON_SALES_MONETARY;   -- net_variance = 0.00 = PASS
SELECT * FROM GOLD.VW_RECON_LAYER_COUNTS;
SELECT * FROM GOLD.VW_RECON_QUARANTINE_SUMMARY;
```

---

## 4. Idempotency Re-Run Test (Proves Replay Safety!)
- [ ] Re-run `snowflake/02_silver/02_load_silver_tables.sql` AND `snowflake/03_gold/03_load_gold_merge.sql` a **second time**.
- [ ] Confirm `GOLD.FACT_PRODUCTION` is still **19** (zero duplicates) and `GOLD.FACT_SALES` is still **14** (`PO00006`, `PO00012`, `PO00020`, `INV00005`, `INV00014` retain their latest Day 2/Day 3 values!).

---

## 5. 2-Minute Live Demo Flow (Judge Walkthrough)
1. **Architecture (15s):** Show [architecture.md](architecture.md) — `S3 → Snowflake Bronze/Silver/Gold → Power BI`.
2. **Data Lake & Bronze (20s):** Show `LIST @BRONZE.S3_RAW_STAGE;` + `RAW_*` raw tables (no hardcoded AWS keys!).
3. **Data Quality & Silver (20s):** Run `03_data_quality_checks.sql` — 17-char VIN check, deduplication, quarantine table.
4. **Star Schema & CDC Reconciliation (35s):** Show `VW_RECON_CDC_DAILY`, `VW_RECON_FACT_COUNTS` (`19` & `14`), `VW_RECON_SALES_MONETARY` (`net_variance = 0.00`).
5. **Power BI Dashboard (30s):** Walk through Pages 1–4 (Executive KPIs, Manufacturing/Defects `NONE` vs `PAINT`, Sales in `₹ INR`, Reconciliation page).
