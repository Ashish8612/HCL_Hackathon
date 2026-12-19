"""Simple Snowflake SQL pipeline runner for the ABC Motors hackathon project.

Usage:
  1. Fill in SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER, SNOWFLAKE_PASSWORD in .env
  2. First time only (to get IAM Trust Policy values):
       python scripts/run_snowflake_pipeline.py --mode setup
  3. After updating AWS IAM Trust Policy & uploading data/raw/ to S3:
       python scripts/run_snowflake_pipeline.py --mode full
"""

import argparse
import os
import sys
from pathlib import Path

from dotenv import load_dotenv
import snowflake.connector

ROOT = Path(__file__).resolve().parent.parent

SETUP_SCRIPTS = [
    "snowflake/00_setup/01_create_database_and_schemas.sql",
    "snowflake/00_setup/02_create_storage_integration.sql",
]

PIPELINE_SCRIPTS = [
    "snowflake/00_setup/03_create_file_formats_and_stage.sql",
    "snowflake/01_bronze/01_create_bronze_tables.sql",
    "snowflake/01_bronze/02_copy_into_bronze.sql",
    "snowflake/02_silver/01_create_silver_and_quarantine_tables.sql",
    "snowflake/02_silver/02_load_silver_tables.sql",
    "snowflake/02_silver/03_data_quality_checks.sql",
    "snowflake/03_gold/01_create_dimensions.sql",
    "snowflake/03_gold/02_create_facts.sql",
    "snowflake/03_gold/03_load_gold_merge.sql",
    "snowflake/03_gold/04_kpi_views.sql",
    "snowflake/03_gold/05_reconciliation_views.sql",
]

IDEMPOTENCY_SCRIPTS = [
    "snowflake/02_silver/02_load_silver_tables.sql",
    "snowflake/03_gold/03_load_gold_merge.sql",
]


def get_connection():
    load_dotenv(ROOT / ".env")
    account = os.getenv("SNOWFLAKE_ACCOUNT", "").strip()
    user = os.getenv("SNOWFLAKE_USER", "").strip()
    password = os.getenv("SNOWFLAKE_PASSWORD", "").strip()
    if not (account and user and password):
        sys.exit(
            "ERROR: Fill in SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER, and SNOWFLAKE_PASSWORD in .env first."
        )
    return snowflake.connector.connect(
        account=account,
        user=user,
        password=password,
        role=os.getenv("SNOWFLAKE_ROLE", "ACCOUNTADMIN"),
    )


def print_rows(cursor, max_rows=20):
    if cursor.description is None:
        return
    cols = [d[0] for d in cursor.description]
    rows = cursor.fetchall()
    if not rows:
        return
    print("  | " + " | ".join(cols) + " |")
    for row in rows[:max_rows]:
        print("  | " + " | ".join(str(v) for v in row) + " |")
    if len(rows) > max_rows:
        print(f"  ... ({len(rows) - max_rows} more rows)")


def run_sql_file(conn, rel_path, show_results=False):
    sql_path = ROOT / rel_path
    print(f"\n>>> Running {rel_path}")
    sql_text = sql_path.read_text(encoding="utf-8")
    cursors = conn.execute_string(sql_text)
    for cur in cursors:
        if show_results:
            print_rows(cur)
        elif cur.description is not None and any(
            col[0].upper() in {"PROPERTY", "NAME", "STATUS", "TABLE_NAME"}
            for col in cur.description
        ):
            print_rows(cur)


def main():
    parser = argparse.ArgumentParser(description="Run ABC Motors Snowflake pipeline")
    parser.add_argument(
        "--mode",
        choices=["setup", "full", "verify"],
        default="full",
        help="setup = run 00_setup/01-02; full = run stage/bronze/silver/gold + idempotency + verify; verify = query recon & KPIs",
    )
    args = parser.parse_args()

    conn = get_connection()
    try:
        if args.mode == "setup":
            for script in SETUP_SCRIPTS:
                run_sql_file(conn, script, show_results=True)
            print(
                "\nNEXT STEP: Copy STORAGE_AWS_IAM_USER_ARN and STORAGE_AWS_EXTERNAL_ID "
                "above into your AWS IAM role's Trust Policy (see aws_s3/README.md)."
            )
            return

        if args.mode == "full":
            for script in PIPELINE_SCRIPTS:
                run_sql_file(conn, script)

            print("\n=== IDEMPOTENCY RE-RUN TEST ===")
            for script in IDEMPOTENCY_SCRIPTS:
                run_sql_file(conn, script)

        # Always print final verification views for full & verify modes
        print("\n=== RECONCILIATION & KPI VERIFICATION ===")
        cur = conn.cursor()
        cur.execute("USE WAREHOUSE ABC_MOTORS_WH")
        cur.execute("USE DATABASE ABC_MOTORS_DW")
        for view in [
            "GOLD.VW_RECON_CDC_DAILY",
            "GOLD.VW_RECON_FACT_COUNTS",
            "GOLD.VW_RECON_SALES_MONETARY",
            "GOLD.VW_RECON_QUARANTINE_SUMMARY",
            "GOLD.VW_KPI_PRODUCTION_SUMMARY",
            "GOLD.VW_KPI_SALES_SUMMARY",
            "GOLD.VW_KPI_LEAD_TIME_SUMMARY",
        ]:
            print(f"\n--- {view} ---")
            cur.execute(f"SELECT * FROM {view}")
            print_rows(cur)
    finally:
        conn.close()


if __name__ == "__main__":
    main()
