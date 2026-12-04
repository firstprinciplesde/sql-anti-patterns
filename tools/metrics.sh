#!/bin/zsh
# Per-run metrics for the proof runs: joins proof_runs (timestamps logged by 90_proof_runner) to system.query.history.
# usage: tools/metrics.sh [ID-regex] [since-hours]     needs the CLI profile `demo`; prints tab separated rows
export PATH="$HOME/.local/bin:$PATH"
REQ=$(mktemp)
FILTER=${1:-.*}; HRS=${2:-24}
WH=$(databricks warehouses list -p demo -o json | python3 -c "import json,sys;print(json.load(sys.stdin)[0]['id'])")
Q="WITH h AS (SELECT * FROM system.query.history WHERE start_time > current_timestamp() - INTERVAL $HRS HOURS AND compute.type = 'SERVERLESS_COMPUTE'), r AS (SELECT * FROM workspace.sql_anti_patterns.proof_runs WHERE t_start > current_timestamp() - INTERVAL $HRS HOURS AND id RLIKE '^($FILTER)\$') SELECT r.id, r.label, r.kind, h.total_duration_ms AS total_ms, h.execution_duration_ms AS exec_ms, h.read_rows, h.produced_rows, h.read_bytes, h.read_files, h.pruned_files, h.spilled_local_bytes AS spill, h.shuffle_read_bytes AS shuffle, h.total_task_duration_ms AS task_ms, h.from_result_cache AS cached, r.t_start FROM r JOIN h ON h.start_time >= r.t_start - INTERVAL 1 SECOND AND h.end_time <= r.t_end + INTERVAL 1 SECOND AND h.statement_text NOT LIKE '%EXPLAIN%' AND h.statement_text NOT LIKE '%proof_%' ORDER BY r.t_start, r.kind"
python3 - "$Q" "$WH" > "$REQ" <<'PY'
import json,sys
print(json.dumps({"warehouse_id":sys.argv[2],"statement":sys.argv[1],"wait_timeout":"50s","on_wait_timeout":"CONTINUE","row_limit":3000}))
PY
databricks api post /api/2.0/sql/statements -p demo --json @"$REQ" | python3 -c '
import json,sys
d=json.load(sys.stdin); st=d.get("status",{})
if st.get("state")!="SUCCEEDED": print(st); sys.exit()
cols=[c["name"] for c in d["manifest"]["schema"]["columns"]]
print("\t".join(cols))
for r in d["result"].get("data_array",[]): print("\t".join("" if v is None else str(v) for v in r))'
