-- Databricks notebook source
-- MAGIC %md
-- MAGIC # One bigger table for the window function mistake
-- MAGIC 48 million events for about 16 million orders. Takes a few minutes; skip it if you only want the small version (`order_events`, 12 million rows).

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

CREATE OR REPLACE TABLE order_events_big AS
SELECT
  1 + (id * 7919) % 16000000 AS order_id,
  timestampadd(SECOND, cast(id % 31536000 AS INT), TIMESTAMP'2026-01-01 00:00:00') AS updated_at,
  element_at(array('created', 'paid', 'packed', 'shipped', 'delivered'), cast(id % 5 + 1 AS INT)) AS event,
  cast(1 + id % 500 AS DECIMAL(10, 2)) AS amount,
  concat('wh-', id % 40) AS warehouse,
  md5(cast(id AS STRING)) AS payload
FROM range(0, 48000000, 1, 80);

-- COMMAND ----------

SELECT count(*) AS n, count(DISTINCT order_id) AS orders FROM order_events_big;
