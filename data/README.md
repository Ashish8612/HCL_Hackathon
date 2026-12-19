# Loaded Raw Data (Day 1, Day 2, Day 3)

Extracted from `Car_Manufacturing_Use_cases.zip` and organized to match the **AWS S3 `raw/` prefix structure**.

## Day 1 — Initial Load
| Folder | File | Rows (excl. header) | Notes |
| :--- | :--- | ---: | :--- |
| `raw/vehicle_master/` | `vehicle_master.csv` | 20 | `SYNTHCAR000000001`–`020` |
| `raw/production_orders/` | `production_orders_cdc.csv` | 20 | 18 `Completed`, 2 `In Progress` (`PO00019`, `PO00020`) |
| `raw/dealer_sales/` | `dealer_sales.csv` | 13 | `INV00001`–`INV00013` (currency: `INR`) |
| `raw/reference/` | `model_catalog.csv` | 4 | `SED01`, `SUV02`, `EV003`, `SUV04` |
| `raw/reference/` | `plant_master.csv` | 2 | `PL01` (Chennai), `PL02` (Pune) |
| `raw/reference/` | `dealer_master.csv` | 3 | `DL01`, `DL02`, `DL03` |
| `raw/reference/` | `calendar.csv` | 75 | Starting `2026-10-01` |

## Day 2 — Incremental CDC Batch (`2026-12-16`)
| Folder | File | Operations |
| :--- | :--- | :--- |
| `raw/incremental_cdc/day2/` | `fact_production_day2_incremental.csv` | 2 `INSERT` (`PO00019`, `PO00020`), 1 `UPDATE` (`PO00006`) |
| `raw/incremental_cdc/day2/` | `fact_sales_day2_incremental.csv` | 2 `INSERT` (`INV00014`, `INV00015`), 1 `UPDATE` (`INV00005`), 1 `DELETE` (`INV00008`) |

## Day 3 — Incremental CDC Batch (`2026-12-17`)
| Folder | File | Operations |
| :--- | :--- | :--- |
| `raw/incremental_cdc/day3/` | `fact_production_day3_incremental.csv` | 2 `UPDATE` (`PO00020`, `PO00012`), 1 `DELETE` (`PO00018`) |
| `raw/incremental_cdc/day3/` | `fact_sales_day3_incremental.csv` | 2 `INSERT` (`INV00016`, `INV00017`), 1 `UPDATE` (`INV00014`), 1 `DELETE` (`INV00010`) |

> **Note:** No `quality_inspection` JSON file was included in the uploaded zip. Defect codes (`NONE`, `PAINT`), `defect_count`, `rework_hours`, and `first_pass_flag` appear directly inside the Day 2 & Day 3 production incremental CSVs.
