-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Slow queries: mistakes 1 to 3
-- MAGIC Right answer, far more work than it needs. Open **See performance** under a cell for the bytes and files read.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 1: `SELECT *` on a 40 column table
-- MAGIC One month of orders, 89,280 rows.

-- COMMAND ----------

-- Wrong
SELECT * FROM orders_wide
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- Fixed: name the columns
SELECT order_id, customer_id, amount FROM orders_wide
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC `SELECT *` inside a CTE, narrowed outside it.

-- COMMAND ----------

-- Check
WITH m AS (
  SELECT * FROM orders_wide
  WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00'
)
SELECT order_id, customer_id, amount FROM m;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Everything except the wide columns.

-- COMMAND ----------

-- Fixed
SELECT * EXCEPT (s01, s02, s03, s04, s05, s06, s07, s08, s09, s10, s11, s12, s13, s14, s15, s16, s17, s18, s19, s20, d01, d02, d03, d04, d05, d06, d07, d08, d09, d10, d11, d12, d13, d14, d15, d16)
FROM orders_wide
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 2: a cast on the filter column
-- MAGIC `orders` is written in `order_ts` order across 60 files, so a range can skip most of them.

-- COMMAND ----------

-- Wrong
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE cast(order_ts AS STRING) LIKE '2025-03%';

-- COMMAND ----------

-- Fixed: timestamp range
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC These two still skip files here.

-- COMMAND ----------

-- Check
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE year(order_ts) = 2025 AND month(order_ts) = 3;

-- COMMAND ----------

-- Check
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE date(order_ts) >= DATE'2025-03-01' AND date(order_ts) < DATE'2025-04-01';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Order references stored as text.

-- COMMAND ----------

-- Wrong: number against text
SELECT count(*) AS n, sum(amount) AS total FROM order_refs WHERE order_ref = 1234567;

-- COMMAND ----------

-- Fixed: text against text
SELECT count(*) AS n, sum(amount) AS total FROM order_refs WHERE order_ref = '1234567';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 3: expecting an index to fix a filter
-- MAGIC Run cell by cell. `CREATE INDEX` fails on purpose.

-- COMMAND ----------

-- Wrong: fails
CREATE INDEX idx_orders_customer ON orders (customer_id);

-- COMMAND ----------

-- Check: the plain table
DESCRIBE DETAIL orders;

-- COMMAND ----------

-- Check: the clustered copy
DESCRIBE DETAIL orders_by_customer;

-- COMMAND ----------

-- Wrong: filter on the plain table
SELECT count(*) AS n, sum(amount) AS total FROM orders WHERE customer_id = 12345;

-- COMMAND ----------

-- Fixed: same filter, CLUSTER BY (customer_id)
SELECT count(*) AS n, sum(amount) AS total FROM orders_by_customer WHERE customer_id = 12345;
