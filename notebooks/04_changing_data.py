# Databricks notebook source
# MAGIC %md
# MAGIC # Changing data: mistakes 8 and 9
# MAGIC 100 single-row updates against one update, then a MERGE with two source rows for one key.

# COMMAND ----------

SCHEMA = "workspace.sql_anti_patterns"
spark.sql(f"USE {SCHEMA}")

def commits(table):
    return spark.sql(f"DESCRIBE HISTORY {table}").count()

# COMMAND ----------

# MAGIC %md
# MAGIC ## Mistake 8: 100 UPDATE statements in a loop

# COMMAND ----------

def fresh(name):
    spark.sql(f"CREATE OR REPLACE TABLE {name} AS SELECT id + 1 AS customer_id, 0 AS score FROM range(100)")

fresh("scores_loop")
base_loop = commits("scores_loop")

def loop():
    for i in range(1, 101):
        spark.sql(f"UPDATE scores_loop SET score = customer_id * 2 WHERE customer_id = {i}")

loop()
print("commits added:", commits("scores_loop") - base_loop)
print(spark.sql("SELECT count(*), sum(score) FROM scores_loop").collect()[0])

# COMMAND ----------

# MAGIC %md
# MAGIC Better: one UPDATE for the whole set

# COMMAND ----------

fresh("scores_set")
base_set = commits("scores_set")
spark.sql("UPDATE scores_set SET score = customer_id * 2")
print("commits added:", commits("scores_set") - base_set)
print(spark.sql("SELECT count(*), sum(score) FROM scores_set").collect()[0])

# COMMAND ----------

# MAGIC %md
# MAGIC Better: one MERGE when the new values come from another set

# COMMAND ----------

fresh("scores_merge")
base_merge = commits("scores_merge")
spark.sql(
    "MERGE INTO scores_merge t USING (SELECT customer_id, customer_id * 2 AS score FROM scores_merge) s ON t.customer_id = s.customer_id WHEN MATCHED THEN UPDATE SET t.score = s.score")
print("commits added:", commits("scores_merge") - base_merge)
print(spark.sql("SELECT count(*), sum(score) FROM scores_merge").collect()[0])

# COMMAND ----------

# the history of the looped table: one entry per commit
from pyspark.sql import functions as F
h = spark.sql("DESCRIBE HISTORY scores_loop")
# CREATE OR REPLACE keeps older history, so count only what came after the latest one
start = h.filter(F.col("operation").startswith("CREATE")).agg(F.max("version")).first()[0]
loop_commits = h.filter(F.col("version") > start)
display(loop_commits.select("version", "operation"))
loop_commits.groupBy("operation").count().show()

# COMMAND ----------

# MAGIC %md
# MAGIC ## Mistake 9: MERGE when the source has two rows for one key

# COMMAND ----------

spark.sql("CREATE OR REPLACE TABLE customers_target AS SELECT customer_id, email FROM customers")
spark.sql("""CREATE OR REPLACE TABLE customer_updates AS
SELECT customer_id, concat('new', customer_id, '@example.com') AS email FROM customers WHERE customer_id <= 1000
UNION ALL
SELECT customer_id, concat('newer', customer_id, '@example.com') AS email FROM customers WHERE customer_id <= 50""")
print("source rows", spark.sql("SELECT count(*) FROM customer_updates").collect()[0][0],
      "distinct keys", spark.sql("SELECT count(DISTINCT customer_id) FROM customer_updates").collect()[0][0])
print("duplicate keys", spark.sql("SELECT count(*) FROM (SELECT customer_id FROM customer_updates GROUP BY customer_id HAVING count(*) > 1)").collect()[0][0])

# COMMAND ----------

# MAGIC %md
# MAGIC Wrong: MERGE straight from the source that has two rows for some keys. This cell fails on purpose.

# COMMAND ----------

merge_sql = """MERGE INTO customers_target t USING {src} s ON t.customer_id = s.customer_id
WHEN MATCHED THEN UPDATE SET t.email = s.email"""
try:
    spark.sql(merge_sql.format(src="customer_updates")).show(truncate=False)
except Exception as e:
    print("WRONG ->", type(e).__name__, str(e)[:600])

# COMMAND ----------

# MAGIC %md
# MAGIC Better: keep one row per key with a rule, then MERGE

# COMMAND ----------

spark.sql("""CREATE OR REPLACE TEMP VIEW customer_updates_unique AS
SELECT customer_id, email FROM (SELECT *, row_number() OVER (PARTITION BY customer_id ORDER BY email DESC) AS rn FROM customer_updates) WHERE rn = 1""")
r = spark.sql(merge_sql.format(src="customer_updates_unique")).collect()
print("RIGHT -> metrics", r)
print(spark.sql("SELECT count(*) FROM customers_target WHERE email LIKE 'new%'").collect()[0])
