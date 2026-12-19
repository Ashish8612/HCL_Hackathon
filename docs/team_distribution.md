# Team Work Distribution (4 Members)

Aligned with the **AWS S3 + Snowflake + Power BI** workflow diagram:

| Member | Focus Area | Owned Folders | Key Deliverables |
| :--- | :--- | :--- | :--- |
| **Member 1** | Data Collection & AWS S3 | `aws_s3/`, `data/` | Understand/collect datasets, create S3 bucket, organize prefixes, upload raw CSV/JSON files, prepare IAM policy |
| **Member 2** | Snowflake Ingestion & Bronze | `snowflake/00_setup/`, `snowflake/01_bronze/` | Configure Storage Integration, File Formats, External Stage, create Bronze raw tables, load via `COPY INTO` |
| **Member 3** | Silver Layer & Data Quality | `snowflake/02_silver/` | Clean/standardize VINs, dates, codes; deduplicate; quarantine invalid records; retain detailed inspections |
| **Member 4** | Gold Layer & Data Warehouse | `snowflake/03_gold/`, `power_bi/` | Build 5 dimensions + 2 facts, idempotent `MERGE`, late-arriving dim handling, KPI & reconciliation views, Power BI hookup |
