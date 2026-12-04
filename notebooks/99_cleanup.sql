-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Cleanup
-- MAGIC Drops the schema and everything in it. Run `00_setup` again to rebuild.

-- COMMAND ----------

DROP SCHEMA IF EXISTS workspace.sql_anti_patterns CASCADE;
