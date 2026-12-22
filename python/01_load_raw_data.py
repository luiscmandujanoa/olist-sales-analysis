"""Download the Olist CSV files (only if they are missing) and load them into the raw tables.

Run sql/01_create_database.sql first. Then:
    python python/01_load_raw_data.py --server "localhost\\SQLEXPRESS"
"""
import argparse
import time
import urllib.request
from pathlib import Path

import pandas as pd

from db import connect

DATA = Path(__file__).resolve().parents[1] / "data"
SOURCE = "https://raw.githubusercontent.com/olist/work-at-olist-data/master/datasets/"

FILES = {
    "customers": "olist_customers_dataset.csv",
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "products": "olist_products_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}


def get_file(name):
    path = DATA / name
    if not path.exists():
        print(f"Downloading {name} ...")
        DATA.mkdir(exist_ok=True)
        partial = path.with_suffix(".part")
        urllib.request.urlretrieve(SOURCE + name, partial)
        partial.replace(path)
    return path


def load(connection, table, path):
    # Everything is read as text. SQL does the type conversion later.
    df = pd.read_csv(path, dtype=str, encoding="utf-8-sig")
    rows = df.astype(object).where(df.notna(), None).values.tolist()
    columns = ", ".join(df.columns)
    marks = ", ".join("?" * len(df.columns))

    cursor = connection.cursor()
    cursor.fast_executemany = True
    cursor.execute(f"TRUNCATE TABLE raw.{table}")
    for start in range(0, len(rows), 20_000):
        cursor.executemany(f"INSERT INTO raw.{table} ({columns}) VALUES ({marks})", rows[start:start + 20_000])
    loaded = cursor.execute(f"SELECT COUNT(*) FROM raw.{table}").fetchval()
    if loaded != len(df):
        raise RuntimeError(f"raw.{table}: the file has {len(df)} rows but {loaded} were loaded")
    connection.commit()
    return loaded


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--server", help=r"SQL Server name, for example localhost\SQLEXPRESS")
    args = parser.parse_args()

    connection = connect(args.server)
    for table, name in FILES.items():
        start = time.time()
        rows = load(connection, table, get_file(name))
        print(f"raw.{table:<21} {rows:>8,} rows  {time.time() - start:5.1f} s")
    connection.close()
    print("Done. Next: run sql/02_build_model.sql")


if __name__ == "__main__":
    main()
