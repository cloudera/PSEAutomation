#!/bin/bash
# Run Spark TPC-DS on Parquet tables already created by the Impala load
# (database cdp_impala_tpcds_parquet_scale_<SCALE>). Does not generate data
# and does not use spark-tpcds-datagen or spark-query-executor.
#
# Usage: ./spark_query_runner.sh <SCALE> [RUNS] [QUERIES]
#   SCALE    integer scale factor of the existing Impala Parquet database
#   RUNS     space-separated run numbers (default: "1 2 3")
#   QUERIES  optional comma-separated subset, e.g. query32,query79,query90
#
# Examples:
#   ./spark_query_runner.sh 5000 "1 2 3"
#   ./spark_query_runner.sh 500 1 "query32,query79,query90"
#
# Override any of the variables below from the environment before launching.

set -euo pipefail

SCALE="${1:?Usage: $0 <SCALE> [RUNS] [QUERIES]}"
RUNS="${2:-1 2 3}"
QUERIES="${3:-}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../automation/lib/cluster_env.sh
source "${SCRIPT_DIR}/../automation/lib/cluster_env.sh"
tpcds_source_config "${SCRIPT_DIR}" || exit 1

# --- from automation/cluster.env; an exported value wins ---
NAMENODE_HOST="${NAMENODE_HOST:-}"
NAMENODE_PORT="${NAMENODE_PORT:-8020}"
if [[ -z "$NAMENODE_HOST" ]]; then
  echo "Set NAMENODE_HOST in automation/cluster.env" >&2
  exit 1
fi
FS_URI="hdfs://${NAMENODE_HOST}:${NAMENODE_PORT}"

DB_NAME="${DB_NAME:-cdp_impala_tpcds_parquet_scale_${SCALE}}"
QUERY_DIR="${QUERY_DIR:-${SCRIPT_DIR}/queries}"
OUT_DIR="${OUT_DIR:-/tmp/spark_tpcds_results}"

# Defaults are the pool from a 4-worker cluster, 64 vCPU and 512 GB RAM
# per worker (40 executors = 10 per node x 4 cores). Size these from your
# workers before a run on different hardware; see spark-tpcds.adoc.
NUM_EXECUTORS="${NUM_EXECUTORS:-40}"
EXECUTOR_CORES="${EXECUTOR_CORES:-4}"
EXECUTOR_MEMORY="${EXECUTOR_MEMORY:-16G}"
DRIVER_MEMORY="${DRIVER_MEMORY:-8G}"
DRIVER_OVERHEAD="${DRIVER_OVERHEAD:-2G}"

# SF >= 5000 joins need more executor overhead and more shuffle partitions.
if [[ "$SCALE" -ge 5000 ]]; then
  EXEC_OVERHEAD="${EXEC_OVERHEAD:-6G}"
  SHUFFLE_PARTS="${SHUFFLE_PARTS:-800}"
else
  EXEC_OVERHEAD="${EXEC_OVERHEAD:-4G}"
  SHUFFLE_PARTS="${SHUFFLE_PARTS:-200}"
fi

export KRB5CCNAME="${KRB5CCNAME:-/tmp/krb5cc_hive}"
mkdir -p "$OUT_DIR"

if [[ -z "${HIVE_KT:-}" ]]; then
  HIVE_KT=$(ls /var/run/cloudera-scm-agent/process/*HIVESERVER2*/hive.keytab 2>/dev/null | head -n 1 || true)
fi
if [[ -z "${HIVE_KT:-}" || ! -r "$HIVE_KT" ]]; then
  echo "Set HIVE_KT to a readable hive keytab." >&2
  exit 1
fi
if [[ -z "${HIVE_PRINC:-}" ]]; then
  HIVE_PRINC=$(klist -kt "$HIVE_KT" | awk '/hive\// {print $NF; exit}')
fi
if [[ -z "${HIVE_PRINC:-}" ]]; then
  echo "Set HIVE_PRINC; no hive/ principal found in $HIVE_KT" >&2
  exit 1
fi

EXTRA=()
if [[ -n "$QUERIES" ]]; then
  EXTRA+=(--queries "$QUERIES")
fi

for RUN in $RUNS; do
  # Long runs outlive a single ticket. Renew before each iteration.
  kinit -kt "$HIVE_KT" "$HIVE_PRINC"
  echo "=================================================================="
  echo "=== Starting Spark TPC-DS SF${SCALE} Run ${RUN} at $(date) ==="
  echo "=== Database: ${DB_NAME} | Overhead: ${EXEC_OVERHEAD} | Shuffle: ${SHUFFLE_PARTS} ==="
  echo "=================================================================="

  # Client mode: the driver writes the CSV on this node.
  spark3-submit \
    --master yarn \
    --deploy-mode client \
    --name "Spark_TPCDS_SF${SCALE}_Run${RUN}" \
    --num-executors "$NUM_EXECUTORS" \
    --executor-cores "$EXECUTOR_CORES" \
    --executor-memory "$EXECUTOR_MEMORY" \
    --driver-memory "$DRIVER_MEMORY" \
    --conf spark.dynamicAllocation.enabled=false \
    --conf spark.driver.memoryOverhead="$DRIVER_OVERHEAD" \
    --conf spark.executor.memoryOverhead="$EXEC_OVERHEAD" \
    --conf spark.memory.fraction=0.6 \
    --conf spark.sql.shuffle.partitions="$SHUFFLE_PARTS" \
    --conf spark.shuffle.compress=true \
    --conf spark.shuffle.spill.compress=true \
    --conf spark.sql.adaptive.enabled=true \
    --conf spark.sql.adaptive.coalescePartitions.enabled=true \
    --conf spark.sql.optimizer.dynamicPartitionPruning.enabled=true \
    --conf spark.sql.autoBroadcastJoinThreshold=33554432 \
    --conf spark.kerberos.access.hadoopFileSystems="${FS_URI}/" \
    "${SCRIPT_DIR}/run_spark_tpcds.py" \
    --namenode "$FS_URI" \
    --db "$DB_NAME" \
    --query-dir "$QUERY_DIR" \
    --out-csv "${OUT_DIR}/spark_sf${SCALE}_run${RUN}.csv" \
    ${EXTRA[@]+"${EXTRA[@]}"}

  echo "=== Completed Spark TPC-DS SF${SCALE} Run ${RUN} at $(date) ==="
  echo "=== CSV: ${OUT_DIR}/spark_sf${SCALE}_run${RUN}.csv ==="
done
