# Freight Invoice Data Quality & Reconciliation (T-SQL)

A Microsoft SQL Server / Azure SQL data quality project designed to audit freight shipments against customer rate tables and billing records before month-end invoicing.

## Business Problem
In high-volume freight operations, disconnected order entry, rating, and billing workflows frequently lead to revenue leakage and customer disputes. This project automates exception detection across three core billing failure modes:
1. **Unbilled Shipments:** Completed deliveries missing a corresponding customer invoice.
2. **Duplicate Invoices:** Shipments billed more than once.
3. **Rate & Billing Variances:** Invoices where the billed amount does not match contracted per-mile customer rates.

## Repository Structure
* `sql/01_schema.sql` — Creates the relational tables (`dbo.Rates`, `dbo.Shipments`, `dbo.Invoices`, `dbo.InvoiceStaging`, and `dbo.InvoiceErrors`).
* `sql/02_sample_data.sql` — Populates realistic freight rate, shipment, and invoice test records containing intentional billing anomalies.
* `sql/03_reconciliation_queries.sql` — Runs standalone diagnostic queries, consolidates exceptions using a Common Table Expression (CTE), and logs flagged records into `dbo.InvoiceErrors`.

## SQL Techniques Demonstrated
* **Anti-Join Validation (`LEFT JOIN ... WHERE IS NULL`):** Isolates completed shipments with no matching invoice record.
* **Duplicate Detection (`GROUP BY` / `HAVING`):** Aggregates invoice counts per shipment ID to flag duplicate billing.
* **Cross-Table Variance Auditing (`INNER JOIN`):** Calculates expected freight charges (`Miles * RatePerMile`) and flags discrepancies against billed amounts.
* **Unified Exception Logging (`CTE` + `UNION ALL`):** Consolidates all validation rules into a single repeatable audit pipeline that writes actionable error descriptions to `dbo.InvoiceErrors`.

## Sample Audit Output (`dbo.InvoiceErrors`)
Running `03_reconciliation_queries.sql` against the sample dataset catches all four planted anomalies:

| ShipmentID | Reason |
| :--- | :--- |
| **1003** | Duplicate invoice detected: 2 invoices billed |
| **1004** | Billing variance: billed $1200.00 vs expected $1500.00 |
| **1006** | Unbilled shipment: no matching invoice found (Expected: $600.00) |
| **1008** | Unbilled shipment: no matching invoice found (Expected: $1350.00) |

## How to Run
Tested on **Azure SQL Database** and **SQL Server Management Studio (SSMS)**:
1. Execute `sql/01_schema.sql` to build the tables.
2. Execute `sql/02_sample_data.sql` to insert the sample rates, shipments, and invoices.
3. Execute `sql/03_reconciliation_queries.sql` to run the validation checks and populate `dbo.InvoiceErrors`.
