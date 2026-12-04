-- Databricks notebook source
-- MAGIC %md
-- MAGIC # NULL traps
-- MAGIC `NULL = NULL` is not true, WHERE and ON keep only true, aggregates skip NULLs except `count(*)`.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## B1: NOT IN with a NULL in the list
-- MAGIC Customers who never ordered. `orders.customer_id` has NULLs, so `NOT IN` returns nothing. The real answer is 6,045 customers.

-- COMMAND ----------

-- CASE B1 wrong val
SELECT count(*) AS never_ordered FROM customers WHERE customer_id NOT IN (SELECT customer_id FROM orders);

-- COMMAND ----------

-- CASE B1 right val
SELECT count(*) AS never_ordered FROM customers c WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id);

-- COMMAND ----------

-- CASE B1 control val
SELECT count(*) AS never_ordered FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id WHERE o.order_id IS NULL;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Same mistake with a small list: 2,000 blocked customers and one NULL.

-- COMMAND ----------

-- CASE B1s wrong val
SELECT count(*) AS not_blocked FROM orders WHERE customer_id NOT IN (SELECT customer_id FROM blocked);

-- COMMAND ----------

-- CASE B1s right val
SELECT count(*) AS not_blocked FROM orders o WHERE NOT EXISTS (SELECT 1 FROM blocked b WHERE b.customer_id = o.customer_id);

-- COMMAND ----------

-- CASE B1s control val
SELECT count(*) AS not_blocked_notnull_list FROM orders WHERE customer_id NOT IN (SELECT customer_id FROM blocked WHERE customer_id IS NOT NULL);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## B2: `=` against `<=>`, and count(*) against count(column)

-- COMMAND ----------

-- CASE B2a wrong val
SELECT count(*) AS all_rows, count(email) AS non_null_email, count(DISTINCT email) AS distinct_email FROM customers;

-- COMMAND ----------

-- CASE B2b equals val
SELECT count(*) AS joined
FROM (SELECT customer_id FROM orders WHERE order_id <= 200000) a
JOIN (SELECT customer_id FROM orders WHERE order_id > 5800000) b ON a.customer_id = b.customer_id;

-- COMMAND ----------

-- CASE B2b nullsafe val
SELECT count(*) AS joined
FROM (SELECT customer_id FROM orders WHERE order_id <= 200000) a
JOIN (SELECT customer_id FROM orders WHERE order_id > 5800000) b ON a.customer_id <=> b.customer_id;

-- COMMAND ----------

-- CASE B2b null_keys val
SELECT sum(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS null_keys_left_side FROM orders WHERE order_id <= 200000;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## B3: Results that shift without an error

-- COMMAND ----------

-- CASE B3a wrong val
SELECT * FROM (
  SELECT order_id, to_date(order_ts) AS d, amount,
         sum(amount) OVER (ORDER BY to_date(order_ts)) AS running_default
  FROM orders WHERE order_id <= 20000
) ORDER BY order_id LIMIT 6;

-- COMMAND ----------

-- CASE B3a right val
SELECT * FROM (
  SELECT order_id, to_date(order_ts) AS d, amount,
         sum(amount) OVER (ORDER BY to_date(order_ts), order_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_rows
  FROM orders WHERE order_id <= 20000
) ORDER BY order_id LIMIT 6;

-- COMMAND ----------

-- CASE B3b wrong val
SELECT customer_id, count(*) AS n FROM orders GROUP BY customer_id LIMIT 5;

-- COMMAND ----------

SET spark.sql.shuffle.partitions=8;

-- COMMAND ----------

-- CASE B3b wrong_8partitions val
-- SET spark.sql.shuffle.partitions=8
SELECT customer_id, count(*) AS n FROM orders GROUP BY customer_id LIMIT 5;

-- COMMAND ----------

RESET spark.sql.shuffle.partitions;

-- COMMAND ----------

-- CASE B3b right val
SELECT customer_id, count(*) AS n FROM orders GROUP BY customer_id ORDER BY customer_id LIMIT 5;

-- COMMAND ----------

-- CASE B3c wrong val
SELECT sum(f) AS sum_of_first FROM (SELECT customer_id, first(order_id) AS f FROM orders GROUP BY customer_id);

-- COMMAND ----------

-- CASE B3c right val
SELECT sum(f) AS sum_of_min FROM (SELECT customer_id, min(order_id) AS f FROM orders GROUP BY customer_id);

-- COMMAND ----------

-- CASE B3c wrong_8partitions val
-- SET spark.sql.shuffle.partitions=8
SELECT sum(f) AS sum_of_first FROM (SELECT customer_id, first(order_id) AS f FROM orders GROUP BY customer_id);
