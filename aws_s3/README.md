# Member 1 — AWS S3 Raw Data Lake Setup

## S3 Prefix Structure (Matches `data/raw/`)

```text
s3://<S3_BUCKET_NAME>/raw/
├── vehicle_master/vehicle_master.csv
├── production_orders/production_orders_cdc.csv
├── dealer_sales/dealer_sales.csv
├── quality_inspection/                          # optional JSON if provided later
├── reference/
│   ├── calendar.csv
│   ├── dealer_master.csv
│   ├── model_catalog.csv
│   └── plant_master.csv
└── incremental_cdc/
    ├── day2/
    │   ├── fact_production_day2_incremental.csv
    │   └── fact_sales_day2_incremental.csv
    └── day3/
        ├── fact_production_day3_incremental.csv
        └── fact_sales_day3_incremental.csv
```

## Checklist
- [ ] Create S3 bucket in your chosen AWS region (`ap-south-1`).
- [ ] Upload the contents of `data/raw/` into `s3://<S3_BUCKET_NAME>/raw/` preserving the folder structure above.
- [ ] Create an IAM role for Snowflake Storage Integration using `iam_policy_template.json` (read-only).
- [ ] Share bucket name + IAM Role ARN with Member 2 (`snowflake/00_setup/02_create_storage_integration.sql`).
