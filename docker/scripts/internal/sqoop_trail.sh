#!/bin/bash
# ==============================================================================
# PROJECT     : Data Playground
# FILE NAME   : import_students.sh
# CREATED BY  : Aadhawan Maadheshwaran
# CREATED TIME: 2026-04-12
# VERSION     : 0.1.0
# DESCRIPTION : Sqoop import — postgres:studydb.students → HDFS (CSV)
# USAGE       : docker exec -it namenode bash /opt/scripts/import_students.sh
# ==============================================================================

set -e

# ── Colours ──────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m';   CYAN='\033[0;36m'; NC='\033[0m'
info()    { echo -e "${CYAN}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[ OK ]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERR ]${NC}  $*"; exit 1; }

# ── Config ────────────────────────────────────────────────────────────────────
PG_HOST="postgres"                    
PG_PORT="5432"
PG_DB="studydb"
PG_USER="${POSTGRES_USER:-admin}"
PG_PASSWORD="${POSTGRES_PASSWORD:-admin}"

TABLE="students"
HDFS_TARGET_DIR="/user/hadoop/imports/${TABLE}"
MAPPERS=1                 
FIELDS_TERMINATED_BY=","
LINES_TERMINATED_BY="\n"

# ── Pre-flight checks ─────────────────────────────────────────────────────────
info "================================================"
info "  Sqoop Import: ${PG_DB}.${TABLE} → HDFS"
info "================================================"
echo ""

command -v sqoop >/dev/null 2>&1 || error "sqoop not on PATH. Run: source ~/.bashrc"

info "Checking Postgres reachability [${PG_HOST}:${PG_PORT}]..."
nc -z -w5 "${PG_HOST}" "${PG_PORT}" 2>/dev/null \
    && success "Postgres is reachable." \
    || error "Cannot reach ${PG_HOST}:${PG_PORT} — is the postgres service running?"

info "Checking HDFS is up [namenode:9000]..."
hdfs dfs -ls / >/dev/null 2>&1 \
    && success "HDFS is accessible." \
    || error "HDFS not accessible — is the namenode healthy?"

# ── Drop existing HDFS target dir (Sqoop refuses to overwrite) ────────────────
if hdfs dfs -test -d "${HDFS_TARGET_DIR}" 2>/dev/null; then
    warn "Target dir already exists: ${HDFS_TARGET_DIR}"
    warn "Deleting it before re-import..."
    hdfs dfs -rm -r "${HDFS_TARGET_DIR}"
    success "Deleted."
fi

echo ""
info "Starting Sqoop import..."
echo ""

# ── Sqoop import ──────────────────────────────────────────────────────────────
sqoop import                                                    \
    --connect "jdbc:postgresql://${PG_HOST}:${PG_PORT}/${PG_DB}" \
    --username "${PG_USER}"                                     \
    --password "${PG_PASSWORD}"                                 \
    --table "${TABLE}"                                          \
    --target-dir "${HDFS_TARGET_DIR}"                           \
    --num-mappers ${MAPPERS}                                    \
    --fields-terminated-by "${FIELDS_TERMINATED_BY}"           \
    --lines-terminated-by "${LINES_TERMINATED_BY}"             \
    --null-string '\\N'                                        \
    --null-non-string '\\N'                                    \
    --relaxed-isolation                                         \
    2>&1

# ── Verify output ─────────────────────────────────────────────────────────────
echo ""
info "Verifying HDFS output..."
if hdfs dfs -test -d "${HDFS_TARGET_DIR}"; then
    success "Data landed at: ${HDFS_TARGET_DIR}"
    echo ""
    info "Files:"
    hdfs dfs -ls "${HDFS_TARGET_DIR}"
    echo ""
    info "Row count:"
    hdfs dfs -cat "${HDFS_TARGET_DIR}/part-m-00000" | wc -l
    echo ""
    info "First 5 rows:"
    hdfs dfs -cat "${HDFS_TARGET_DIR}/part-m-00000" | head -5
else
    error "Import failed — target dir not found in HDFS."
fi

echo ""
success "================================================"
success "  Import complete!"
success "  HDFS path : ${HDFS_TARGET_DIR}"
success "  Format    : CSV (fields separated by ',')"
success "================================================"
echo ""