<div align="center">

# SQL Anti-Patterns

**9 common SQL mistakes that read far more data than they need or give wrong answers, each run as a wrong query next to its fix on Databricks, with the result and the files read.**

[Databricks Free Edition](https://signup.databricks.com/) · [Databricks 101 video](https://youtu.be/SelEvwHQQ2Y)

Code for the First Principles Data Engineering video.

</div>

```mermaid
flowchart LR
  A["00_setup<br/>01_setup_extra<br/>mock data"] --> B["02_slow_queries<br/>mistakes 1 to 3"]
  A --> C["03_wrong_answers<br/>mistakes 4 to 7"]
  A --> D["04_changing_data<br/>mistakes 8 and 9"]
```

## Try it

1. Sign up for [Databricks Free Edition](https://signup.databricks.com/).
2. In your workspace, create a **Git folder** with this repo's URL and open `notebooks/`.
3. Run `00_setup` (about 2 minutes), then `01_setup_extra`.
4. Run `02`, `03` and `04`, which follow the video's order. Each wrong and fixed query has its own cell, so open **See performance** under it for the query profile.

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
> - Mistake 5: the per-customer count was added after the main run and checked on a small inline table. The 6,045 is 100,000 minus 93,955, so run it on your copy to see it come out of the query.
> - Shared serverless and generated data: treat the numbers as a comparison, not a benchmark.

## What is inside

| Notebook | What it does |
|---|---|
| [`00_setup`](notebooks/00_setup.sql) | customers, orders, order items, payments, shipments and a blocked list, with NULL keys and unmatched rows on purpose |
| [`01_setup_extra`](notebooks/01_setup_extra.sql) | three tables for mistakes 1 to 3: a 40 column table, order references stored as text, a copy of orders clustered by customer |
| [`02_slow_queries`](notebooks/02_slow_queries.sql) | mistakes 1 to 3 |
| [`03_wrong_answers`](notebooks/03_wrong_answers.sql) | mistakes 4 to 7 |
| [`04_changing_data`](notebooks/04_changing_data.py) | mistakes 8 and 9 |
| [`99_cleanup`](notebooks/99_cleanup.sql) | drops the schema |

<details>
<summary>Running the notebooks</summary>

- Run mistake 3 in `02_slow_queries` cell by cell. The `CREATE INDEX` cell fails on purpose.
- The loop in `04_changing_data` takes a few minutes. Each way has its own cell, so each gets its own query profile.

</details>

## What it creates, and cost

Everything goes into the schema `workspace.sql_anti_patterns`. If your catalog isn't called `workspace`, change the `USE` line in each notebook. No secrets or tokens are needed. Free Edition costs nothing but has a daily compute quota, and runs serverless only. Run `99_cleanup` when you are done. On a paid workspace, compute is billed.

## License

[MIT](LICENSE)
