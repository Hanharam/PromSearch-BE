#!/usr/bin/env bash
# usage: app.sh start <cache:none|redis> [ttl] [jitter] | stop
set -euo pipefail
B="$(cd "$(dirname "$0")" && pwd)"; REPO=$HOME/Desktop/PromSearch-BE
if [[ "$1" == stop ]]; then
  [[ -f $B/app.pid ]] && kill "$(cat $B/app.pid)" 2>/dev/null || true
  for i in $(seq 1 30); do lsof -nP -iTCP:8080 -sTCP:LISTEN >/dev/null 2>&1 || exit 0; sleep 1; done; exit 0
fi
cache=$2; ttl=${3:-60s}; jitter=${4:-10s}
PGPW=$(docker inspect promsearch-perf-db --format '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^POSTGRES_PASSWORD=//p')
cd "$REPO"
SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5433/promsearch_perf_1m \
SPRING_DATASOURCE_USERNAME=promsearch SPRING_DATASOURCE_PASSWORD="$PGPW" \
SPRING_FLYWAY_ENABLED=false SPRING_CACHE_TYPE=$cache REDIS_HOST=localhost REDIS_PORT=6379 \
POPULAR_PROMPT_CACHE_TTL=$ttl POPULAR_PROMPT_CACHE_TTL_JITTER=$jitter \
HIBERNATE_SHOW_SQL=false HIBERNATE_FORMAT_SQL=false LOGGING_HIBERNATE_SQL_LEVEL=${SQL_LOG:-WARN} \
LOGGING_HIBERNATE_BIND_LEVEL=WARN LOGGING_APP_LEVEL=INFO SWAGGER_ENABLE=false \
nohup java -jar "${JAR:-$(ls build/libs/*.jar | grep -v plain | head -1)}" > "$B/app.log" 2>&1 &
echo $! > "$B/app.pid"
for i in $(seq 1 90); do
  code=$(curl -s -o /dev/null -w '%{http_code}' 'http://localhost:8080/api/v1/home/prompts/popular?page=0&size=12' || true)
  [[ "$code" == 200 ]] && { echo "app up (cache=$cache ttl=$ttl jitter=$jitter)"; exit 0; }
  sleep 2
done
echo "app failed to start"; tail -40 "$B/app.log"; exit 1
