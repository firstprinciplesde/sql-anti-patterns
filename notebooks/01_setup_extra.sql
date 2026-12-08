-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Extra tables for single mistakes
-- MAGIC Run `00_setup` first. Three tables for mistakes that need a special shape: a wide table (1), order references stored as text (2) and a copy of orders clustered by customer (3).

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

SELECT 'orders_wide' AS tbl, count(*) AS n FROM orders_wide
UNION ALL SELECT 'orders_by_customer', count(*) FROM orders_by_customer
UNION ALL SELECT 'order_refs', count(*) FROM order_refs;
