-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Joins that change the answer
-- MAGIC Each pair below is a wrong query and a fixed one. After every join, compare `count(*)` with `count(DISTINCT key)` and the total before and after.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## A1: Fan-out. One order has 1 to 3 payments, so the join repeats the order

-- COMMAND ----------

-- CASE A1 control val
SELECT count(*) AS orders_with_payment, sum(amount) AS ordered_total
FROM orders o
WHERE EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id);

-- COMMAND ----------

-- CASE A1 wrong val
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o JOIN payments p ON p.order_id = o.order_id;

-- COMMAND ----------

-- CASE A1 right val
WITH p AS (SELECT order_id, sum(paid) AS paid FROM payments GROUP BY order_id)
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o JOIN p ON p.order_id = o.order_id;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Two one-to-many joins multiply each other: 1 to 3 payments times 1 or 2 shipments.

-- COMMAND ----------

-- CASE A1b wrong val
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o
JOIN payments p ON p.order_id = o.order_id
JOIN shipments s ON s.order_id = o.order_id;

-- COMMAND ----------

-- CASE A1b right val
WITH p AS (SELECT order_id, sum(paid) AS paid FROM payments GROUP BY order_id),
     s AS (SELECT order_id, count(*) AS shipments FROM shipments GROUP BY order_id)
SELECT count(*) AS join_rows, count(DISTINCT o.order_id) AS distinct_orders, sum(o.amount) AS ordered_total, sum(p.paid) AS paid_total
FROM orders o
JOIN p ON p.order_id = o.order_id
JOIN s ON s.order_id = o.order_id;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC A filter written after the join: does it cost more than a filter written before it?

-- COMMAND ----------

-- CASE A1f wrong val
SELECT sum(o.amount) AS ordered, sum(p.paid) AS paid
FROM orders o JOIN payments p ON p.order_id = o.order_id
WHERE o.country = 'CA';

-- COMMAND ----------

-- CASE A1f right val
SELECT sum(o.amount) AS ordered, sum(p.paid) AS paid
FROM (SELECT * FROM orders WHERE country = 'CA') o JOIN payments p ON p.order_id = o.order_id;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## A2: DISTINCT and SUM(DISTINCT) as a bandage
-- MAGIC True total, joined total, and the total per customer with `SUM(DISTINCT amount)`.

-- COMMAND ----------

-- CASE A2 control val
SELECT sum(amount) AS true_total FROM orders WHERE customer_id IS NOT NULL;

-- COMMAND ----------

-- CASE A2 wrong val
SELECT sum(t) AS sum_of_sum_distinct
FROM (
  SELECT o.customer_id, sum(DISTINCT o.amount) AS t
  FROM orders o JOIN payments p ON p.order_id = o.order_id
  WHERE o.customer_id IS NOT NULL
  GROUP BY o.customer_id
);

-- COMMAND ----------

-- CASE A2 right val
SELECT sum(amount) AS right_total
FROM orders o
WHERE customer_id IS NOT NULL AND EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## A3: A filter on the nullable side of a LEFT JOIN, written in WHERE

-- COMMAND ----------

-- CASE A3 wrong val ext
SELECT count(DISTINCT c.customer_id) AS customers, count(*) AS join_rows, sum(o.amount) AS amount
FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id
WHERE o.order_ts >= TIMESTAMP'2026-09-01';

-- COMMAND ----------

-- CASE A3 right val ext
SELECT count(DISTINCT c.customer_id) AS customers, count(*) AS join_rows, sum(o.amount) AS amount
FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id AND o.order_ts >= TIMESTAMP'2026-09-01';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC The same mistake as a report: every customer and how many orders they placed since September, with 0 for customers who didn't order. The WHERE drops the customers with 0, so the report never shows them.

-- COMMAND ----------

-- CASE A3b wrong val
SELECT count(*) AS customers, sum(CASE WHEN orders = 0 THEN 1 ELSE 0 END) AS with_zero_orders
FROM (SELECT c.customer_id, count(o.order_id) AS orders
      FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id
      WHERE o.order_ts >= TIMESTAMP'2026-09-01'
      GROUP BY c.customer_id);

-- COMMAND ----------

-- CASE A3b right val
SELECT count(*) AS customers, sum(CASE WHEN orders = 0 THEN 1 ELSE 0 END) AS with_zero_orders
FROM (SELECT c.customer_id, count(o.order_id) AS orders
      FROM customers c LEFT JOIN orders o ON o.customer_id = c.customer_id AND o.order_ts >= TIMESTAMP'2026-09-01'
      GROUP BY c.customer_id);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## A4: Joining just to test that a row exists

-- COMMAND ----------

-- CASE A4 wrong count
SELECT DISTINCT o.order_id, o.customer_id, o.amount, o.status, o.country, o.order_ts
FROM orders o JOIN payments p ON p.order_id = o.order_id;

-- COMMAND ----------

-- CASE A4 right count
SELECT o.order_id, o.customer_id, o.amount, o.status, o.country, o.order_ts
FROM orders o WHERE EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id);
