-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Wrong answers: mistakes 4 to 7
-- MAGIC No error, and the totals or the rows are off.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 4: join a one-to-many table, then SUM
-- MAGIC One order has 1 to 3 payments, so the join repeats the order.

-- COMMAND ----------

-- Check: the true total
SELECT count(*) AS orders_with_payment, sum(amount) AS ordered_total
FROM orders o
WHERE EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id);

-- COMMAND ----------

-- Wrong
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o JOIN payments p ON p.order_id = o.order_id;

-- COMMAND ----------

-- Fixed: aggregate first
WITH p AS (SELECT order_id, sum(paid) AS paid FROM payments GROUP BY order_id)
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o JOIN p ON p.order_id = o.order_id;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Payments and shipments together multiply each other.

-- COMMAND ----------

-- Wrong
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o
JOIN payments p ON p.order_id = o.order_id
JOIN shipments s ON s.order_id = o.order_id;

-- COMMAND ----------

-- Fixed
WITH p AS (SELECT order_id, sum(paid) AS paid FROM payments GROUP BY order_id),
     s AS (SELECT order_id, count(*) AS shipments FROM shipments GROUP BY order_id)
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o
JOIN p ON p.order_id = o.order_id
JOIN s ON s.order_id = o.order_id;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC `SUM(DISTINCT)` does not repair it.

-- COMMAND ----------

-- Check: the true total
SELECT sum(amount) AS true_total FROM orders WHERE customer_id IS NOT NULL;

-- COMMAND ----------

-- Wrong
SELECT sum(t) AS sum_of_sum_distinct
FROM (
  SELECT o.customer_id, sum(DISTINCT o.amount) AS t
  FROM orders o JOIN payments p ON p.order_id = o.order_id
  WHERE o.customer_id IS NOT NULL
  GROUP BY o.customer_id
);

-- COMMAND ----------

-- Fixed
SELECT sum(amount) AS right_total
FROM orders o
WHERE customer_id IS NOT NULL AND EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 5: `WHERE` on the right side of a `LEFT JOIN`
-- MAGIC Every customer and their orders since September, with 0 for those who did not order.

-- COMMAND ----------

-- Wrong: filter in WHERE
SELECT count(*) AS customers, sum(CASE WHEN orders = 0 THEN 1 ELSE 0 END) AS with_zero_orders
FROM (SELECT c.customer_id, count(o.order_id) AS orders
      FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id
      WHERE o.order_ts >= TIMESTAMP'2026-09-01'
      GROUP BY c.customer_id);

-- COMMAND ----------

-- Fixed: filter in ON
SELECT count(*) AS customers, sum(CASE WHEN orders = 0 THEN 1 ELSE 0 END) AS with_zero_orders
FROM (SELECT c.customer_id, count(o.order_id) AS orders
      FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id AND o.order_ts >= TIMESTAMP'2026-09-01'
      GROUP BY c.customer_id);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 6: `NOT IN` meets one NULL
-- MAGIC Customers who never ordered.

-- COMMAND ----------

-- Wrong
SELECT count(*) AS never_ordered FROM customers WHERE customer_id NOT IN (SELECT customer_id FROM orders);

-- COMMAND ----------

-- Fixed: NOT EXISTS
SELECT count(*) AS never_ordered FROM customers c WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id);

-- COMMAND ----------

-- Check: same answer with a LEFT JOIN
SELECT count(*) AS never_ordered FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id WHERE o.order_id IS NULL;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC The same with a small list: 2,000 blocked customers and one NULL.

-- COMMAND ----------

-- Wrong
SELECT count(*) AS not_blocked FROM orders WHERE customer_id NOT IN (SELECT customer_id FROM blocked);

-- COMMAND ----------

-- Fixed
SELECT count(*) AS not_blocked FROM orders o WHERE NOT EXISTS (SELECT 1 FROM blocked b WHERE b.customer_id = o.customer_id);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Mistake 7: `count(email)` when you mean rows
-- MAGIC `count(column)` skips NULLs.

-- COMMAND ----------

-- Compare the three counts
SELECT count(*) AS all_rows, count(email) AS non_null_email, count(DISTINCT email) AS distinct_email FROM customers;
