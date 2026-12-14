# Dream Homes NYC: Relational Database, ETL and Dashboards (Group 1)

APAN 5310 final project. We designed a 16-table PostgreSQL database in third normal form (3NF) for Dream Homes NYC, a five-office real estate brokerage. This repository holds the schema, the ETL notebook that loads the data, our analytical SQL procedures, the ERD and the source data.

**Team:** Kelly Lyons, Patrick Chen, Elizabeth Warren

## Repository contents
| File | What it is |
|---|---|
| `FINAL_sql_schema.sql` | CREATE TABLE script for all 16 tables, with keys and constraints. Run this first. |
| `FINAL_SQL_ETL.ipynb` | ETL notebook: reads the five CSVs, cleans them with pandas and loads them with SQLAlchemy |
| `dream_homes_analytical_procedures.sql` | Our 10 analytical SQL procedures |
| `Project Schema - ERD.png` | Entity-relationship diagram |
| `dummy_*.csv` | The five source data files (see Input files) |

## Quick start
1. Create a PostgreSQL database named `dream_homes`.
2. Run `FINAL_sql_schema.sql` against it (for example in pgAdmin's Query Tool) to create the tables.
3. Put the notebook and the five CSVs in the same folder.
4. In the notebook's connection cell, set your password:
   ```python
   conn_url = 'postgresql+psycopg2://postgres:<password>@localhost:5432/dream_homes'
   ```
5. Run all cells once, top to bottom.

Run the notebook only once per empty database. The loads append rows, so a second run causes duplicate-key errors; to reload, drop and recreate the tables first.

## Pipeline overview
1. **Generate data:** five CSV files of dummy real estate data, created manually with AI help for matching addresses and ZIP codes. We deliberately included messy formats and missing values to mimic a real client archive.
2. **Clean and transform:** standardize formats, fix edge cases and split the wide CSVs into normalized tables.
3. **Load:** write each table to PostgreSQL in dependency order.

Target scale: 5 offices, no more than 50 agents and about 20 transactions per agent.

## Input files
| File | Contents |
|---|---|
| `dummy_listings - Sheet1.csv` | Listings, properties, neighborhoods, agent licenses, appointments and open houses |
| `dummy_clients - Sheet1.csv` | Clients and their neighborhood interests |
| `dummy_employees - Sheet1.csv` | Employees and office details |
| `dummy_transactions - Sheet1.csv` | Offers and closed transactions |
| `dummy_expenses - Sheet1.csv` | Monthly office expenses |

ZIP codes and phone numbers are read as strings so leading zeros are kept.

## Data cleaning
Two helper functions handle the most common problems:

- `clean_money(series)` strips `$` and `,` and converts the values to numbers (anything it can't parse becomes `NaN`).
- `clean_id(series, prefix)` strips a letter prefix (e.g. `C102` → `102`, `E7` → `7`) and converts the result to a nullable integer.

Other fixes:
- **Employees:** `state_code` value `New York` becomes `NY`; base pay is converted to a number.
- **Expenses:** IDs and amounts are converted to numbers; `expense_month` (`YYYY-MM`) becomes a date on the first of the month.
- **Clients:** IDs and budgets are converted to numbers; interest type `For Rent` becomes `Rent`.
- **Listings:** client and owner IDs, HOA fees, property tax and asking price are converted to numbers; `commission_percent` (e.g. `5%`) becomes a decimal (`0.05`).
- **Transactions:** client IDs and all money columns are converted to numbers.

## Constraint-driven edge cases
- **`chk_listing_closed`:** Active or Pending listings must have no `off_market_date`, so any date on those is cleared. Closed listings with no `off_market_date` get their `list_date` instead. This passes the constraint and also flags the rows as originally missing a date.
- **Client interests:** only rows with interest type `Buy` or `Rent` are loaded, to satisfy the check constraint.
- **Offers:** an `appointment_id` that doesn't match a loaded appointment is set to `NULL`, so the foreign key holds.

## Load order
Tables are loaded in dependency order, so parent rows exist before any child row references them.

| Section | Tables |
|---|---|
| Corporate | `offices`, `employees`, `agents`, `agent_licenses`, `office_expenses` |
| Homes and neighborhoods | `neighborhoods`, `properties` |
| Clients | `clients`, `client_neighborhood_interests` |
| Listings | `listings`, `listing_price_history` |
| Showings and open houses | `appointments`, `open_houses`, `open_house_attendees` |
| Offers and transactions | `offers`, `transactions` |

Before each load, rows missing required (NOT NULL) columns are dropped, and duplicates on the table's key are removed.

## Analytical procedures
`dream_homes_analytical_procedures.sql` contains 10 queries that answer the client's business questions, including net profit by office, year-over-year neighborhood rankings, a 2027 expense forecast using CAGR, client demand in neighborhoods with no active listings, agent open-house-to-offer speed, and the top expenses per office. Each query is labeled with its question.

## Dashboards (Metabase)
We built two dashboards in Metabase on top of the same database:

- **Executive Dashboard:** for the C-suite and managers. Office expenses, transaction history and agent performance, filterable by office, agent, expense category and date, and viewable by year, quarter or month.
- **Agent Dashboard:** for agents. Client lookup and leads, listings, showings, open houses and offers. Contains no salary, commission or expense data.

Public links:
- Executive Dashboard: http://localhost:3000/public/dashboard/bca357df-9deb-4adb-9129-d2f8820cb645
- Agent Dashboard: http://localhost:3000/public/dashboard/82af07ea-39d2-4c13-86f6-4e8091e90b99

Screenshots of both dashboards are included in our final report.

## Requirements
- Python 3 with `pandas`, `sqlalchemy` and `psycopg2-binary` (the notebook installs `psycopg2-binary`)
- A running PostgreSQL server with a database named `dream_homes`
- The schema must already exist. The notebook only inserts data and does not create tables; run `FINAL_sql_schema.sql` first.
- With SQLAlchemy 2.1 or later, the connection string must name the driver: `postgresql+psycopg2://...`
- Metabase (optional, for the dashboards)

## Links
### LucidChart
Our LucidChart link: https://lucid.app/lucidchart/cd4f1e99-963c-4216-b018-6820c83641bc/edit?viewport_loc=-2414%2C-1288%2C6330%2C3902%2CZuxUn3SqZeY~&invitationId=inv_e1955c3b-cca7-4239-b0dd-f55043eab1b1 

### Metabase Dashboards
Executive Dashboard: http://localhost:3000/public/dashboard/bca357df-9deb-4adb-9129-d2f8820cb645 

Agent Dashboard: http://localhost:3000/public/dashboard/82af07ea-39d2-4c13-86f6-4e8091e90b99 
