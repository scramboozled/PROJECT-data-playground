# Sqoop Installation & Configuration Summary (Docker/Hadoop)

---

## 1. System Access & Preparation
* Accessed the Hadoop Namenode container as root (User ID 0).
* Command: `docker exec -u 0 -it namenode bash`
* Target directory: `/usr/lib/sqoop`

---

## 2. Installation Commands
* Downloaded Sqoop 1.4.7: `wget https://archive.apache.org/dist/sqoop/1.4.7/sqoop-1.4.7.bin__hadoop-2.6.0.tar.gz`
* Extracted and Moved: 
  ```bash
  tar -xvf sqoop-1.4.7.bin__hadoop-2.6.0.tar.gz
  mv sqoop-1.4.7.bin__hadoop-2.6.0 /usr/lib/sqoop
  ```

---

## 3. Driver Setup (PostgreSQL)
* JDBC driver placed in: `/usr/lib/sqoop/lib/`
* Command: `wget https://jdbc.postgresql.org/download/postgresql-42.7.2.jar -P /usr/lib/sqoop/lib/`

---

## 4. Environment Variables & Profile Setup (~/.bashrc)
* **Note:** Minimal Docker images may lack a default profile file.
* **Initial Fix:** `touch ~/.bashrc`
* **Configuration (Append to file):**
  ```bash
  export SQOOP_HOME=/usr/lib/sqoop
  export PATH=$PATH:$SQOOP_HOME/bin
  export HADOOP_COMMON_HOME=/opt/hadoop
  export HADOOP_MAPRED_HOME=/opt/hadoop
  ```
* **Activation:** `source ~/.bashrc` (Must be run to update the current session)

---

## 5. Sqoop Configuration (sqoop-env.sh)
* Template Copy: `cp /usr/lib/sqoop/conf/sqoop-env-template.sh /usr/lib/sqoop/conf/sqoop-env.sh`
* Path Updates: Appended `HADOOP_COMMON_HOME` and `HADOOP_MAPRED_HOME` to `/usr/lib/sqoop/conf/sqoop-env.sh`

---

## 6. Verification
* Command Check: `command -v sqoop` (Confirms PATH recognition)
* Version Check: `sqoop version` (Confirms environment setup and Hadoop connectivity)

---

## 7. Troubleshooting: The ".bashrc" Error
* **Symptom:** `source ~/.bashrc: No such file or directory`
* **Resolution:** The `touch ~/.bashrc` command in Step 4 prevents this. 
* **Persistence:** If the `sqoop` command is "not found" after a container restart, re-run `source ~/.bashrc`.

---

## 8. Operational Commands (Postgres)
* **List Databases:**
  ```bash
  sqoop list-databases \
    --connect jdbc:postgresql://postgres:5432/postgres \
    --username postgres \
    --password <your_password>
  ```
* **Data Import:**
  ```bash
  sqoop import \
    --connect jdbc:postgresql://postgres:5432/your_db \
    --table your_table \
    --target-dir /user/hadoop/output \
    --m 1
  ```

# Setting Up PostgreSQL JDBC for Sqoop

---

## 1. Why is this required?
Sqoop does not come with database-specific drivers. To connect to PostgreSQL, you must manually provide the **Java Database Connectivity (JDBC)** driver so Sqoop can bridge the gap between the Hadoop ecosystem and the Postgres instance.

---

## 2. Download the Driver
Run these commands inside your **Namenode** container. We are using version `42.7.2`, which is stable for Postgres 15.

```bash
# Create the library directory if it doesn't exist
mkdir -p /usr/lib/sqoop/lib

# Download the driver directly into the Sqoop lib folder
wget 'https://jdbc.postgresql.org/download/postgresql-42.7.2.jar' -P /usr/lib/sqoop/lib/
```

---

## 3. Verify the Placement
Sqoop automatically scans the `/lib` folder at runtime. Confirm the file is there:

```bash
ls -l /usr/lib/sqoop/lib/postgresql-42.7.2.jar
```
*Expected Output: A file of approximately 1.1MB should be listed.*

---

## 4. Test the Connection
Now that the "translator" (JDBC) is installed, test if Sqoop can see your databases using your `docker-compose` credentials:

```bash
sqoop list-databases \
  --connect jdbc:postgresql://postgres:5432/studydb \
  --username admin \
  --password password123
```

---

## 5. Troubleshooting Common Errors

| Error Message | Cause | Fix |
| :--- | :--- | :--- |
| `Could not load db driver class` | Driver is missing from `/lib`. | Re-run the `wget` command in Step 2. |
| `No suitable driver found` | The connection string is wrong. | Ensure it starts with `jdbc:postgresql://`. |
| `Authentication failed` | Wrong user/pass. | Use `admin` and `password123` from your Compose file. |
| `Connection refused` | Network issue. | Use the container name `postgres`, not `localhost`. |

---

## 6. Automation (Add to your script)
If you are updating your `install_sqoop.sh` script, ensure this line is included:
```bash
# JDBC Setup Section
echo "Downloading Postgres JDBC Driver..."
wget [https://jdbc.postgresql.org/download/postgresql-42.7.2.jar](https://jdbc.postgresql.org/download/postgresql-42.7.2.jar) -P /usr/lib/sqoop/lib/
```

# Moving and Running the Sqoop Installer in Docker

---

## 1. Move the Script into the Container
From your **local terminal** (inside your project main folder), use `docker cp` to send the script to the Namenode.

```bash
# Syntax: docker cp <local_path> <container_name>:<destination_path>
docker cp install_sqoop.sh namenode:/tmp/install_sqoop.sh
```

---

## 2. Enter the Container as Root
You must enter the container with root privileges (`-u 0`) to ensure the script can create directories in `/usr/lib/`.

```bash
docker exec -u 0 -it namenode bash
```

---

## 3. Run the Installer
Once inside the container, navigate to the `/tmp` folder, make the script executable, and run it.

```bash
# Move to the temp directory
cd /tmp

# Grant execution permissions
chmod +x install_sqoop.sh

# Run the automated installer
./install_sqoop.sh
```

---

## 4. Refresh and Verify
The script updates your `~/.bashrc`. You must source it for the current session to recognize the `sqoop` command.

```bash
# Apply environment changes
source ~/.bashrc

# Verify installation
sqoop version
```

---

## Summary of Commands (Quick Copy)
```bash
# Local Machine
docker cp install_sqoop.sh namenode:/tmp/install_sqoop.sh

# Inside Container
docker exec -u 0 -it namenode bash
cd /tmp && chmod +x install_sqoop.sh && ./install_sqoop.sh
source ~/.bashrc
sqoop version
```

# Sqoop to PostgreSQL Import: Troubleshooting Summary

## 1. The Goal
Import the `students` table from a PostgreSQL database into HDFS using Sqoop within a Dockerized Hadoop environment.

## 2. Final Working Command
This command uses fixed directories for code generation to resolve classpath issues common in Docker.

```bash
# Step 1: Create a permanent directory for Sqoop's generated Java files
mkdir -p /tmp/sqoop_lib

# Step 2: Map this directory to the Hadoop Classpath
export HADOOP_CLASSPATH=$HADOOP_CLASSPATH:/tmp/sqoop_lib

# Step 3: Run the Import
sqoop import \
  --connect jdbc:postgresql://postgres:5432/studydb \
  --username admin \
  --password password123 \
  --table students \
  --target-dir /user/hadoop/students_data \
  --m 1 \
  --delete-target-dir \
  --outdir /tmp/sqoop_lib \
  --bindir /tmp/sqoop_lib \
  -- --schema public
```

---

## 3. Error Log & Solutions

| Error Message | Meaning | Solution |
| :--- | :--- | :--- |
| `java.lang.ClassNotFoundException: Class students not found` | MapReduce cannot find the compiled Java class Sqoop just created. | Use `--bindir` to force a fixed path and add that path to `HADOOP_CLASSPATH`. |
| `Cannot run program "psql": error=2` | The `--direct` flag was used, but the Postgres client is not installed in the container. | Either install `postgresql-client` or remove the `--direct` flag to use standard JDBC. |
| `failed to create symbolic link ... No such file or directory` | Hadoop's LocalJobRunner failed to link internal library jars. | Usually a non-fatal warning; solved by ensuring proper permissions or using the classpath fix above. |

---

## 4. Key Arguments Explained

* **`--connect`**: The JDBC connection string. `postgres` is the hostname of the database container.
* **`--m 1`**: Sets the number of mappers to 1. Ensures the job doesn't fail trying to split workload without a defined split-by column.
* **`--delete-target-dir`**: Automatically cleans up the HDFS destination folder if it already exists.
* **`--outdir`**: Specifies the directory where the generated Java source code should be placed.
* **`--bindir`**: Specifies the directory where the compiled Java class files (.class and .jar) should be placed.
* **`-- --schema public`**: Extra arguments passed directly to the PostgreSQL driver.

---

## 5. Verification
After a successful run, verify the data in HDFS:

```bash
# List the files in the target directory
hdfs dfs -ls /user/hadoop/students_data

# Read the content of the imported data
hdfs dfs -cat /user/hadoop/students_data/part-m-00000
```