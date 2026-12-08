<div align="center">

# SQL Anti-Patterns

**9 common SQL mistakes that read far more data than they need or give wrong answers, each run as a wrong query next to its fix on Databricks, with the result and the files read.**

[Databricks Free Edition](https://signup.databricks.com/) · [Databricks 101 video](https://youtu.be/SelEvwHQQ2Y)

Code for the First Principles Data Engineering video.

</div>

```mermaid
flowchart LR
  A["00_setup<br/>01_setup_extra<br/>mock data"] --> B["03_reading<br/>05_engines<br/>mistakes 1 to 3"]
  A --> C["01_joins<br/>02_nulls<br/>mistakes 4 to 7"]
  A --> D["06_dml<br/>mistakes 8 and 9"]
```

## Try it

1. Sign up for [Databricks Free Edition](https://signup.databricks.com/).
2. In your workspace, create a **Git folder** with this repo's URL and open `notebooks/`.
3. Run `00_setup` (about 2 minutes), then `01_setup_extra`.
4. Run the case notebooks below. Each wrong and fixed query has its own cell, so open **See performance** under it for the query profile.

Mistake 4, as it prints (6,000,000 orders, 10,800,000 payments):

```text
join payments, then SUM    322,000,000   (10,800,000 rows summed)
no join, the control       158,000,000   (5,400,000 rows summed)
```

## Results

Free Edition serverless. Counts, bytes and files are what to compare.

### Reads too much

| # | Mistake | Wrong | Better |
|---|---|---|---|
| 1 | `SELECT *` on 40 columns | 68.3 MB read | three columns: 0.5 MB |
| 2 | `cast(order_ts AS STRING) LIKE` | 60 of 60 files read | timestamp range: 3 files |
| 3 | index habit: `CREATE INDEX` | fails, 60 of 60 files read | `CLUSTER BY`: 1 file read |

### Wrong answers

| # | Mistake | Wrong | Better |
|---|---|---|---|
| 4 | join a one-to-many table, then `SUM` | 322,000,000 | aggregate first: 158,000,000 |
| 5 | `WHERE` on the right side of a `LEFT JOIN`, in a per-customer order count | 93,955 customers | filter in `ON`: 100,000, 6,045 of them with 0 orders |
| 6 | `NOT IN` meets one NULL | 0 rows | `NOT EXISTS`: 6,045 |
| 7 | `count(email)` when you mean rows | 90,000 | `count(*)`: 100,000 |

### Changing data

| # | Mistake | Wrong | Better |
|---|---|---|---|
| 8 | loop of 100 `UPDATE` statements | 100 update commits, plus 9 automatic `OPTIMIZE` | one `UPDATE`: 1 commit |
| 9 | `MERGE` with two source rows for one key | fails with `DELTA_MULTIPLE_SOURCE_ROW_MATCHING_TARGET_ROW_IN_MERGE` | dedupe first: 1,000 updated |

## Check any query

In a notebook, open **See performance** under the cell, pick the statement, then **See query profile** and the **Performance insights** tab. When there is an insight to act on, **Optimize** opens Genie Code. You can also type `/optimize` in Genie Code. See the [performance insights docs](https://docs.databricks.com/aws/en/sql/user/queries/performance-insights).

## Read the numbers fairly

> [!NOTE]
> - Mistakes 4 to 7 are not slow. Nothing warns you. Only the answer is wrong.
> - Mistakes 1 and 2: the wall clock barely moves at this size. The proof is bytes and files read.
> - Mistake 2: `year()` with `month()`, a `date()` range and `cast AS DATE` still skip files here. It is a cast to a string, or a string compared to a number, that blocks it.
> - Mistake 5, `A3b`: added after the main run and checked on a small inline table. The 6,045 is 100,000 minus 93,955, so run it on your copy to see it come out of the query.
> - Shared serverless and generated data: treat the numbers as a comparison, not a benchmark.

## What is inside

| Notebook | What it does |
|---|---|
| [`00_setup`](notebooks/00_setup.sql) | customers, orders, order items, payments and shipments, with duplicates and NULL keys on purpose |
| [`01_setup_extra`](notebooks/01_setup_extra.sql) | extra tables for single mistakes: 40 columns wide, written in time order, a clustered copy, text order references |
| [`02_setup_big`](notebooks/02_setup_big.sql) | optional: one bigger table, 48 million events, for the extra window function check |
| [`01_joins`](notebooks/01_joins.sql) | mistakes 4 and 5 (`A3b` is the per-customer count version), plus `SUM(DISTINCT)` and join-then-`DISTINCT` |
| [`02_nulls`](notebooks/02_nulls.sql) | mistakes 6 and 7, plus `<=>`, ties and `LIMIT` |
| [`03_reading`](notebooks/03_reading.sql) | mistakes 1 and 2 |
| [`04_operators`](notebooks/04_operators.sql) | extra checks not in the video: correlated subquery, `OR` join, repeated CTE, latest row per key, `ORDER BY` |
| [`05_engines`](notebooks/05_engines.sql) | mistake 3, plus `RELY`, ANSI mode and case sensitivity |
| [`06_dml`](notebooks/06_dml.py) | mistakes 8 and 9 |
| [`90_proof_runner`](notebooks/90_proof_runner.py) | runs every `-- CASE` cell twice and prints timings and plans (set the `files` widget, for example `01_joins,02_nulls`) |
| [`99_cleanup`](notebooks/99_cleanup.sql) | drops the schema |
| [`tools/metrics.sh`](tools/metrics.sh) | joins the proof runs to `system.query.history` for rows, bytes, files and spill (needs the Databricks CLI) |

<details>
<summary>Running the notebooks</summary>

- Run `05_engines` cell by cell. The `CREATE INDEX` cell and the three ANSI-on cells fail on purpose.
- One subquery cell in `04_operators` takes minutes (an extra check, not in the video).
- The loop in `06_dml` takes about 4 minutes. Each way has its own cell, so each gets its own query profile.

</details>

## What it creates, and cost

Everything goes into the schema `workspace.sql_anti_patterns`. If your catalog isn't called `workspace`, change the `USE` line in each notebook. No secrets or tokens are needed. Free Edition costs nothing but has a daily compute quota, and runs serverless only. Run `99_cleanup` when you are done. On a paid workspace, compute is billed.

## License

[MIT](LICENSE)
