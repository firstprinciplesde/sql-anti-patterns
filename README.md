# SQL Anti-Patterns

SQL mistakes on Databricks, each run as a wrong query next to its fix on generated data, with the result, the plan and the timing.

Code for the First Principles Data Engineering video.

## Try it

1. Sign up for [Databricks Free Edition](https://signup.databricks.com/).
2. Create a **Git folder** from this repo, open `notebooks/`.
3. Run `00_setup` (core tables, about 2 minutes), then `01_setup_extra` (special-shape tables).
4. Run `02_setup_big` for the 48 million row table, then `01_joins`, `02_nulls`, `03_reading`, `04_operators`, `05_engines` (SQL notebooks) and `06_dml` (Python). Run `05_engines` cell by cell: the `CREATE INDEX` cell and the three ANSI-on cells fail on purpose. One subquery cell in `04_operators` takes minutes.
5. `90_proof_runner` runs every `-- CASE` cell of the SQL notebooks twice and prints timings and plans (set the `files` widget, for example `01_joins,02_nulls`).

Everything lives in the schema `workspace.sql_anti_patterns`. `99_cleanup` drops it.
