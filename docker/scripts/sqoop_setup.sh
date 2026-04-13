#!/bin/bash
# ==============================================================================
# PROJECT     : Data Playground
# FILE NAME   : sqoop_setup.sh
# CREATED BY  : Aadhawan Maadheshwaran
# CREATED TIME: 2026-04-12
# VERSION     : 0.2.0
# STACK       : apache/hadoop:3.3.6  +  postgres:15-alpine
# USAGE       : docker-compose --profile init up
# ==============================================================================

set -e

# ── Colours ───────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m';   CYAN='\033[0;36m'; NC='\033[0m'
info()    { echo -e "${CYAN}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[ OK ]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERR ]${NC}  $*"; exit 1; }

# ── Config ────────────────────────────────────────────────────────────────────
SQOOP_VERSION="1.4.7"
SQOOP_BUNDLE="sqoop-${SQOOP_VERSION}.bin__hadoop-2.6.0"
SQOOP_TARBALL="${SQOOP_BUNDLE}.tar.gz"
SQOOP_URL="https://archive.apache.org/dist/sqoop/${SQOOP_VERSION}/${SQOOP_TARBALL}"

INSTALL_DIR="/opt/sqoop"
SQOOP_HOME="${INSTALL_DIR}/${SQOOP_BUNDLE}"
SENTINEL="${INSTALL_DIR}/.sqoop_installed"

# JDK — needed by Sqoop to compile the ORM class at import time.
# apache/hadoop:3.3.6 ships JRE only; we download Temurin JDK 8 via curl.
# IMPORTANT: installed inside INSTALL_DIR (/opt/sqoop/jdk8) which is on the
# shared sqoop_home volume — so namenode/datanode see it at the same path.
JDK_VERSION="8u482-b08"
JDK_DIR="jdk8u482-b08"
JDK_TARBALL="OpenJDK8U-jdk_x64_linux_hotspot_8u482b08.tar.gz"
JDK_URL="https://github.com/adoptium/temurin8-binaries/releases/download/jdk${JDK_VERSION}/${JDK_TARBALL}"
JDK_HOME="${INSTALL_DIR}/jdk8"          # lives on sqoop_home volume

# PostgreSQL JDBC
PG_JDBC_VERSION="42.7.3"
PG_JAR="postgresql-${PG_JDBC_VERSION}.jar"
PG_JAR_URL="https://jdbc.postgresql.org/download/${PG_JAR}"

# commons-lang — required by Sqoop 1.4.7, not bundled
COMMONS_LANG_JAR="commons-lang-2.6.jar"
COMMONS_LANG_URL="https://repo1.maven.org/maven2/commons-lang/commons-lang/2.6/${COMMONS_LANG_JAR}"

POSTGRES_HOST="postgres"
POSTGRES_PORT="5432"
HADOOP_HOME="${HADOOP_HOME:-/opt/hadoop}"

# Sqoop codegen dir — generated ORM class must be on HADOOP_CLASSPATH at runtime
SQOOP_CODEGEN_DIR="/opt/sqoop/codegen"

# ── Guard ─────────────────────────────────────────────────────────────────────
ALREADY_INSTALLED=false
if [ -f "${SENTINEL}" ]; then
    warn "Sentinel found — Sqoop already installed. Running checker only."
    echo ""
    ALREADY_INSTALLED=true
fi

# ════════════════════════════════════════════════════════════════════════════════
#  INSTALL
# ════════════════════════════════════════════════════════════════════════════════
if [ "$ALREADY_INSTALLED" = false ]; then

    echo ""
    info "╔══════════════════════════════════════════╗"
    info "║  Sqoop ${SQOOP_VERSION} Installer                  ║"
    info "║  Stack: apache/hadoop:3.3.6 + Postgres  ║"
    info "╚══════════════════════════════════════════╝"
    echo ""

    # ── 1. Prerequisites ──────────────────────────────────────────────────────
    info "Checking prerequisites..."
    command -v java >/dev/null 2>&1 || error "Java not found."
    command -v hdfs >/dev/null 2>&1 || error "hdfs not found."
    [ -d "$HADOOP_HOME" ]           || error "HADOOP_HOME '${HADOOP_HOME}' does not exist."
    success "Java + Hadoop present. HADOOP_HOME=${HADOOP_HOME}"

    # Use curl (already in this image); fall back to wget
    if command -v curl >/dev/null 2>&1; then
        dl() { curl -fSL --progress-bar "$1" -o "$2"; }
        success "Downloader: curl"
    else
        dl() { wget -q "$1" -O "$2"; }
        warn "Downloader: BusyBox wget"
    fi

    mkdir -p "${INSTALL_DIR}" /tmp/sqoop_dl
    cd /tmp/sqoop_dl

    # ── 2. JDK (Temurin 8) ────────────────────────────────────────────────────
    # apache/hadoop:3.3.6 ships JRE only — Sqoop needs javac to compile the
    # ORM stub class for each table at import time. CentOS 7 yum mirrors are
    # dead (EOL), so we download a prebuilt JDK tarball directly.
    info "Downloading Temurin JDK 8 (needed for Sqoop ORM compilation)..."
    if [ ! -d "${JDK_HOME}" ]; then
        dl "${JDK_URL}" "/tmp/sqoop_dl/${JDK_TARBALL}" \
            || error "JDK download failed."
        tar -xzf "/tmp/sqoop_dl/${JDK_TARBALL}" -C "${INSTALL_DIR}/"
        mv "${INSTALL_DIR}/${JDK_DIR}" "${JDK_HOME}"
        success "JDK installed -> ${JDK_HOME}"
    else
        warn "JDK already at ${JDK_HOME} — skipping."
    fi
    export JAVA_HOME="${JDK_HOME}"
    export PATH="${JAVA_HOME}/bin:${PATH}"
    javac -version 2>&1 | grep -q "javac" && success "javac confirmed." \
        || error "javac not working after JDK install."

    # ── 3. Sqoop tarball ──────────────────────────────────────────────────────
    info "Downloading Sqoop ${SQOOP_VERSION}..."
    if [ ! -f "/tmp/sqoop_dl/${SQOOP_TARBALL}" ]; then
        dl "${SQOOP_URL}" "/tmp/sqoop_dl/${SQOOP_TARBALL}" \
            || error "Sqoop download failed."
    else
        warn "Tarball already in /tmp/sqoop_dl — skipping."
    fi
    tar -xzf "/tmp/sqoop_dl/${SQOOP_TARBALL}" -C "${INSTALL_DIR}" \
        || error "Extraction failed."
    success "Extracted -> ${SQOOP_HOME}"

    # ── 4. PostgreSQL JDBC driver ──────────────────────────────────────────────
    info "Downloading PostgreSQL JDBC ${PG_JDBC_VERSION}..."
    if dl "${PG_JAR_URL}" "/tmp/sqoop_dl/${PG_JAR}"; then
        cp "/tmp/sqoop_dl/${PG_JAR}" "${SQOOP_HOME}/lib/"
        success "PostgreSQL JDBC -> ${SQOOP_HOME}/lib/${PG_JAR}"
    else
        warn "JDBC download failed — add manually if needed."
    fi

    # ── 5. commons-lang (missing from Sqoop 1.4.7 bundle) ────────────────────
    # Without this: NoClassDefFoundError: org/apache/commons/lang/StringUtils
    info "Downloading commons-lang 2.6..."
    if dl "${COMMONS_LANG_URL}" "/tmp/sqoop_dl/${COMMONS_LANG_JAR}"; then
        cp "/tmp/sqoop_dl/${COMMONS_LANG_JAR}" "${SQOOP_HOME}/lib/"
        success "commons-lang -> ${SQOOP_HOME}/lib/${COMMONS_LANG_JAR}"
    else
        warn "commons-lang download failed."
    fi

    # ── 6. Stub dirs (on shared volume — visible in namenode/datanode) ─────────
    # Sqoop checks these dirs exist before startup — if missing it prints warnings.
    # Must be inside /opt/sqoop (the shared volume) so namenode sees them too.
    mkdir -p "${INSTALL_DIR}/stubs/hbase" \
             "${INSTALL_DIR}/stubs/hive"  \
             "${INSTALL_DIR}/stubs/zookeeper/conf" \
             "${SQOOP_HOME}/hcatalog" \
             "${SQOOP_HOME}/accumulo"
    success "Stub dirs created on volume."

    # ── 7. Codegen dir ────────────────────────────────────────────────────────
    # Sqoop compiles a Java ORM class per table at import time.
    # --outdir and --bindir must point to the same dir, and that dir must be on
    # HADOOP_CLASSPATH so the map task can load the class at runtime.
    # Also needs local staging dirs for MapReduce.
    mkdir -p "${SQOOP_CODEGEN_DIR}"
    chmod 777 "${SQOOP_CODEGEN_DIR}"
    mkdir -p /tmp/hadoop/mapred/staging
    mkdir -p /tmp/hadoop-hadoop/mapred/local
    chmod 777 /tmp/hadoop/mapred/staging
    chmod 777 /tmp/hadoop-hadoop/mapred/local
    success "Codegen dir -> ${SQOOP_CODEGEN_DIR}"
    success "MapReduce staging dirs created."

    # ── 8. sqoop-env.sh ───────────────────────────────────────────────────────
    info "Writing sqoop-env.sh..."
    cp "${SQOOP_HOME}/conf/sqoop-env-template.sh" "${SQOOP_HOME}/conf/sqoop-env.sh"
    cat >> "${SQOOP_HOME}/conf/sqoop-env.sh" <<ENVEOF

# ── Auto-configured by sqoop_setup.sh ────────────────────────────────────────
# JAVA_HOME points to JDK on the shared volume — only applied when sqoop runs,
# NOT at container startup (avoids crashing namenode before volume is mounted).
export JAVA_HOME=${JDK_HOME}
export PATH=${JDK_HOME}/bin:\$PATH
export HADOOP_HOME=${HADOOP_HOME}
export HADOOP_COMMON_HOME=${HADOOP_HOME}
export HADOOP_MAPRED_HOME=${HADOOP_HOME}
export HADOOP_CONF_DIR=${HADOOP_HOME}/etc/hadoop
export SQOOP_HOME=${SQOOP_HOME}

# Stub dirs on shared sqoop_home volume — silences startup warnings
export HBASE_HOME=${INSTALL_DIR}/stubs/hbase
export HIVE_HOME=${INSTALL_DIR}/stubs/hive
export ZOOKEEPER_HOME=${INSTALL_DIR}/stubs/zookeeper
export ZOOCFGDIR=${INSTALL_DIR}/stubs/zookeeper/conf
export HCAT_HOME=${SQOOP_HOME}/hcatalog
export ACCUMULO_HOME=${SQOOP_HOME}/accumulo

# Codegen dir must be on HADOOP_CLASSPATH so map tasks find the ORM class
export HADOOP_CLASSPATH=${SQOOP_CODEGEN_DIR}
ENVEOF
    success "sqoop-env.sh configured."

    # ── 9. Sentinel + cleanup ──────────────────────────────────────────────────
    touch "${SENTINEL}"
    rm -rf /tmp/sqoop_dl
    info "Sentinel written. Cleaned up /tmp/sqoop_dl."

    echo ""
    success "╔══════════════════════════════════════════╗"
    success "║  Installation complete!                  ║"
    success "╚══════════════════════════════════════════╝"
    echo ""

fi  # end install block


# ════════════════════════════════════════════════════════════════════════════════
#  CHECKER
# ════════════════════════════════════════════════════════════════════════════════
echo ""
info "╔══════════════════════════════════════════╗"
info "║  Sqoop Environment Checker               ║"
info "╚══════════════════════════════════════════╝"
echo ""

PASS=0; FAIL=0
chk() {
    local label="$1"; local cmd="$2"
    if eval "$cmd" >/dev/null 2>&1; then
        success "$label"; PASS=$((PASS+1))
    else
        warn    "MISSING — $label"; FAIL=$((FAIL+1))
    fi
}

chk "SQOOP_HOME dir exists          [${SQOOP_HOME}]"         "[ -d '${SQOOP_HOME}' ]"
chk "sqoop binary present"                                    "[ -f '${SQOOP_HOME}/bin/sqoop' ]"
chk "sqoop-env.sh configured"                                 "[ -f '${SQOOP_HOME}/conf/sqoop-env.sh' ]"
chk "PostgreSQL JDBC jar present"                             "[ -f '${SQOOP_HOME}/lib/${PG_JAR}' ]"
chk "commons-lang jar present"                                "[ -f '${SQOOP_HOME}/lib/${COMMONS_LANG_JAR}' ]"
chk "JDK present                    [${JDK_HOME}]"           "[ -f '${JDK_HOME}/bin/javac' ]"
chk "javac executable"                                        "${INSTALL_DIR}/jdk8/bin/javac -version"
chk "Codegen dir exists             [${SQOOP_CODEGEN_DIR}]"  "[ -d '${SQOOP_CODEGEN_DIR}' ]"
chk "HADOOP_HOME set                [${HADOOP_HOME}]"        "[ -n '${HADOOP_HOME}' ]"
chk "hadoop-common jar present"                               "ls '${HADOOP_HOME}'/share/hadoop/common/hadoop-common-*.jar"
chk "Sentinel present               [${SENTINEL}]"           "[ -f '${SENTINEL}' ]"

echo ""
echo -e "${CYAN}──────────────────────────────────────────${NC}"
echo -e "  Checks passed  : ${GREEN}${PASS}${NC}"
echo -e "  Warnings/Issues: ${YELLOW}${FAIL}${NC}"
echo -e "${CYAN}──────────────────────────────────────────${NC}"

if [ "$FAIL" -eq 0 ]; then
    success "All checks passed. Sqoop is ready!"
else
    warn "${FAIL} issue(s) found."
fi

echo ""
exit 0