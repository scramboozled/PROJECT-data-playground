# Hadoop Test Scenario & Data Workflow

---

## 1. HDFS File System Commands
Use these commands to manage your data lake directly inside the Docker containers.

### Basic Operations
* **List Files:**
    ```bash
    docker exec -it namenode hdfs dfs -ls /
    ```
* **Create Folder:**
    ```bash
    docker exec -it namenode hdfs dfs -mkdir -p /input
    ```
* **Read File Content:**
    ```bash
    docker exec -it namenode hdfs dfs -cat /output/part-r-00000
    ```

### Deletion Protocols
* **Delete File (Move to Trash):**
    ```bash
    docker exec -it namenode hdfs dfs -rm /input/fruit.txt
    ```
* **Delete Folder (Recursive):**
    ```bash
    docker exec -it namenode hdfs dfs -rm -r /output
    ```
* **Permanent Delete (Skip Trash):**
    ```bash
    docker exec -it namenode hdfs dfs -rm -skipTrash /path
    ```

---

## 2. Data Ingestion Workflow
The process for moving data from your local environment (e.g., Windows D: drive) into the distributed cluster.

1.  **Stage 1: Local to Container**
    ```bash
    docker cp testcase/fruit.txt namenode:/tmp/fruit.txt
    ```
2.  **Stage 2: Container to HDFS**
    ```bash
    docker exec -it namenode hdfs dfs -put /tmp/fruit.txt /input/
    ```
    * **Force Overwrite:** Use `-put -f` if you need to update a file without manual deletion:
        ```bash
        docker exec -it namenode hdfs dfs -put -f /tmp/fruit.txt /input/
        ```

---

## 3. MapReduce Execution
The engine responsible for processing your text files.

* **Run WordCount Example:**
    ```bash
    docker exec -it namenode hadoop jar /opt/hadoop/share/hadoop/mapreduce/hadoop-mapreduce-examples-3.3.6.jar wordcount /input /output
    ```

> [!CAUTION]
> **CRITICAL RULE:** MapReduce will **FAIL** if the `/output` folder already exists. You must delete it (`-rm -r /output`) before every new run.

---

## 4. Data Engineering & Troubleshooting

### Handling "Dirty" Data
If your results show split counts (e.g., `mango: 1` and `"mango": 1`), the issue lies in the **Shuffle and Sort** phase.
* **The Cause:** Punctuation or quotes in the source `.txt` file.
* **The Fix:** **Normalization.** Clean your source files (remove quotes/extra spaces) before uploading to ensure the keys are grouped correctly.



### Docker & Network Stack Health
| Goal | Metric | Fix |
| :--- | :--- | :--- |
| **Cluster Health** | Check [http://localhost:9870](http://localhost:9870) -> Datanodes tab | Goal is **"In Operation: 1"** |
| **Network Link** | If Datanodes show `0` | Set `HDFS-SITE.XML_dfs.namenode.datanode.registration.ip-hostname-check=false` in YAML |
| **System Reset** | Clear "glitchy" states | Run `docker-compose down -v` to wipe corrupted Cluster IDs |

---