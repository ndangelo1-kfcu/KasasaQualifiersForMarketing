# Kasasa Qualifiers For Marketing

## Purpose
This job produces a monthly CSV file of members who qualified for Kasasa requirements for the most recent 4 completed qualification periods.

Output file pattern:
- \\kfcu\share\pr\MIS\Business Intelligence\MarketingData\KasasaQualifiers_<Mon>_<YYYY>.csv

The Python script runs a SQL stored procedure, reads the result set into pandas, then writes the CSV with no header row.

## Files In This Folder
- KasasaQualifiersForMarketing.py
  - Connects to SQL Server database ARCUSYM000 on VSARCU02 using Windows integrated auth.
  - Executes stored procedure cu.KFCU_sp_GetKasasaQualifiers.
  - Exports the procedure result to the network share as CSV.
- KQualifiers.sql
  - Contains the core query logic used by the stored procedure.
  - Builds 4 qualification windows and finds members who meet activity thresholds in all 4 windows.
- KasasaQualifiers
  - SQL Agent style job output artifact (historical run text/binary output).

## End-To-End Flow
1. Script determines current month/year for output filename.
2. Script chooses an installed SQL ODBC driver (17, then 13.1, then 13).
3. Script connects to VSARCU02 / ARCUSYM000.
4. Script runs cu.KFCU_sp_GetKasasaQualifiers.
5. Resulting SSN list is written to CSV for Marketing.

## What The Query Is Doing (KQualifiers.sql)

### 1) Build month-end driven qualification windows
The query first calculates reference dates from the data warehouse date dimension:
- Latest process date from dbo.ufnARCUGetLatestProcessDate().
- Previous month end date key/date from dimDate.
- A start point 5 months back (month begin) to ensure enough month-end rows are available.

It then fills #tempdate with month-end rows and derives:
- KasasaStart = month end date.
- KasasaEnd = day before next month end.

From #tempdate it creates 4 date windows:
- B1..E1
- B2..E2
- B3..E3
- B4..E4

These represent the 4 most recent completed qualification periods used for compliance checks.

### 2) Aggregate transaction counts by account/subaccount/month
The query creates #transach and inserts grouped metrics from SAVINGSTRANSACTION:
- Includes source codes G, O, E only.
- Counts debit-style card/POS activity as numtrans when sourcecode in (G,O) and balancechange < 0.
- Counts ACH activity as numach when sourcecode = E.
- Buckets each transaction into one of the 4 Kasasa months by effective date.

Result: one row per parentaccount + parentid + KasasaMonth with transaction totals.

### 3) Join account/member tables and apply eligibility filters
Final select starts from SAVINGS and joins:
- NAME (type 0, matching process date) to get SSN.
- ACCOUNT (open account only, types 1 or 2) at previous month-end process key.
- #transach four times (B1..B4) to line up each qualification month.

It filters to open Kasasa savings products:
- SAVINGS type in (89, 90, 92, 93)
- Not closed and not charged off

Then enforces qualification criteria in every one of the 4 windows:
- numtrans >= 12
- numach >= 1

Only SSN is selected in output.

## Business Meaning
A member appears in output only if their qualifying account met monthly activity rules for all of the last 4 qualification periods:
- At least 12 qualifying debit transactions per month
- At least 1 ACH transaction per month

This makes the output suitable for Marketing outreach based on sustained qualification behavior rather than single-month activity.

## Notes And Assumptions
- The script currently writes SSN-only output because the SQL final select returns SSN only.
- Process-date logic relies on dimDate and dbo.ufnARCUGetLatestProcessDate() being accurate and current.
- If ODBC driver detection fails, the script attempts to log a custom FunctionError, but that class/logger are not defined in this file.

## Suggested Improvements

- Add error handling in Python for connection/query failures and undefined FunctionError/log usage.
- Add column headers in CSV (if Marketing consumers can accept them).
- Add a runbook note for SQL Agent schedule and expected runtime.
