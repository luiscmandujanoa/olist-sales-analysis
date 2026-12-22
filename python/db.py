"""Connection to SQL Server, shared by the loader and the notebook.

Default: Windows login on the server set in OLIST_SQL_SERVER (or localhost).
To use a SQL login, set OLIST_SQL_USER and OLIST_SQL_PASSWORD. Never write a password in this file.
"""
import os

import pyodbc

DATABASE = "OlistPortfolio"


def connect(server=None, database=DATABASE):
    server = server or os.getenv("OLIST_SQL_SERVER", "localhost")
    drivers = [d for d in pyodbc.drivers() if d.startswith("ODBC Driver") and "SQL Server" in d]
    if not drivers:
        raise RuntimeError("Install 'ODBC Driver 18 for SQL Server' from the Microsoft website.")
    driver = max(drivers, key=lambda name: int(name.split()[2]))

    user = os.getenv("OLIST_SQL_USER")
    if user:
        login = f"UID={user};PWD={{{os.environ['OLIST_SQL_PASSWORD'].replace('}', '}}')}}}"
    else:
        login = "Trusted_Connection=yes"
    # TrustServerCertificate is fine for a local server. Do not use it for a remote one.
    return pyodbc.connect(
        f"DRIVER={{{driver}}};SERVER={server};DATABASE={database};{login};"
        "Encrypt=yes;TrustServerCertificate=yes"
    )
