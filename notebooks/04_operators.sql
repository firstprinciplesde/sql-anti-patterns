-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Heavy operators
-- MAGIC Queries that return the right answer but make the engine do far more work than it needs to.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## D1: OR in the join condition
-- MAGIC 200,000 orders against 20,000 customers, matching on the customer or the alternate customer.

-- COMMAND ----------

-- CASE D1 wrong val
SELECT count(*) AS matches
FROM orders_or o JOIN customers_or c ON o.customer_id = c.customer_id OR o.alt_customer_id = c.customer_id;

-- COMMAND ----------

-- CASE D1 right val
SELECT count(*) AS matches FROM (
  SELECT o.order_id, c.customer_id FROM orders_or o JOIN customers_or c ON o.customer_id = c.customer_id
  UNION
  SELECT o.order_id, c.customer_id FROM orders_or o JOIN customers_or c ON o.alt_customer_id = c.customer_id
);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## D2: Correlated subquery, one value per row

-- COMMAND ----------

-- CASE D2 wrong val
SELECT count(*) AS above_customer_average
FROM orders o
WHERE o.customer_id IS NOT NULL
  AND o.amount > (SELECT avg(o2.amount) FROM orders o2 WHERE o2.customer_id = o.customer_id);

-- COMMAND ----------

-- CASE D2 right val
SELECT count(*) AS above_customer_average
FROM (SELECT amount, avg(amount) OVER (PARTITION BY customer_id) AS avg_amount FROM orders WHERE customer_id IS NOT NULL)
WHERE amount > avg_amount;

-- COMMAND ----------

-- CASE D2 right_join val
SELECT count(*) AS above_customer_average
FROM orders o
JOIN (SELECT customer_id, avg(amount) AS avg_amount FROM orders WHERE customer_id IS NOT NULL GROUP BY customer_id) a
  ON a.customer_id = o.customer_id
WHERE o.amount > a.avg_amount;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC The same idea with a running condition: each order against the average of the customer's earlier orders. The first of these two cells is slow: minutes, and its time varies a lot between runs.

-- COMMAND ----------

-- CASE D2b wrong val once
SELECT count(*) AS above_earlier_average
FROM (SELECT * FROM orders WHERE order_id > 5995000 AND customer_id IS NOT NULL) o
WHERE o.amount > (SELECT avg(o2.amount) FROM orders o2 WHERE o2.customer_id = o.customer_id AND o2.order_ts < o.order_ts);

-- COMMAND ----------

-- CASE D2b right val
SELECT count(*) AS above_earlier_average
FROM (
  SELECT order_id, amount, avg(amount) OVER (PARTITION BY customer_id ORDER BY order_ts ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS avg_before
  FROM orders WHERE customer_id IS NOT NULL
)
WHERE order_id > 5995000 AND amount > avg_before;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## D3: A CTE used twice, and materializing it once

-- COMMAND ----------

-- CASE D3 wrong val
WITH totals AS (SELECT customer_id, sum(amount) AS amt FROM orders WHERE customer_id IS NOT NULL GROUP BY customer_id)
SELECT count(*) AS bigger_than_previous_customer
FROM totals a JOIN totals b ON a.customer_id = b.customer_id + 1
WHERE a.amt > b.amt;

-- COMMAND ----------

-- CASE D3 materialize ddl
CREATE OR REPLACE TABLE customer_totals AS SELECT customer_id, sum(amount) AS amt FROM orders WHERE customer_id IS NOT NULL GROUP BY customer_id;

-- COMMAND ----------

-- CASE D3 right val
SELECT count(*) AS bigger_than_previous_customer
FROM customer_totals a JOIN customer_totals b ON a.customer_id = b.customer_id + 1
WHERE a.amt > b.amt;

-- COMMAND ----------

-- CASE D3r rand_twice val
WITH r AS (SELECT rand() AS x FROM range(1))
SELECT count(DISTINCT x) AS distinct_values FROM (SELECT x FROM r UNION ALL SELECT x FROM r);

-- COMMAND ----------

-- CASE D3r temp_table ddl
CREATE OR REPLACE TEMP TABLE r_temp AS SELECT rand() AS x FROM range(1);
SELECT count(DISTINCT x) AS distinct_values FROM (SELECT x FROM r_temp UNION ALL SELECT x FROM r_temp);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## D4: Latest row per key with a window function
-- MAGIC 12 million events, about 4 million orders.

-- COMMAND ----------

-- CASE D4 wrong val
SELECT count(*) AS orders, sum(amount) AS total
FROM (SELECT *, row_number() OVER (PARTITION BY order_id ORDER BY updated_at DESC) AS rn FROM order_events)
WHERE rn = 1;

-- COMMAND ----------

-- CASE D4 right val
SELECT count(*) AS orders, sum(r.amount) AS total
FROM (SELECT order_id, max_by(struct(amount), updated_at) AS r FROM order_events GROUP BY order_id);

-- COMMAND ----------

-- CASE D4 wrong_many_keys val
SELECT count(*) AS orders, sum(amount) AS total
FROM (SELECT *, row_number() OVER (PARTITION BY order_id, warehouse, event ORDER BY updated_at DESC) AS rn FROM order_events)
WHERE rn = 1;

-- COMMAND ----------

-- CASE D4 wrong_no_filter val
SELECT count(*) AS orders, sum(amount) AS total
FROM (SELECT order_id, amount, row_number() OVER (PARTITION BY order_id ORDER BY updated_at DESC) AS rn FROM order_events)
WHERE rn >= 1;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC The same pair on 48 million events (needs `02_setup_big`).

-- COMMAND ----------

-- CASE D4x wrong val skip
SELECT count(*) AS orders, sum(amount) AS total
FROM (SELECT *, row_number() OVER (PARTITION BY order_id ORDER BY updated_at DESC) AS rn FROM order_events_big)
WHERE rn = 1;

-- COMMAND ----------

-- CASE D4x right val skip
SELECT count(*) AS orders, sum(r.amount) AS total
FROM (SELECT order_id, max_by(struct(amount), updated_at) AS r FROM order_events_big GROUP BY order_id);

-- COMMAND ----------

-- CASE D4x wrong_all_columns val skip
SELECT count(*) AS orders, sum(amount) AS total, count(payload) AS payloads
FROM (SELECT *, row_number() OVER (PARTITION BY order_id ORDER BY updated_at DESC) AS rn FROM order_events_big)
WHERE rn = 1;

-- COMMAND ----------

-- CASE D4x right_all_columns val skip
SELECT count(*) AS orders, sum(r.amount) AS total, count(r.payload) AS payloads
FROM (SELECT order_id, max_by(struct(amount, payload), updated_at) AS r FROM order_events_big GROUP BY order_id);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## D5: ORDER BY where nothing needs it

-- COMMAND ----------

-- CASE D5 wrong val
SELECT count(*) AS n, sum(amount) AS total FROM (SELECT * FROM orders ORDER BY order_ts DESC);

-- COMMAND ----------

-- CASE D5 wrong_group val
SELECT count(*) AS customers FROM (SELECT customer_id, sum(amount) AS total FROM (SELECT * FROM orders ORDER BY amount) GROUP BY customer_id);

-- COMMAND ----------

-- CASE D5 right_group val
SELECT count(*) AS customers FROM (SELECT customer_id, sum(amount) AS total FROM orders GROUP BY customer_id);

-- COMMAND ----------

-- CASE D5 final_sort_big
SELECT order_id, customer_id, amount FROM orders ORDER BY amount DESC, order_id;

-- COMMAND ----------

-- CASE D5 final_no_sort
SELECT order_id, customer_id, amount FROM orders;

-- COMMAND ----------

-- CASE D5 sort_limit val
SELECT order_id, amount FROM orders ORDER BY amount DESC, order_id LIMIT 10;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## F1: What EXPLAIN prints for a join

-- COMMAND ----------

-- CASE F1 explain val
SELECT c.country, count(*) AS n FROM orders o JOIN customers c ON o.customer_id = c.customer_id GROUP BY c.country;
