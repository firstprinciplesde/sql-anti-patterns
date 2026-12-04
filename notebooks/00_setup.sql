-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Mock data
-- MAGIC Everything in this video runs on tables made here: customers, orders, order items, payments and shipments. The data is generated on purpose with duplicates, NULL keys, unmatched rows and orders with several payments and shipments, because most SQL mistakes only show on data like that.

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS workspace.sql_anti_patterns;

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Customers: 100,000 rows, 10% with no email, customers 95,001 to 100,000 never order

-- COMMAND ----------

CREATE OR REPLACE TABLE customers AS
SELECT
  id + 1 AS customer_id,
  CASE WHEN id % 10 = 0 THEN NULL
       WHEN id % 4 = 0 THEN concat('User', id + 1, '@Example.com')
       ELSE concat('user', id + 1, '@example.com') END AS email,
  concat('Customer ', id + 1) AS name,
  element_at(array('CA', 'US', 'IN', 'DE', 'BR'), cast(id % 5 + 1 AS INT)) AS country,
  element_at(array('retail', 'smb', 'enterprise'), cast(id % 3 + 1 AS INT)) AS segment,
  date_add(DATE'2022-01-01', cast(id % 700 AS INT)) AS signup_date
FROM range(100000);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Orders: 6 million, one row per order, written in time order
-- MAGIC 1% have a NULL customer, 0.1% point at a customer that does not exist, only 5 distinct amounts.

-- COMMAND ----------

CREATE OR REPLACE TABLE orders AS
SELECT /*+ REPARTITION_BY_RANGE(60, order_ts) */ *
FROM (
  SELECT
    id + 1 AS order_id,
    CASE WHEN id % 100 = 0 THEN NULL
         WHEN id % 1000 = 7 THEN 100001 + (id % 500)
         ELSE 1 + (id * 7919) % 95000 END AS customer_id,
    cast(element_at(array(10, 20, 30, 40, 50), cast((id div 3) % 5 + 1 AS INT)) AS DECIMAL(10, 2)) AS amount,
    CASE WHEN id % 50 = 0 THEN NULL
         ELSE element_at(array('paid', 'shipped', 'cancelled'), cast((id div 7) % 3 + 1 AS INT)) END AS status,
    element_at(array('CA', 'US', 'IN', 'DE', 'BR'), cast(id % 5 + 1 AS INT)) AS country,
    timestampadd(SECOND, cast(id * 15 AS INT), TIMESTAMP'2024-01-01 00:00:00') AS order_ts
  FROM range(0, 6000000, 1, 60)
);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Payments: 1 to 3 per order, 10% of orders have none

-- COMMAND ----------

CREATE OR REPLACE TABLE payments AS
SELECT
  order_id,
  k AS payment_seq,
  round(amount / n, 2) AS paid,
  element_at(array('card', 'wire', 'wallet'), cast((order_id + k) % 3 + 1 AS INT)) AS method
FROM (
  SELECT order_id, amount, 1 + order_id % 3 AS n FROM orders WHERE order_id % 10 <> 0
)
LATERAL VIEW explode(sequence(1, n)) t AS k;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Shipments: 1 or 2 per order, a quarter of orders have none

-- COMMAND ----------

CREATE OR REPLACE TABLE shipments AS
SELECT
  order_id,
  k AS shipment_seq,
  element_at(array('ground', 'air'), cast((order_id + k) % 2 + 1 AS INT)) AS carrier
FROM (
  SELECT order_id, 1 + order_id % 2 AS m FROM orders WHERE order_id % 4 <> 0
)
LATERAL VIEW explode(sequence(1, m)) t AS k;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Order items: 1 to 3 per order

-- COMMAND ----------

CREATE OR REPLACE TABLE order_items AS
SELECT
  order_id,
  k AS item_no,
  concat('SKU-', (order_id * 31 + k * 17) % 5000) AS sku,
  cast(1 + (order_id + k) % 4 AS INT) AS qty,
  cast(5 + (order_id + k) % 40 AS DECIMAL(10, 2)) AS price
FROM (
  SELECT order_id, 1 + (order_id div 3) % 3 AS n FROM orders
)
LATERAL VIEW explode(sequence(1, n)) t AS k;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Blocked customers: 2,000 ids and one NULL

-- COMMAND ----------

CREATE OR REPLACE TABLE blocked AS
SELECT customer_id FROM customers WHERE customer_id % 50 = 0
UNION ALL
SELECT cast(NULL AS BIGINT);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## Row counts

-- COMMAND ----------

SELECT 'customers' AS tbl, count(*) AS n FROM customers
UNION ALL SELECT 'orders', count(*) FROM orders
UNION ALL SELECT 'payments', count(*) FROM payments
UNION ALL SELECT 'shipments', count(*) FROM shipments
UNION ALL SELECT 'order_items', count(*) FROM order_items
UNION ALL SELECT 'blocked', count(*) FROM blocked;
