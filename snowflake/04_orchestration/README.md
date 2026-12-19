# Orchestration & Incremental Runs

Placeholder for scheduling and monitoring once Bronze, Silver, and Gold SQL scripts are implemented.

Recommended Snowflake-native options:
- **Streams + Tasks** for incremental `BRONZE → SILVER → GOLD` DAG execution.
- Watermark / batch audit table (`AUDIT.PIPELINE_RUN_LOG`) to track `run_id`, `load_date`, row counts, status, and errors.
- Ensure every Silver/Gold load is **idempotent** (`MERGE`) so re-running a batch creates no duplicates.
