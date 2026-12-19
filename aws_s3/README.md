# Member 1 — AWS S3 & IAM Setup (Simple Console Guide)

No Terraform or CloudFormation is required for this hackathon. You can complete everything in the **AWS Management Console** in about 5–10 minutes.

---

## 1. S3 Bucket & Folder Structure

- **Bucket Name:** `car-manufacturing-pipeline-webcoders`
- **Region:** `ap-south-1` *(use the same region you created the bucket in)*
- **Upload Target:** Upload the contents of `data/raw/` into `s3://car-manufacturing-pipeline-webcoders/raw/` keeping this exact structure:

```text
s3://car-manufacturing-pipeline-webcoders/raw/
├── vehicle_master/
│   └── vehicle_master.csv
├── production_orders/
│   └── production_orders_cdc.csv
├── dealer_sales/
│   └── dealer_sales.csv
├── quality_inspection/                          # Optional JSON folder (no file in provided zip)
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

> **Tip:** Do **not** upload `README_Day2.txt` / `README_Day3.txt` (they won't break `PATTERN = '.*[.]csv'`, so skipping them keeps S3 clean). Keep **Block all public access** enabled — Snowflake reads S3 securely via IAM.

---

## 2. Create a Read-Only IAM Policy

1. Open **AWS Console → IAM → Policies → Create policy → JSON**.
2. Paste the contents of [`iam_policy_template.json`](iam_policy_template.json).
   - It grants **read-only** access (`GetObject`, `GetObjectVersion`, `ListBucket`, `GetBucketLocation`) only to `car-manufacturing-pipeline-webcoders/raw/*`.
3. Name the policy (e.g., `SnowflakeReadCarMfgRaw`) and click **Create policy**.

---

## 3. Create the IAM Role for Snowflake

1. Open **AWS Console → IAM → Roles → Create role**.
2. **Trusted entity type:** Select **AWS account → This account**.
3. Check **Require external ID** and enter a temporary dummy value like `0000` *(you will replace it with Snowflake's real External ID in Step 5)*.
4. Click **Next**, search for and attach your `SnowflakeReadCarMfgRaw` policy.
5. Name the role (e.g., `snowflake-car-mfg-s3-role`) and click **Create role**.
6. Copy the **Role ARN** — it looks like `arn:aws:iam::<ACCOUNT_ID>:role/<SNOWFLAKE_S3_ROLE>`.

---

## 4. Create Storage Integration in Snowflake (Member 2)

1. Open [`snowflake/00_setup/02_create_storage_integration.sql`](../snowflake/00_setup/02_create_storage_integration.sql).
2. Replace `<ACCOUNT_ID>` and `<SNOWFLAKE_S3_ROLE>` with your actual IAM Role ARN from Step 3.
3. Run the `CREATE OR REPLACE STORAGE INTEGRATION S3_ABC_MOTORS_INT ...` statement.
4. Run:
   ```sql
   DESC INTEGRATION S3_ABC_MOTORS_INT;
   ```
5. Copy these two exact values from the output:
   - **`STORAGE_AWS_IAM_USER_ARN`**
   - **`STORAGE_AWS_EXTERNAL_ID`**

---

## 5. Update the IAM Role Trust Policy (Member 1)

1. Back in **AWS Console → IAM → Roles →** open your Snowflake role.
2. Click the **Trust relationships** tab → **Edit trust policy**.
3. Replace the `Principal.AWS` value with **`STORAGE_AWS_IAM_USER_ARN`** and the `sts:ExternalId` value with **`STORAGE_AWS_EXTERNAL_ID`**:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": "<STORAGE_AWS_IAM_USER_ARN_FROM_SNOWFLAKE>"
      },
      "Action": "sts:AssumeRole",
      "Condition": {
        "StringEquals": {
          "sts:ExternalId": "<STORAGE_AWS_EXTERNAL_ID_FROM_SNOWFLAKE>"
        }
      }
    }
  ]
}
```

4. Click **Update policy**.

---

## 6. Verify Connection

Have Member 2 run [`snowflake/00_setup/03_create_file_formats_and_stage.sql`](../snowflake/00_setup/03_create_file_formats_and_stage.sql) and check:
```sql
LIST @BRONZE.S3_RAW_STAGE;
```
All **11 CSV files** (7 Day 1 + 2 Day 2 + 2 Day 3) should appear in the output.
