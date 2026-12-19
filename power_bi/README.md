# Power BI Dashboard Layer

Connect Power BI Desktop to Snowflake:
- **Connector:** Snowflake (`<orgname-accountname>.snowflakecomputing.com`)
- **Warehouse:** `ABC_MOTORS_WH`
- **Database / Schema:** `ABC_MOTORS_DW` → `GOLD`

## Suggested Dashboard Pages
1. **Executive Overview:** Production Volume, Total Vehicles Sold, Net Revenue, First-Pass Yield (%)
2. **Manufacturing & Quality:** Avg Mfg Hours, Defects per 100 Vehicles, Rework Hours/Vehicle, Defect breakdown by plant/model
3. **Sales & Distribution:** Net Revenue, Avg Selling Price, Discount Rate (%), Production-to-Sale Lead Time by region/dealer
4. **Data Quality & Reconciliation:** Source → Bronze → Silver → Gold counts, Quarantined record trends, CDC audit counts

Save your `.pbix` file in `power_bi/dashboards/`.
