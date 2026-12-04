# Databricks notebook source
# MAGIC %md
# MAGIC # Proof runner
# MAGIC Runs every `-- CASE <id> <label>` cell of the SQL notebooks twice, prints the timing of both runs, the first rows, the condensed plan, and saves the full plan to `proof_results`. The SQL cells stay the single source: this notebook only reads them.
# MAGIC
# MAGIC Cell header options: `val` (collect the result of every run and compare), `count` (also count the output rows), `ext` (also save EXPLAIN EXTENDED), `once` (one run only), `skip` (cell is too slow to run by default: set the `skipped` widget to `yes` to include it).

# COMMAND ----------

import os, re, time, datetime
from pyspark.sql import Row

SCHEMA = "workspace.sql_anti_patterns"
dbutils.widgets.text("files", "01_joins")
dbutils.widgets.text("cases", "all")
dbutils.widgets.text("skipped", "no")
FILES = [f.strip() for f in dbutils.widgets.get("files").split(",") if f.strip()]
CASES = dbutils.widgets.get("cases").strip()
WANT = None if CASES == "all" else {c.strip() for c in CASES.split(",")}
spark.sql(f"USE {SCHEMA}")
spark.sql(f"""CREATE TABLE IF NOT EXISTS proof_results (
  logged_at TIMESTAMP, file STRING, id STRING, label STRING, run1_s DOUBLE, run2_s DOUBLE,
  values_run1 STRING, values_run2 STRING, out_rows BIGINT, nodes STRING, plan STRING, error STRING)""")
spark.sql("CREATE TABLE IF NOT EXISTS proof_runs (id STRING, label STRING, kind STRING, t_start TIMESTAMP, t_end TIMESTAMP)")
STAMPS = []
def stamp(cid, label, kind, fn):
    a = datetime.datetime.utcnow()
    out = fn()
    STAMPS.append((cid, label, kind, a, datetime.datetime.utcnow()))
    return out

KEEP = re.compile(r"Join type|Left keys|Join condition|PushedFilters|PartitionFilters")

def cells(file):
    here = os.getcwd()
    text = open(os.path.join(here, "..", "sql_src", file + ".sql")).read()
    for c in text.split("-- COMMAND ----------"):
        c = c.strip()
        m = re.match(r"-- CASE (\S+) (\S+)([^\n]*)\n(.*)", c, re.S)
        if m:
            body = m.group(4).strip()
            sets = [l[7:].strip() for l in body.split("\n") if l.startswith("-- SET ")]
            sql = "\n".join(l for l in body.split("\n") if not l.startswith("-- SET ")).strip()
            if "ddl" not in m.group(3).split(): sql = sql.rstrip(";")
            yield m.group(1), m.group(2), m.group(3).split(), sets, sql

def nodes_of(plan):
    names = re.findall(r"^\(\d+\) ([^\n\[]+?)\s*(?:\[|$)", plan, re.M)
    names = [("Scan " + n.split(".")[-1]) if "Scan" in n else n for n in names]
    return " > ".join(names)

def ddl(file, cid, label, sql):
    for st in [x.strip().rstrip(";") for x in sql.split(";\n") if x.strip()]:
        s = time.perf_counter()
        try:
            r = spark.sql(f"/* proof:{cid}:{label} */ {st}").collect()
            msg = str([tuple(x) for x in r][:4])[:500]
            err = None
        except Exception as e:
            msg, err = "", str(e)[:900]
        took = round(time.perf_counter() - s, 2)
        print(f"=== {cid} {label} (ddl) {took}s  {st[:90]!r}\n  result: {msg}" + (f"\n  ERROR: {err}" if err else ""))
        row = (datetime.datetime.now(), file, cid, label, took, None, msg, None, None, "DDL", st, err)
        spark.createDataFrame([row], schema=spark.table("proof_results").schema).write.mode("append").saveAsTable("proof_results")

def one(file, cid, label, opts, sets, sql):
    if "ddl" in opts:
        return ddl(file, cid, label, sql)
    old = {}
    for s in sets:
        k, v = [x.strip() for x in s.split("=", 1)]
        old[k] = spark.conf.get(k, None)
        spark.conf.set(k, v)
    err, t, vals, out_rows, plan = None, [], [], None, ""
    try:
        plan = spark.sql("EXPLAIN FORMATTED " + sql).collect()[0][0]
        if "ext" in opts:
            plan += "\n#### EXTENDED\n" + spark.sql("EXPLAIN EXTENDED " + sql).collect()[0][0]
        for r in range(1 if "once" in opts else 2):
            q = f"/* proof:{cid}:{label}:r{r+1} */ {sql}"
            s = time.perf_counter()
            if "val" in opts:
                vals.append(str([tuple(x) for x in stamp(cid, label, f"r{r+1}", lambda: spark.sql(q).collect())][:6]))
            else:
                stamp(cid, label, f"r{r+1}", lambda: spark.sql(q).write.format("noop").mode("overwrite").save())
            t.append(round(time.perf_counter() - s, 2))
        if "val" not in opts:
            vals.append(str([tuple(x) for x in stamp(cid, label, "rows", lambda: spark.sql(f"/* proof:{cid}:{label}:rows */ {sql}").take(5))]))
        if "count" in opts:
            out_rows = stamp(cid, label, "count", lambda: spark.sql(f"/* proof:{cid}:{label}:count */ SELECT count(*) FROM ({sql})").collect()[0][0])
    except Exception as e:
        err = str(e)[:700]
    for k, v in old.items():
        if v is None: spark.conf.unset(k)
        else: spark.conf.set(k, v)
    print(f"=== {cid} {label}   run1={t[0] if t else None}s run2={t[1] if len(t) > 1 else None}s" + (f"  out_rows={out_rows}" if out_rows is not None else ""))
    for i, v in enumerate(vals): print(f"  values{'' if 'val' not in opts else ' run' + str(i+1)}: {v[:400]}")
    if err: print("  ERROR:", err)
    cond = [l.strip()[:230] for l in plan.split("\n") if KEEP.search(l)]
    short = re.sub(r"Photon|ShuffleMapStage|ShuffleExchangeSource|ColumnarToRow|ResultStage", "", nodes_of(plan.split("#### EXTENDED")[0]))
    print("  nodes:", re.sub(r"( > )+", " > ", short.replace(" >  > ", " > ")))
    for l in cond[:12]: print("   ", l)
    if "ext" in opts:
        ext = plan.split("#### EXTENDED")[1]
        opt = ext.split("== Optimized Logical Plan ==")[1].split("== Physical Plan ==")[0] if "== Optimized Logical Plan ==" in ext else ext
        print("  OPTIMIZED LOGICAL PLAN:", opt.strip()[:1500])
    row = Row(logged_at=datetime.datetime.now(), file=file, id=cid, label=label,
              run1_s=t[0] if t else None, run2_s=t[1] if len(t) > 1 else None,
              values_run1=vals[0] if vals else None, values_run2=vals[1] if len(vals) > 1 and "val" in opts else None,
              out_rows=out_rows, nodes=nodes_of(plan.split("#### EXTENDED")[0]), plan=plan, error=err)
    spark.createDataFrame([tuple(row)], schema=spark.table("proof_results").schema).write.mode("append").saveAsTable("proof_results")
    if STAMPS:
        spark.createDataFrame(STAMPS, schema=spark.table("proof_runs").schema).write.mode("append").saveAsTable("proof_runs")
        STAMPS.clear()

# COMMAND ----------

for f in FILES:
    for cid, label, opts, sets, sql in cells(f):
        if (WANT is None or cid in WANT) and not ("skip" in opts and dbutils.widgets.get("skipped") != "yes"):
            one(f, cid, label, opts, sets, sql)
