#!/usr/bin/env bash
# usage: run.sh <phase> <rate> <duration>
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"; JS=$HOME/Desktop/PromSearch-BE/performance/popular-prompts.js
phase=$1; rate=$2; dur=$3
k6 run --quiet -e RATE=$rate -e DURATION=15s "$JS" >/dev/null 2>&1 || true   # warmup
k6 run --quiet --summary-export "$B/results/$phase-${rate}rps.json" -e RATE=$rate -e DURATION=$dur "$JS" >/dev/null 2>&1 || true
python3 -I - "$B/results/$phase-${rate}rps.json" "$phase" "$rate" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))["metrics"]; t=d["http_req_duration"]
print(f'{sys.argv[2]:>10} {sys.argv[3]:>4}rps  avg={t["avg"]:.2f}ms med={t["med"]:.2f} p95={t["p(95)"]:.2f} p99={t["p(99)"]:.2f} max={t["max"]:.2f}  reqs={d["http_reqs"]["count"]} fail={d["http_req_failed"]["value"]*100:.2f}%  dropped={d.get("dropped_iterations",{}).get("count",0)}')
PY
