# 인기 프롬프트 성능 비교

동일한 인기 목록 API를 `no-index`, `index`, `redis` 세 단계로 비교한다.

## 공통 조건

- API: `GET /api/v1/home/prompts/popular?page={0..3}&size=12`
- 요청 분포: 0페이지 70%, 1~3페이지 각 10%
- 기본 부하: 50 RPS, 5분, 단계별 3회
- 요청 수: 회당 15,000건, 단계별 45,000건, 전체 135,000건
- 기록 지표: avg, median, p90, p95, p99, max, 오류율, dropped iterations

실제 부하 측정 전에는 SQL 출력과 바인딩 로그를 비활성화한다.

```dotenv
HIBERNATE_SHOW_SQL=false
HIBERNATE_FORMAT_SQL=false
LOGGING_HIBERNATE_SQL_LEVEL=WARN
LOGGING_HIBERNATE_BIND_LEVEL=WARN
```

각 단계의 실제 PostgreSQL 실행 계획은 다음 명령으로 함께 남긴다.

```bash
docker exec -i promsearch-perf-db \
  psql -U promsearch -d promsearch_perf_1m \
  < performance/sql/explain-popular.sql
```

## 1. 노 인덱스

성능 실험 DB에서만 실행한다.

```bash
docker exec -i promsearch-perf-db \
  psql -U promsearch -d promsearch_perf_1m \
  < performance/sql/no-index.sql
```

캐시를 끈 상태로 애플리케이션을 재시작한다. 벤치마크 중에는 Flyway를 꺼서 V6 마이그레이션이
`no-index` 단계의 인덱스를 다시 생성하지 않게 한다. 세 단계 모두 인덱스 상태는 위 SQL로만 바꾼다.

```bash
SPRING_FLYWAY_ENABLED=false \
SPRING_CACHE_TYPE=none \
./gradlew bootRun
```

다른 터미널에서 측정한다.

```bash
performance/run-popular-benchmark.sh no-index
```

## 2. 인기순 인덱스

```bash
docker exec -i promsearch-perf-db \
  psql -U promsearch -d promsearch_perf_1m \
  < performance/sql/popular-index.sql
```

캐시는 계속 끈 상태로 재시작한다.

```bash
SPRING_FLYWAY_ENABLED=false \
SPRING_CACHE_TYPE=none \
./gradlew bootRun
```

다른 터미널에서 측정한다.

```bash
performance/run-popular-benchmark.sh index
```

## 3. Redis

인덱스는 유지하고 전용 Redis를 실행한다.

```bash
docker compose -f performance/compose.redis.yaml up -d
```

Redis 캐시를 활성화해 애플리케이션을 재시작한다.

```bash
SPRING_CACHE_TYPE=redis \
SPRING_FLYWAY_ENABLED=false \
REDIS_HOST=localhost \
REDIS_PORT=6379 \
POPULAR_PROMPT_CACHE_TTL=60s \
POPULAR_PROMPT_CACHE_TTL_JITTER=10s \
./gradlew bootRun
```

전용 성능 Redis의 기존 캐시를 비우고 측정한다. 공식 측정은 스크립트의 30초 워밍업 이후 시작되므로 warm-cache 결과다.

```bash
docker exec promsearch-perf-redis redis-cli FLUSHDB
performance/run-popular-benchmark.sh redis
```

Redis 적중 여부는 측정 전후 다음 값의 차이로 확인한다.

```bash
docker exec promsearch-perf-redis redis-cli INFO stats \
  | grep -E 'keyspace_hits|keyspace_misses'
```

결과 JSON은 `performance/results/`에 단계와 반복 회차별로 저장된다.

## 빠른 검증과 본 실험

먼저 10 RPS, 1분으로 스크립트와 환경을 검증한다.

```bash
RATE=10 DURATION=1m REPEATS=1 performance/run-popular-benchmark.sh no-index
```

본 실험은 기본값인 50 RPS, 5분, 3회 반복을 사용한다. 로컬 장비에서 50 RPS를 안정적으로 달성한 뒤 100 RPS 실험을 별도로 추가한다.

```bash
RATE=100 DURATION=5m REPEATS=3 performance/run-popular-benchmark.sh redis
```
