# E-commerce sales analysis: Olist (Brazil)

This project answers two questions for an online marketplace: **what drives sales, and what should the business fix first?**
It covers the full process: load the data, clean it in SQL Server, analyze it in Python and show the results in Power BI.

**Tools:** SQL Server, Python (pandas, matplotlib), Power BI

## Main findings

Period: January 2017 to August 2018. 97,905 orders and BRL 13.4 million in revenue.

| Finding | Number |
|---|---|
| Sales grew fast in 2017, then stopped growing in 2018 | +138% (Jan-Aug 2018 vs Jan-Aug 2017), but flat from January 2018 |
| Late orders get much lower review scores | 4.3 on time, 1.7 when more than 7 days late |
| A few late orders cause many bad reviews | 6.7% of reviewed orders, 37% of 1-star reviews |
| Most customers buy only once | 3% placed two or more orders |
| Revenue depends on a small group of sellers | Top 10% of sellers bring 67% of revenue |

![Revenue by month](images/01_monthly_revenue.png)

![Review score by delay](images/04_delay_and_reviews.png)

## Recommendations

1. Fix delivery first. Start with Rio de Janeiro: it is the second largest state, and 12% of its orders arrive late.
2. Prepare extra delivery capacity before Black Friday. In November 2017, 12% of orders were late.
3. Test a second-purchase offer with a small group of customers.
4. Follow the top sellers every month.

## How it works

1. `sql/01_create_database.sql` creates the database and the raw tables.
2. `python/01_load_raw_data.py` downloads the CSV files and loads them.
3. `sql/02_build_model.sql` cleans the data and builds a star schema.
4. `sql/03_data_quality_checks.sql` compares the result with the raw data.
5. `sql/04_business_analysis.sql` answers ten business questions.
6. `python/02_analysis.ipynb` creates the charts and tests the main finding by state and month.
7. `powerbi/Olist Sales.pbip` is the dashboard, with two pages: sales, and delivery and reviews.

## Run it

You need SQL Server 2017 or later, Python 3.10 or later, ODBC Driver 18 for SQL Server and Power BI Desktop.

**1. Create the database.** Run `sql/01_create_database.sql` in SQL Server Management Studio.

**2. Create a virtual environment.** Open PowerShell in the project folder. You only need to do this once:

```powershell
py -m venv .venv
```

**3. Activate it.** Do this every time you open a new PowerShell window. You will see `(.venv)` at the start of the line:

```powershell
.\.venv\Scripts\Activate.ps1
```

If PowerShell blocks the script, run this command and activate again:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
```

**4. Install the libraries and load the data.** Change the server name if yours is different:

```powershell
python -m pip install -r requirements.txt
$env:OLIST_SQL_SERVER = "localhost\SQLEXPRESS"
python python/01_load_raw_data.py
```

**5. Build the model.** Run the other SQL files in order in SQL Server Management Studio.

**6. Open the dashboard.** Open the Power BI file, set `ServerName` to your server and refresh.

**7. Deactivate the environment** when you finish working with Python, including the notebook:

```powershell
deactivate
```

## Definitions and limits

- **Revenue** is the sum of item prices, without freight. Canceled and unavailable orders are not included.
- **Late** means that the order arrived after the estimated date, by calendar day.
- Months before January 2017 and after August 2018 are not used because they are almost empty.
- The data shows that late orders and low scores go together. It does not prove that delay is the only cause.
- There are no costs in the data, so the analysis covers revenue and not profit.

## Data

Public dataset published by Olist: [olist/work-at-olist-data](https://github.com/olist/work-at-olist-data).
Other public copies have small differences. For example, 67 of the 112,650 items have a different freight value. Freight is not used in the findings.
