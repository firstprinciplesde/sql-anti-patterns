-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Extra tables for single mistakes
-- MAGIC Run `00_setup` first. These tables exist only for the mistakes that need a special shape: a wide table, a table with a filter column far to the right, many events per order, a copy of orders laid out by customer, and two small tables for the OR join.

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Wide orders: 40 columns, 3 million rows, written in time order

-- COMMAND ----------

CREATE OR REPLACE TABLE orders_wide AS
SELECT /*+ REPARTITION_BY_RANGE(40, order_ts) */ *
FROM (
  SELECT
    id + 1 AS order_id,
    1 + (id * 7919) % 95000 AS customer_id,
    cast(1 + id % 50 AS DECIMAL(10, 2)) AS amount,
    timestampadd(SECOND, cast(id * 30 AS INT), TIMESTAMP'2024-01-01 00:00:00') AS order_ts,
    md5(concat(id, 's01')) AS s01,
    md5(concat(id, 's02')) AS s02,
    md5(concat(id, 's03')) AS s03,
    md5(concat(id, 's04')) AS s04,
    md5(concat(id, 's05')) AS s05,
    md5(concat(id, 's06')) AS s06,
    md5(concat(id, 's07')) AS s07,
    md5(concat(id, 's08')) AS s08,
    md5(concat(id, 's09')) AS s09,
    md5(concat(id, 's10')) AS s10,
    md5(concat(id, 's11')) AS s11,
    md5(concat(id, 's12')) AS s12,
    md5(concat(id, 's13')) AS s13,
    md5(concat(id, 's14')) AS s14,
    md5(concat(id, 's15')) AS s15,
    md5(concat(id, 's16')) AS s16,
    md5(concat(id, 's17')) AS s17,
    md5(concat(id, 's18')) AS s18,
    md5(concat(id, 's19')) AS s19,
    md5(concat(id, 's20')) AS s20,
    rand(1) * 1000 AS d01,
    rand(2) * 1000 AS d02,
    rand(3) * 1000 AS d03,
    rand(4) * 1000 AS d04,
    rand(5) * 1000 AS d05,
    rand(6) * 1000 AS d06,
    rand(7) * 1000 AS d07,
    rand(8) * 1000 AS d08,
    rand(9) * 1000 AS d09,
    rand(10) * 1000 AS d10,
    rand(11) * 1000 AS d11,
    rand(12) * 1000 AS d12,
    rand(13) * 1000 AS d13,
    rand(14) * 1000 AS d14,
    rand(15) * 1000 AS d15,
    rand(16) * 1000 AS d16
  FROM range(0, 3000000, 1, 40)
);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 45 columns, customer_id is column 40, written sorted by customer_id

-- COMMAND ----------

CREATE OR REPLACE TABLE orders_45 AS
SELECT /*+ REPARTITION_BY_RANGE(40, customer_id) */ *
FROM (
  SELECT
    id + 1 AS order_id,
    md5(concat(id, 'c01')) AS c01,
    cast(rand(2) * 1000 AS DOUBLE) AS c02,
    md5(concat(id, 'c03')) AS c03,
    cast(rand(4) * 1000 AS DOUBLE) AS c04,
    md5(concat(id, 'c05')) AS c05,
    cast(rand(6) * 1000 AS DOUBLE) AS c06,
    md5(concat(id, 'c07')) AS c07,
    cast(rand(8) * 1000 AS DOUBLE) AS c08,
    md5(concat(id, 'c09')) AS c09,
    cast(rand(10) * 1000 AS DOUBLE) AS c10,
    md5(concat(id, 'c11')) AS c11,
    cast(rand(12) * 1000 AS DOUBLE) AS c12,
    md5(concat(id, 'c13')) AS c13,
    cast(rand(14) * 1000 AS DOUBLE) AS c14,
    md5(concat(id, 'c15')) AS c15,
    cast(rand(16) * 1000 AS DOUBLE) AS c16,
    md5(concat(id, 'c17')) AS c17,
    cast(rand(18) * 1000 AS DOUBLE) AS c18,
    md5(concat(id, 'c19')) AS c19,
    cast(rand(20) * 1000 AS DOUBLE) AS c20,
    md5(concat(id, 'c21')) AS c21,
    cast(rand(22) * 1000 AS DOUBLE) AS c22,
    md5(concat(id, 'c23')) AS c23,
    cast(rand(24) * 1000 AS DOUBLE) AS c24,
    md5(concat(id, 'c25')) AS c25,
    cast(rand(26) * 1000 AS DOUBLE) AS c26,
    md5(concat(id, 'c27')) AS c27,
    cast(rand(28) * 1000 AS DOUBLE) AS c28,
    md5(concat(id, 'c29')) AS c29,
    cast(rand(30) * 1000 AS DOUBLE) AS c30,
    md5(concat(id, 'c31')) AS c31,
    cast(rand(32) * 1000 AS DOUBLE) AS c32,
    md5(concat(id, 'c33')) AS c33,
    cast(rand(34) * 1000 AS DOUBLE) AS c34,
    md5(concat(id, 'c35')) AS c35,
    cast(rand(36) * 1000 AS DOUBLE) AS c36,
    md5(concat(id, 'c37')) AS c37,
    cast(rand(38) * 1000 AS DOUBLE) AS c38,
    md5(concat(id, 'c39')) AS c39,
    1 + (id * 7919) % 95000 AS customer_id,
    cast(1 + id % 50 AS DECIMAL(10, 2)) AS amount,
    timestampadd(SECOND, cast(id * 30 AS INT), TIMESTAMP'2024-01-01 00:00:00') AS order_ts,
    element_at(array('paid', 'shipped', 'cancelled'), cast(id % 3 + 1 AS INT)) AS status,
    element_at(array('CA', 'US', 'IN', 'DE', 'BR'), cast(id % 5 + 1 AS INT)) AS country
  FROM range(0, 2000000, 1, 40)
);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Order events: 12 million rows, about 4 million distinct orders

-- COMMAND ----------

CREATE OR REPLACE TABLE order_events AS
SELECT
  1 + (id * 7919) % 4000000 AS order_id,
  timestampadd(SECOND, cast(id % 31536000 AS INT), TIMESTAMP'2026-01-01 00:00:00') AS updated_at,
  element_at(array('created', 'paid', 'packed', 'shipped', 'delivered'), cast(id % 5 + 1 AS INT)) AS event,
  cast(1 + id % 500 AS DECIMAL(10, 2)) AS amount,
  concat('wh-', id % 40) AS warehouse
FROM range(0, 12000000, 1, 40);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Orders with a clustered copy by customer

-- COMMAND ----------

CREATE OR REPLACE TABLE orders_by_customer CLUSTER BY (customer_id) AS
SELECT /*+ REPARTITION_BY_RANGE(60, customer_id) */ * FROM orders;

-- COMMAND ----------

ALTER TABLE orders_by_customer SET TBLPROPERTIES ('delta.targetFileSize' = '1048576');

-- COMMAND ----------

OPTIMIZE orders_by_customer FULL;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Order references stored as text: 3 million rows

-- COMMAND ----------

CREATE OR REPLACE TABLE order_refs AS
SELECT cast(id + 1 AS STRING) AS order_ref, cast(1 + id % 50 AS DECIMAL(10, 2)) AS amount
FROM (SELECT /*+ REPARTITION_BY_RANGE(30, id) */ id FROM range(0, 3000000, 1, 30));

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Two small tables for the OR join: 200,000 orders and 20,000 customers

-- COMMAND ----------

CREATE OR REPLACE TABLE orders_or AS
SELECT
  id + 1 AS order_id,
  1 + (id * 7919) % 20000 AS customer_id,
  1 + (id * 104729) % 20000 AS alt_customer_id,
  cast(1 + id % 50 AS DECIMAL(10, 2)) AS amount
FROM range(200000);

-- COMMAND ----------

CREATE OR REPLACE TABLE customers_or AS
SELECT id + 1 AS customer_id, concat('Customer ', id + 1) AS name FROM range(20000);

-- COMMAND ----------

SELECT 'orders_wide' AS tbl, count(*) AS n FROM orders_wide
UNION ALL SELECT 'orders_45', count(*) FROM orders_45
UNION ALL SELECT 'order_events', count(*) FROM order_events
UNION ALL SELECT 'orders_by_customer', count(*) FROM orders_by_customer
UNION ALL SELECT 'order_refs', count(*) FROM order_refs
UNION ALL SELECT 'orders_or', count(*) FROM orders_or
UNION ALL SELECT 'customers_or', count(*) FROM customers_or;
