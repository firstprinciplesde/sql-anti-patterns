-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Same SQL, different engine

-- COMMAND ----------

USE workspace.sql_anti_patterns;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## E1: Expecting an index to fix a filter
-- MAGIC Run this notebook cell by cell. The `CREATE INDEX` cell fails on purpose.

-- COMMAND ----------

-- CASE E1 create_index ddl
CREATE INDEX idx_orders_customer ON orders (customer_id);

-- COMMAND ----------

-- CASE E1 details ddl
DESCRIBE DETAIL orders;

-- COMMAND ----------

-- CASE E1 details_clustered ddl
DESCRIBE DETAIL orders_by_customer;

-- COMMAND ----------

-- CASE E1 wrong val
SELECT count(*) AS n, sum(amount) AS total FROM orders WHERE customer_id = 12345;

-- COMMAND ----------

-- CASE E1 right val
SELECT count(*) AS n, sum(amount) AS total FROM orders_by_customer WHERE customer_id = 12345;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## E5: Constraints that are not enforced, and RELY
-- MAGIC `customers_rely` has a duplicate `customer_id` on purpose.

-- COMMAND ----------

-- CASE E5 setup ddl
CREATE OR REPLACE TABLE customers_norely (customer_id BIGINT NOT NULL, name STRING);
INSERT INTO customers_norely SELECT customer_id, name FROM customers WHERE customer_id <= 20000;
INSERT INTO customers_norely VALUES (5, 'Duplicate of customer 5');
CREATE OR REPLACE TABLE customers_rely (customer_id BIGINT NOT NULL, name STRING);
INSERT INTO customers_rely SELECT customer_id, name FROM customers WHERE customer_id <= 20000;
INSERT INTO customers_rely VALUES (5, 'Duplicate of customer 5');
ALTER TABLE customers_rely ADD CONSTRAINT customers_rely_pk PRIMARY KEY (customer_id) RELY;

-- COMMAND ----------

-- CASE E5 unique_setup ddl
CREATE OR REPLACE TABLE customers_unique (customer_id BIGINT NOT NULL, name STRING);
INSERT INTO customers_unique SELECT customer_id, name FROM customers WHERE customer_id <= 20000;
INSERT INTO customers_unique VALUES (5, 'Duplicate of customer 5');
ALTER TABLE customers_unique ADD CONSTRAINT customers_unique_uq UNIQUE (customer_id) RELY;

-- COMMAND ----------

-- CASE E5 norely val
SELECT count(*) AS n FROM (SELECT o.order_id FROM orders o LEFT JOIN customers_norely c ON o.customer_id = c.customer_id);

-- COMMAND ----------

-- CASE E5 rely_pk val
SELECT count(*) AS n FROM (SELECT o.order_id FROM orders o LEFT JOIN customers_rely c ON o.customer_id = c.customer_id);

-- COMMAND ----------

-- CASE E5 rely_unique val
SELECT count(*) AS n FROM (SELECT o.order_id FROM orders o LEFT JOIN customers_unique c ON o.customer_id = c.customer_id);

-- COMMAND ----------

-- CASE E5 truth val
SELECT count(*) AS n FROM orders;

-- COMMAND ----------

-- CASE E5 distinct_norely val
SELECT count(*) AS n FROM (SELECT DISTINCT customer_id FROM customers_norely);

-- COMMAND ----------

-- CASE E5 distinct_rely val
SELECT count(*) AS n FROM (SELECT DISTINCT customer_id FROM customers_rely);

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## E6: ANSI mode and case sensitivity
-- MAGIC The three cells with ANSI on fail on purpose.

-- COMMAND ----------

-- CASE E6 ansi_on_overflow val
SELECT 2147483647 + 1 AS overflow;

-- COMMAND ----------

SET spark.sql.ansi.enabled=false;

-- COMMAND ----------

-- CASE E6 ansi_off_overflow val
-- SET spark.sql.ansi.enabled=false
SELECT 2147483647 + 1 AS overflow;

-- COMMAND ----------

RESET spark.sql.ansi.enabled;

-- COMMAND ----------

-- CASE E6 ansi_on_cast val
SELECT cast('abc' AS INT) AS bad_cast;

-- COMMAND ----------

SET spark.sql.ansi.enabled=false;

-- COMMAND ----------

-- CASE E6 ansi_off_cast val
-- SET spark.sql.ansi.enabled=false
SELECT cast('abc' AS INT) AS bad_cast;

-- COMMAND ----------

RESET spark.sql.ansi.enabled;

-- COMMAND ----------

-- CASE E6 ansi_on_div val
SELECT 1 / 0 AS div_zero;

-- COMMAND ----------

SET spark.sql.ansi.enabled=false;

-- COMMAND ----------

-- CASE E6 ansi_off_div val
-- SET spark.sql.ansi.enabled=false
SELECT 1 / 0 AS div_zero;

-- COMMAND ----------

RESET spark.sql.ansi.enabled;

-- COMMAND ----------

-- CASE E6 case_default val
SELECT count(*) AS n FROM customers WHERE email = 'user5@example.com';

-- COMMAND ----------

-- CASE E6 case_lcase val
SELECT count(*) AS n FROM customers WHERE email COLLATE UTF8_LCASE = 'user5@example.com';

-- COMMAND ----------

-- CASE E6 case_lower val
SELECT count(*) AS n FROM customers WHERE lower(email) = 'user5@example.com';
