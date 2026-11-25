#!/usr/bin/env bash
set -euo pipefail

phase="${1:-}"
if [[ ! "$phase" =~ ^(no-index|index|redis)$ ]]; then
  echo "usage: $0 <no-index|index|redis>" >&2
  exit 1
fi

if ! command -v k6 >/dev/null 2>&1; then
  echo "k6 is required: https://grafana.com/docs/k6/latest/set-up/install-k6/" >&2
  exit 1
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
result_dir="${RESULT_DIR:-$script_dir/results}"
base_url="${BASE_URL:-http://localhost:8080}"
rate="${RATE:-50}"
duration="${DURATION:-5m}"
repeats="${REPEATS:-3}"
warmup_duration="${WARMUP_DURATION:-30s}"
timestamp="$(date +%Y%m%d-%H%M%S)"

mkdir -p "$result_dir"

echo "warming up phase=$phase rate=$rate duration=$warmup_duration"
k6 run --quiet \
  -e BASE_URL="$base_url" \
  -e RATE="$rate" \
  -e DURATION="$warmup_duration" \
  "$script_dir/popular-prompts.js"

for run in $(seq 1 "$repeats"); do
  output="$result_dir/${phase}-${timestamp}-run${run}.json"
  echo "running phase=$phase run=$run/$repeats rate=$rate duration=$duration"
  k6 run \
    --summary-export "$output" \
    -e BASE_URL="$base_url" \
    -e RATE="$rate" \
    -e DURATION="$duration" \
    "$script_dir/popular-prompts.js"
done
