#!/usr/bin/env bash
# usage: stampede2.sh <label> <jar> — DB 조회 수를 post_statistics seq_scan 증가량으로 직접 센다
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"; label=$1; jar=$2
scans(){ docker exec promsearch-perf-db psql -U promsearch -d promsearch_perf_1m -t -A -c "select pg_stat_force_next_flush(); select seq_scan from pg_stat_user_tables where relname='post_statistics'" | tail -1; }
$B/app.sh stop; JAR=$jar $B/app.sh start redis 10s 0s >/dev/null
url='http://localhost:8080/api/v1/home/prompts/popular?page=0&size=12'
# 보정: 캐시를 비운 뒤 요청 1번이 만드는 seq_scan 증가량
docker exec promsearch-perf-redis redis-cli FLUSHALL >/dev/null; sleep 1; a=$(scans); curl -s -o /dev/null "$url"; sleep 1; b=$(scans); per=$((b-a))
docker exec promsearch-perf-redis redis-cli FLUSHALL >/dev/null; sleep 1; a=$(scans)
k6 run --quiet -e RATE=100 -e DURATION=60s "$B/stampede.js" >/dev/null 2>&1 || true
sleep 1; b=$(scans)
echo "$label: seq_scan per DB query=$per, total seq_scan=$((b-a)) → DB queries≈$(( (b-a) / (per>0?per:1) )) over 60s (TTL 10s → expiries≈6)"
