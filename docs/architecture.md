# Architecture Overview (AWS S3 + Snowflake + Power BI)

```mermaid
flowchart LR
    subgraph Sources["Data Sources"]
        V["Vehicle Master (CSV)"]
        P["Production Orders (CSV / CDC)"]
        Q["Quality Inspection (JSON)"]
        S["Dealer & Sales (CSV / DB)"]
        R["Reference Data (Catalog, Plants, Dealers, Calendar)"]
    end

    subgraph AWS["AWS S3 Data Lake"]
        S3["Amazon S3 Bucket (Raw Storage)"]
    end

    subgraph SF["Snowflake Data Warehouse (ELT)"]
        SI["Storage Integration + External Stage"]
        B["BRONZE (Raw Tables via COPY INTO)"]
        SV["SILVER (Cleaned, Deduplicated, Quarantine)"]
        G["GOLD (Star Schema: 5 Dims + 2 Facts + KPI & Recon Views)"]
    end

    subgraph BI["Visualization"]
        PBI["Power BI Dashboard"]
    end

    V --> S3
    P --> S3
    Q --> S3
    S --> S3
    R --> S3
    S3 --> SI --> B --> SV --> G --> PBI
```

## Layer Responsibilities

1. **AWS S3 (Data Lake):** Durable landing zone for original CSV/JSON/CDC extracts partitioned by source and load date (`raw/<source>/load_date=YYYY-MM-DD/`).
2. **Snowflake Bronze:** Exact raw copy of source data loaded via `COPY INTO`, preserving source filenames and ingestion timestamps.
3. **Snowflake Silver:** Standardized VINs (17 chars), trimmed strings, typed timestamps/amounts, deduplicated records, detailed inspections retained, and invalid records routed to quarantine.
4. **Snowflake Gold:** Conformed Star Schema (`Dim_Date`, `Dim_Vehicle`, `Dim_Plant`, `Dim_Dealer`, `Dim_Defect`, `Fact_Production`, `Fact_Sales`) with idempotent `MERGE`, late-arriving dimension handling, KPI views, and source-to-target reconciliation.
5. **Power BI:** Connects directly to `GOLD` views/tables for Production, Quality, Sales, and Reconciliation dashboards.
