#!/bin/bash

# --- 1. Define Paths and Versions ---
SQOOP_VERSION="1.4.7"
HADOOP_VERSION="2.6.0"
SQOOP_DIR="/usr/lib/sqoop"
JDBC_URL="https://jdbc.postgresql.org/download/postgresql-42.7.2.jar"

echo "Starting Sqoop $SQOOP_VERSION Installation..."

# --- 2. Download and Extract Sqoop ---
cd /tmp
wget https://archive.apache.org/dist/sqoop/$SQOOP_VERSION/sqoop-$SQOOP_VERSION.bin__hadoop-$HADOOP_VERSION.tar.gz

tar -xvf sqoop-$SQOOP_VERSION.bin__hadoop-$HADOOP_VERSION.tar.gz
mv sqoop-$SQOOP_VERSION.bin__hadoop-$HADOOP_VERSION $SQOOP_DIR

# --- 3. Install JDBC Driver ---
wget $JDBC_URL -P $SQOOP_DIR/lib/

# --- 4. Configure Environment Variables (~/.bashrc) ---
# We use grep to check if variables already exist to avoid duplicates
if ! grep -q "SQOOP_HOME" ~/.bashrc; then
    cat <<EOF >> ~/.bashrc

# Sqoop Configuration
export SQOOP_HOME=$SQOOP_DIR
export PATH=\$PATH:\$SQOOP_HOME/bin
export HADOOP_COMMON_HOME=/opt/hadoop
export HADOOP_MAPRED_HOME=/opt/hadoop
EOF
fi

# --- 5. Finalize Sqoop Environment File ---
cp $SQOOP_DIR/conf/sqoop-env-template.sh $SQOOP_DIR/conf/sqoop-env.sh
echo "export HADOOP_COMMON_HOME=/opt/hadoop" >> $SQOOP_DIR/conf/sqoop-env.sh
echo "export HADOOP_MAPRED_HOME=/opt/hadoop" >> $SQOOP_DIR/conf/sqoop-env.sh

# --- 6. Cleanup and Instructions ---
rm /tmp/sqoop-$SQOOP_VERSION.bin__hadoop-$HADOOP_VERSION.tar.gz

echo "--------------------------------------------------"
echo "Installation complete!"
echo "Please run: source ~/.bashrc"
echo "Then test with: sqoop version"
echo "--------------------------------------------------"