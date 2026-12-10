#!/usr/bin/env bash
# usage: stampede.sh <label> [rate] [duration]  — 앱은 redis 캐시로 미리 떠 있어야 함
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"; label=$1; rate=${2:-100}; dur=${3:-60s}
misses(){ docker exec promsearch-perf-redis redis-cli INFO stats | tr -d '\r' | sed -n 's/^keyspace_misses://p'; }
docker exec promsearch-perf-redis redis-cli FLUSHALL >/dev/null
tl="$B/results/stampede-$label-timeline.csv"; echo "sec,misses" > "$tl"
( prev=$(misses); s=0; while sleep 1; do cur=$(misses); s=$((s+1)); echo "$s,$((cur-prev))" >> "$tl"; prev=$cur; done ) & poller=$!
k6 run --quiet --summary-export "$B/results/stampede-$label.json" -e RATE=$rate -e DURATION=$dur "$B/stampede.js" >/dev/null 2>&1 || true
kill $poller 2>/dev/null || true
python3 -I - "$B/results/stampede-$label.json" "$tl" "$label" <<'PY'
import json,sys,csv
d=json.load(open(sys.argv[1]))["metrics"]; t=d["http_req_duration"]
rows=[(int(r["sec"]),int(r["misses"])) for r in csv.DictReader(open(sys.argv[2]))]
spikes=[(s,m) for s,m in rows if m>0]
print(f'{sys.argv[3]}: avg={t["avg"]:.1f}ms p99={t["p(99)"]:.1f} max={t["max"]:.1f} reqs={d["http_reqs"]["count"]} fail={d["http_req_failed"]["value"]*100:.2f}%')
print(f'  total misses={sum(m for _,m in rows)}  miss events(sec:count)={spikes}')
PY
