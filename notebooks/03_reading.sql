-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Reading too much
-- MAGIC A Delta scan skips files whose min and max for a column cannot match the filter, and reads only the columns the query needs.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## C1: SELECT * on a 40 column table
-- MAGIC One month of orders from `orders_wide` (89,280 rows). Same filter, same files, different columns.

-- COMMAND ----------

-- CASE C1 wrong
SELECT * FROM orders_wide
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- CASE C1 right
SELECT order_id, customer_id, amount FROM orders_wide
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC `SELECT *` inside a CTE that the outer query narrows down: does it still read every column?

-- COMMAND ----------

-- CASE C1b star_in_cte
WITH m AS (
  SELECT * FROM orders_wide
  WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00'
)
SELECT order_id, customer_id, amount FROM m;

-- COMMAND ----------

-- CASE C1c except
SELECT * EXCEPT (s01, s02, s03, s04, s05, s06, s07, s08, s09, s10, s11, s12, s13, s14, s15, s16, s17, s18, s19, s20, d01, d02, d03, d04, d05, d06, d07, d08, d09, d10, d11, d12, d13, d14, d15, d16)
FROM orders_wide
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## C2: A function on the filter column
-- MAGIC `orders` is written in `order_ts` order, 60 files, so a range on `order_ts` can skip most of them.

-- COMMAND ----------

-- CASE C2 right val
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE order_ts >= TIMESTAMP'2025-03-01 00:00:00' AND order_ts < TIMESTAMP'2025-04-01 00:00:00';

-- COMMAND ----------

-- CASE C2 wrong_year_month val
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE year(order_ts) = 2025 AND month(order_ts) = 3;

-- COMMAND ----------

-- CASE C2 wrong_date val
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE date(order_ts) >= DATE'2025-03-01' AND date(order_ts) < DATE'2025-04-01';

-- COMMAND ----------

-- CASE C2 wrong_cast_string val
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE cast(order_ts AS STRING) LIKE '2025-03%';

-- COMMAND ----------

-- CASE C2 wrong_date_cast val
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE cast(order_ts AS DATE) = DATE'2025-03-15';

-- COMMAND ----------

-- CASE C2 right_date_cast val
SELECT count(*) AS n, sum(amount) AS total FROM orders
WHERE order_ts >= TIMESTAMP'2025-03-15 00:00:00' AND order_ts < TIMESTAMP'2025-03-16 00:00:00';

-- COMMAND ----------

-- CASE C2 wrong_plus_zero val
SELECT count(*) AS n, sum(amount) AS total FROM orders WHERE order_id + 0 = 3000000;

-- COMMAND ----------

-- CASE C2 right_plus_zero val
SELECT count(*) AS n, sum(amount) AS total FROM orders WHERE order_id = 3000000;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Order references stored as text: a number on the right makes Spark cast the column.

-- COMMAND ----------

-- CASE C2s wrong_number val
SELECT count(*) AS n, sum(amount) AS total FROM order_refs WHERE order_ref = 1234567;

-- COMMAND ----------

-- CASE C2s right_string val
SELECT count(*) AS n, sum(amount) AS total FROM order_refs WHERE order_ref = '1234567';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## C3: The filter column has no statistics
-- MAGIC `orders_45` has 45 columns and `customer_id` is column 40. It is sorted by `customer_id`, so statistics would let a filter skip nearly every file. The documented default is statistics on the first 32 columns, but on this run Databricks had picked `customer_id` anyway. Check `data_skipping_summary` to see which columns have them.

-- COMMAND ----------

-- CASE C3 stats_before ddl
SELECT * FROM data_skipping_summary(TABLE(workspace.sql_anti_patterns.orders_45));

-- COMMAND ----------

-- CASE C3 wrong val
SELECT count(*) AS n, sum(amount) AS total FROM orders_45 WHERE customer_id = 4242;

-- COMMAND ----------

-- CASE C3 fix ddl
ALTER TABLE orders_45 SET TBLPROPERTIES ('delta.dataSkippingStatsColumns' = 'customer_id,order_ts,amount');
ANALYZE TABLE orders_45 COMPUTE DELTA STATISTICS;
SELECT * FROM data_skipping_summary(TABLE(workspace.sql_anti_patterns.orders_45));

-- COMMAND ----------

-- CASE C3 right val
SELECT count(*) AS n, sum(amount) AS total FROM orders_45 WHERE customer_id = 4242;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## C4: A scheduled query that reads all history every run

-- COMMAND ----------

-- CASE C4 unbounded val
SELECT sum(amount) AS all_history FROM orders;

-- COMMAND ----------

-- CASE C4 bounded_literal val
SELECT sum(amount) AS last_month FROM orders WHERE order_ts >= TIMESTAMP'2026-11-01 00:00:00';

-- COMMAND ----------

-- CASE C4 bounded_current_date val
SELECT sum(amount) AS last_30_days FROM orders WHERE order_ts >= current_date() - INTERVAL 30 DAYS;
