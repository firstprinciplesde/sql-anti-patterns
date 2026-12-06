<div align="center">

# SQL Anti-Patterns

**12 SQL mistakes that give wrong answers or read far more data than they need, each run as a wrong query next to its fix on Databricks, with the result, the files read and the timing.**

[Databricks Free Edition](https://signup.databricks.com/) · [Databricks 101 video](https://youtu.be/SelEvwHQQ2Y)

Code for the First Principles Data Engineering video.

</div>

```mermaid
flowchart LR
  A["00_setup<br/>01_setup_extra<br/>02_setup_big<br/>mock data"] --> B["01_joins<br/>mistakes 1 to 2"]
  A --> C["02_nulls<br/>mistakes 3 to 5"]
  A --> D["03_reading<br/>04_operators<br/>mistakes 6, 7 and 9"]
  A --> E["05_engines<br/>06_dml<br/>mistakes 8 and 10 to 12"]
```

## Try it

1. Sign up for [Databricks Free Edition](https://signup.databricks.com/).
2. In your workspace, create a **Git folder** with this repo's URL and open `notebooks/`.
3. Run `00_setup` (about 2 minutes), then `01_setup_extra`, then `02_setup_big` for the 48 million row table.
4. Run the case notebooks below. Each wrong and fixed query has its own cell, so open **See performance** under it for the query profile.

The first mistake, as it prints (6,000,000 orders, 10,800,000 payments):

```text
join payments, then SUM    322,000,000   (10,800,000 rows summed)
no join, the control       158,000,000   (5,400,000 rows summed)
```

## Results

Free Edition serverless, warm second run. Times move by a few tenths between runs; counts, bytes and files are exact.

### Wrong answers

| # | Mistake | Wrong | Better |
|---|---|---|---|
| 1 | join a one-to-many table, then `SUM` | 322,000,000 | aggregate first: 158,000,000 |
| 2 | `WHERE` on the right side of a `LEFT JOIN`, in a per-customer order count | 93,955 customers | filter in `ON`: 100,000, 6,045 of them with 0 orders |
| 3 | `NOT IN` meets one NULL | 0 rows | `NOT EXISTS`: 6,045 |
| 4 | NULL treated as a value (`<=>`) | 4,460,325 join rows | `=` with clean keys: 460,325 |
| 5 | ties in a window frame, `LIMIT` with no `ORDER BY` | 172,800 on every tied row | `ROWS` and a tie-breaker: 10, 20, 30 |

### Reads too much, runs too long

| # | Mistake | Wrong | Better |
|---|---|---|---|
| 6 | `SELECT *` on 40 columns | 68.3 MB read | three columns: 0.5 MB |
| 7 | `cast(order_ts AS STRING) LIKE` | 60 of 60 files read | timestamp range: 3 files |
| 8 | index habit: `CREATE INDEX` | fails, 60 of 60 files read | `CLUSTER BY`: 1 file read |
| 9 | correlated subquery with `<`, 5,000 outer rows | 138.3 s, 19.3 GB spilled | window function: 0.8 s |

### Changing data

| # | Mistake | Wrong | Better |
|---|---|---|---|
| 10 | loop of 100 `UPDATE` statements | 234.9 s, 109 commits | one `UPDATE`: 1.3 s, 1 commit |
| 11 | `MERGE` with two source rows for one key | fails with `DELTA_MULTIPLE_SOURCE_ROW_MATCHING_TARGET_ROW_IN_MERGE` | dedupe first: 1,000 updated |
| 12 | `RELY` on a constraint the data breaks | `count(DISTINCT)` 20,001 | check, then `RELY`: 20,000 |

## Read the numbers fairly

> [!NOTE]
> - Mistakes 1 to 5 are not slow. The wrong and fixed queries run in about the same time, and nothing warns you. Only the answer is wrong.
> - Mistake 6 and 7: the wall clock barely moves at this size. The proof is bytes and files read.
> - Mistake 7: `year()` with `month()`, a `date()` range and `cast AS DATE` still skip files here. It is a cast to a string, or a string compared to a number, that blocks it.
> - Mistake 9: an equality-correlated subquery is rewritten by the optimizer and is not a mistake. It is the `<` that pairs rows.
> - Mistake 12: `PRIMARY KEY` and `UNIQUE` are informational and not enforced. `RELY` on `UNIQUE` is in Public Preview.
> - Mistake 2, `A3b`: added after the main run and checked on a small inline table. The 6,045 is 100,000 minus 93,955, so run it on your copy to see it come out of the query.
> - Shared serverless and generated data: treat times as a comparison, not a benchmark.

## What is inside

| Notebook | What it does |
|---|---|
| [`00_setup`](notebooks/00_setup.sql) | customers, orders, order items, payments and shipments, with duplicates and NULL keys on purpose |
| [`01_setup_extra`](notebooks/01_setup_extra.sql) | extra tables for single mistakes: 40 columns wide, written in time order, a clustered copy, text order references |
| [`02_setup_big`](notebooks/02_setup_big.sql) | one bigger table, 48 million events, for the window function check |
| [`01_joins`](notebooks/01_joins.sql) | mistakes 1 and 2 (`A3b` is the per-customer count version), plus `SUM(DISTINCT)` and join-then-`DISTINCT` |
| [`02_nulls`](notebooks/02_nulls.sql) | mistakes 3 to 5 |
| [`03_reading`](notebooks/03_reading.sql) | mistakes 6 and 7 |
| [`04_operators`](notebooks/04_operators.sql) | mistake 9, plus the `OR` join, a repeated CTE, latest row per key and `ORDER BY` checks |
| [`05_engines`](notebooks/05_engines.sql) | mistakes 8 and 12, plus ANSI mode and case sensitivity |
| [`06_dml`](notebooks/06_dml.py) | mistakes 10 and 11 |
| [`90_proof_runner`](notebooks/90_proof_runner.py) | runs every `-- CASE` cell twice and prints timings and plans (set the `files` widget, for example `01_joins,02_nulls`) |
| [`99_cleanup`](notebooks/99_cleanup.sql) | drops the schema |
| [`tools/metrics.sh`](tools/metrics.sh) | joins the proof runs to `system.query.history` for rows, bytes, files and spill (needs the Databricks CLI) |

<details>
<summary>Running the notebooks</summary>

- Run `05_engines` cell by cell. The `CREATE INDEX` cell and the three ANSI-on cells fail on purpose.
- One subquery cell in `04_operators` takes minutes (mistake 9, about 138 s in our run).
- The loop in `06_dml` takes about 4 minutes. Each way has its own cell, so each gets its own query profile.

</details>

## What it creates, and cost

Everything goes into the schema `workspace.sql_anti_patterns`. If your catalog isn't called `workspace`, change the `USE` line in each notebook. No secrets or tokens are needed. Free Edition costs nothing but has a daily compute quota, and runs serverless only. Run `99_cleanup` when you are done. On a paid workspace, compute is billed.

## License

[MIT](LICENSE)
