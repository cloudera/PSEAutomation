#!/usr/bin/env python3
"""Run Spark TPC-DS queries against Parquet tables already loaded by Impala.

Registers each TPC-DS table as a temp view by reading the Parquet files under
the Hive warehouse (managed, then external). No datagen and no query-executor
JAR. Spark query30.sql selects c_last_review_date; the Impala Parquet schema
stores that value as c_last_review_date_sk, so the customer view aliases it.
"""

import argparse
import csv
import os
import re
import time

from pyspark.sql import SparkSession

TPCDS_TABLES = [
    "call_center", "catalog_page", "catalog_returns", "catalog_sales",
    "customer", "customer_address", "customer_demographics", "date_dim",
    "household_demographics", "income_band", "inventory", "item",
    "promotion", "reason", "ship_mode", "store", "store_returns",
    "store_sales", "time_dim", "warehouse", "web_page", "web_returns",
    "web_sales", "web_site",
]

DEFAULT_WAREHOUSE_BASES = [
    "/warehouse/tablespace/managed/hive",
    "/warehouse/tablespace/external/hive",
]


def natural_key(name):
    return [int(part) if part.isdigit() else part.lower() for part in re.split(r"(\d+)", name)]


def clean_sql(raw_sql):
    lines = [line for line in raw_sql.splitlines() if not line.strip().startswith("--")]
    return [stmt.strip() for stmt in "\n".join(lines).split(";") if stmt.strip()]


def find_parq_files(spark, namenode, db_name, table, warehouse_bases):
    jvm = spark._jvm
    conf = spark._jsc.hadoopConfiguration()
    fs = jvm.org.apache.hadoop.fs.FileSystem.get(conf)
    db_dir = "{0}.db".format(db_name.lower())
    nn = namenode.rstrip("/")

    for base in warehouse_bases:
        base_str = "{0}{1}/{2}/{3}".format(nn, base.rstrip("/"), db_dir, table)
        base_path = jvm.org.apache.hadoop.fs.Path(base_str)
        if not fs.exists(base_path):
            continue
        parq_files = []
        listing = fs.listFiles(base_path, True)
        while listing.hasNext():
            status = listing.next()
            path = status.getPath().toString()
            if status.getLen() > 0 and (path.endswith(".parq") or path.endswith(".parquet")):
                parq_files.append(path)
        if parq_files:
            return base_str, parq_files

    raise FileNotFoundError(
        "No non-empty .parq/.parquet files for {0}.{1} under {2}".format(db_name, table, warehouse_bases)
    )


def register_tables(spark, namenode, db_name, warehouse_bases):
    for table in TPCDS_TABLES:
        base_str, parq_files = find_parq_files(spark, namenode, db_name, table, warehouse_bases)
        frame = spark.read.option("basePath", base_str).parquet(*parq_files)
        if (
            table == "customer"
            and "c_last_review_date_sk" in frame.columns
            and "c_last_review_date" not in frame.columns
        ):
            frame = frame.withColumn("c_last_review_date", frame["c_last_review_date_sk"])
        frame.createOrReplaceTempView(table)
        print("  [OK] {0:<24} -> {1} files from {2}".format(table, len(parq_files), base_str), flush=True)
    print("Registered all {0} Parquet views for {1}".format(len(TPCDS_TABLES), db_name), flush=True)


def query_files(query_dir, queries):
    names = sorted(
        [name for name in os.listdir(query_dir) if name.startswith("query") and name.endswith(".sql")],
        key=natural_key,
    )
    if not queries:
        return names
    wanted = set()
    for item in queries.split(","):
        item = item.strip()
        if not item:
            continue
        wanted.add(item if item.endswith(".sql") else "{0}.sql".format(item))
    return [name for name in names if name in wanted]


def main():
    parser = argparse.ArgumentParser(description="Spark TPC-DS against existing Impala Parquet tables")
    parser.add_argument("--namenode", required=True, help="HDFS URI, e.g. hdfs://nn.example.com:8020")
    parser.add_argument("--db", required=True, help="Database name, e.g. cdp_impala_tpcds_parquet_scale_500")
    parser.add_argument("--query-dir", required=True, help="Directory containing query*.sql files")
    parser.add_argument("--out-csv", required=True, help="Output CSV path on the driver (client deploy mode)")
    parser.add_argument("--queries", default="", help="Optional comma-separated subset, e.g. query32,query79,query90")
    parser.add_argument(
        "--warehouse-base",
        action="append",
        default=None,
        help="Warehouse directory under the namenode. Repeat to search more than one. "
             "Default: CDP managed Hive warehouse, then external.",
    )
    args = parser.parse_args()
    warehouse_bases = args.warehouse_base or list(DEFAULT_WAREHOUSE_BASES)

    spark = SparkSession.builder.appName("Spark TPCDS {0}".format(args.db)).getOrCreate()
    spark.sparkContext.setLogLevel("WARN")

    register_tables(spark, args.namenode, args.db, warehouse_bases)

    out_dir = os.path.dirname(os.path.abspath(args.out_csv))
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)

    with open(args.out_csv, "w", newline="") as csvfile:
        writer = csv.writer(csvfile)
        writer.writerow(["query_id", "query_file", "secs_elapsed", "status", "rows_returned", "error"])

        for fname in query_files(args.query_dir, args.queries):
            label = fname.replace(".sql", "").replace("query", "")
            path = os.path.join(args.query_dir, fname)
            with open(path, "r") as handle:
                statements = clean_sql(handle.read())

            started = time.perf_counter()
            try:
                total_rows = 0
                for statement in statements:
                    total_rows = len(spark.sql(statement).collect())
                elapsed = time.perf_counter() - started
                writer.writerow([label, fname, "{0:.6f}".format(elapsed), "SUCCESS", total_rows, ""])
                csvfile.flush()
                print("[PASS] {0:<14} | {1:8.2f}s | rows={2}".format(fname, elapsed, total_rows), flush=True)
            except Exception as exc:
                elapsed = time.perf_counter() - started
                err_msg = " ".join(str(exc).split())[:300]
                writer.writerow([label, fname, "", "FAILURE", 0, err_msg])
                csvfile.flush()
                print("[FAIL] {0:<14} | {1:8.2f}s | {2}".format(fname, elapsed, err_msg), flush=True)

    spark.stop()


if __name__ == "__main__":
    main()
