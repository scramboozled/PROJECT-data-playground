# Hadoop Docker Setup

---

## 1. System Architecture

* **NameNode (Master):** Manages file metadata and the directory tree.
* **DataNode (Worker):** Physically stores data blocks on the disk.
* **ResourceManager (YARN):** Allocates CPU and RAM for MapReduce jobs.
* **PostgreSQL:**  Used for structured relational data and metadata storage.
* **HDFS (Hadoop Distributed File System):** Spans across your containers.



---

## 2. The "Clean Start" Commands

* **Kill & Wipe everything:**
    ```bash
    docker-compose down -v
    ```
    > **Note:** The `-v` flag is critical; it deletes old or corrupt Cluster IDs.

* **Start the Stack:**
    ```bash
    docker-compose up -d
    ```

* **Check Status:**
    ```bash
    docker ps
    ```
    *Ensure all 5 containers are "Up": `namenode`, `datanode`, `resourcemanager`, `postgres`, and `pgadmin`.*

---

## 3. Working with .txt Files (HDFS)
Hadoop treats `.txt` files as its primary input. Here is the standard data flow:

1.  **Move file from Local Machine to Container:**
    ```bash
    docker cp yourfile.txt namenode:/tmp/
    ```

2.  **Move file from Container to HDFS:**
    ```bash
    docker exec -it namenode hdfs dfs -put /tmp/yourfile.txt /input/
    ```

3.  **List files in HDFS:**
    ```bash
    docker exec -it namenode hdfs dfs -ls /input/
    ```

4.  **Run MapReduce WordCount on .txt:**
    ```bash
    docker exec -it namenode hadoop jar /opt/hadoop/share/hadoop/mapreduce/hadoop-mapreduce-examples-3.3.6.jar wordcount /input /output
    ```

---

## 4. Troubleshooting Guide

| Problem | Cause | The Fix |
| :--- | :--- | :--- |
| **"In Operation: 0"** | Network handshake failure between Brain and Body. | In `docker-compose.yml`, set: `HDFS-SITE.XML_dfs.namenode.datanode.registration.ip-hostname-check=false` |
| **"ValueError: too many values to unpack"** | Typo in environment variables (double `=` or extra space). | Keep YAML variables simple: `KEY=VALUE`. No extra spaces at the end of lines. |
| **"Invalid URI for NameNode address"** | Hadoop looking at local drive (`file:///`) instead of network. | Set `CORE-SITE.XML_fs.defaultFS=hdfs://namenode:9000` in the YAML environment section. |

---

## 5. System Design Tips (For Revision)
* **Splittability:** `.txt` files are ideal because Hadoop can cut them into **128MB blocks** to process in parallel. Standard `.zip` files break this logic as they aren't splittable.
* **Data Locality:** MapReduce moves the **code to the data**. It’s more efficient to send a small `.jar` file over the network than to move a 1TB `.txt` file.
* **Postgres vs. Hadoop:** * **Postgres:** Fast Reads/Writes (OLTP/Transactions).
    * **Hadoop:** Big Batch Processing (OLAP/Analytics).

---

## 6. Access URLs

* **HDFS Web UI:** [http://localhost:9870](http://localhost:9870) — *Monitor storage/health*
* **YARN UI:** [http://localhost:8088](http://localhost:8088) — *Monitor active jobs*
* **pgAdmin:** [http://localhost:16543](http://localhost:16543) — *Manage Postgres*
* **Postgres Port:** `5432` — *For DBeaver/Database connections*