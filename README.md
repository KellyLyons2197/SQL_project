# SQL Project: Dream Homes NYC Data Loading (from Checkpoint 4)- Group 1 
This notebook (FINAL_SQL_ETL.ipynb) is the ETL step of our Dream Homes project. It reads five dummy-data csv files, cleans and reshapes them with pandas, and loads them into a PostgreSQL database with SQLAlchemy.

## Pipeline overview
1. **Generate Data**: Five csv files of dummy real-estate data, created manually with AI help for address/zip code matches, with deliberate formats, missing values, etc)
2. **Clean and Transform**: Standardize formats, fix edge cases and split the wide CSVs into normalized tables
3. **Load** Write each table to PostgreSQL

Target scale: 5-6 offices, no more than 50 agents and about 20 transactions per agent

## Input files:
| File | Contents |
|---|---|
| `dummy_listings - Sheet1.csv` | Listings, properties, neighborhoods, agent licenses, appointments and open houses |
| `dummy_clients - Sheet1.csv` | Clients and their neighborhood interests |
| `dummy_employees - Sheet1.csv` | Employees and office details |
| `dummy_transactions - Sheet1.csv` | Offers and closed transactions |
| `dummy_expenses - Sheet1.csv` | Monthly office expenses |

Zip codes and phone numbers are read as strings so leading zeros are kept. 

## Data Cleaning
Two helper functions handle the most common problems:
 
- `clean_money(series)` strips `$` and `,` and converts the values to numbers (anything it can't parse becomes `NaN`).
- `clean_id(series, prefix)` strips a letter prefix (e.g. `C102` → `102`, `E7` → `7`) and converts the result to a nullable integer.

Other fixes: 
- **Employees:** `state_code` value `New York` becomes `NY`; base pay is converted to a number.
- **Expenses:** IDs and amounts are converted to numbers; `expense_month` (`YYYY-MM`) becomes a date on the first of the month.
- **Clients:** IDs and budgets are converted to numbers; interest type `For Rent` becomes `Rent`.
- **Listings:** client and owner IDs, HOA fees, property tax and asking price are converted to numbers; `commission_percent` becomes a decimal. 
- **Transactions:** client IDs and all money columns are converted to numbers.

## Constraint-driven edge cases
- **`chk_listing_closed`:** Active or Pending listings must have no `off_market_date`, so any date on those is cleared. Closed listings with no `off_market_date` get their `list_date` instead. This passes the constraint and also flags the rows as originally missing a date.
- **Client interests:** only rows with interest type `Buy` or `Rent` are loaded, to satisfy the check constraint.
- **Offers:** an `appointment_id` that doesn't match a loaded appointment is set to `NULL`, so the foreign key holds.

## Load order
Tables must be loaded in dependency order, so parent rows MUST exist before the child row references them. 

| Section | Tables |
|---|---|
| Corporate | `offices`, `employees`, `agents`, `agent_licenses`, `office_expenses` |
| Homes and neighborhoods | `neighborhoods`, `properties` |
| Clients | `clients`, `client_neighborhood_interests` |
| Listings | `listings`, `listing_price_history` |
| Showings and open houses | `appointments`, `open_houses`, `open_house_attendees` |
| Offers and transactions | `offers`, `transactions` |

Before each load, rows missing required columns  (NOT NULL columns) are dropped, and duplicates on the table's key are removed. 

## Requirements
- Python 3 with `pandas`, `sqlalchemy` and `psycopg2-binary` (the notebook installs `psycopg2-binary`)
- A running PostgreSQL server with a database named `dream_houses`
- The schema (tables and constraints) must already exist. This notebook only inserts data and does not create tables. Look at **FINAL_SQL_schema.sql** to create tables.

## Additional Links
### LucidChart
Our LucidChart link: https://lucid.app/lucidchart/cd4f1e99-963c-4216-b018-6820c83641bc/edit?viewport_loc=-2414%2C-1288%2C6330%2C3902%2CZuxUn3SqZeY~&invitationId=inv_e1955c3b-cca7-4239-b0dd-f55043eab1b1 

### Metabase Dashboards
Executive Dashboard: http://localhost:3000/public/dashboard/bca357df-9deb-4adb-9129-d2f8820cb645 
Agent Dashboard: http://localhost:3000/public/dashboard/82af07ea-39d2-4c13-86f6-4e8091e90b99 
