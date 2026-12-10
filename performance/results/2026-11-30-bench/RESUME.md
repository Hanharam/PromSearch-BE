# 2026-11-30 홈 인기 목록 벤치마크 (중단 지점)

## 조건
- DB: promsearch-perf-db (5433, promsearch_perf_1m, posts 100만/공개 60만), Redis: promsearch-perf-redis
- k6: performance/popular-prompts.js, page 0 70% / 1~3 각 10%, constant-arrival-rate, warmup 15s, 1분
- 코드: PR #6 브랜치(전체 count(*)) — 아래 결과

## 결과 (전체 count 기준)
| 단계 | RPS | avg | p95 | p99 | max | 실패 |
|---|---|---|---|---|---|---|
| no-index | 10 | 185ms | 226ms | 518ms | 1013ms | 0% |
| no-index | 50 | 3182ms | 4227ms | 4590ms | 4996ms | 74.5% (커넥션 획득 타임아웃) |
| index | 10 | 103ms | 171ms | 542ms | 938ms | 0% |
| index | 50 | 3135ms | 3693ms | 3760ms | 3857ms | 50.8% |
| redis | 10 | 9ms | 11ms | 18ms | 162ms | 0% |
| redis | 50 | (중단) | | | | |

EXPLAIN(인덱스 단계): 목록 11ms(인기순 인덱스로 101행), count 84ms(Parallel Seq Scan 60만 행) → count가 병목.

## 다음
1. PR #6 + PR #8 합친 코드로 처음부터 재측정 (no-index → index → redis, 10/50 RPS)
   - 합친 jar 다시 만들기: git worktree add <dir> 'refactor/#5-home-feed-shared-cache' --detach && git merge 'refactor/#7-cap-home-list-window' && ./gradlew :bootJar
   - JAR=<그 jar> ./app.sh start none|redis [ttl] [jitter]  (app.sh 안의 B 경로는 이 폴더 기준으로 동작)
2. 스탬피드: no-index + redis, TTL 10s / jitter 0, page 0만 100 RPS → 초당 keyspace_misses 타임라인, 이후 sync=true 비교

## 재측정 (PR #6 + PR #8 상한 count) — 2026-11-30 00:40
| 단계 | 10 RPS avg / p95 | 50 RPS avg / p95 / 실패 |
|---|---|---|
| no-index + 상한 count | 72 / 76ms | 3088 / 3617ms / 37.9% |
| index + 상한 count | 17 / 21ms | 9 / 12ms / 0% |
| redis + 상한 count | 8.6 / 10ms | 3.4 / 5.2ms / 0% (hit 4492, miss 12) |

## 스탬피드 (no-index, TTL 10s, jitter 0, page 0만 100 RPS 60s, DB 조회는 Hibernate SQL 로그로 계수)
| 설정 | DB를 친 요청(60s) | 만료당 | p99 |
|---|---|---|---|
| 기본 @Cacheable | 67 | 5~10 | 92.9ms |
| sync=true (nonLocking writer) | 64 | 4~10 | 70.8ms |
| sync=true + lockingRedisCacheWriter | 6 | 1 | 15.6ms |
원인: Spring Data Redis 3.5 RedisCache.get(key, loader)는 RedisCacheWriter에 위임하고, 기본 nonLocking writer는 락 없이 get→load→put. 락은 lockingRedisCacheWriter일 때만.
주의: lockingRedisCacheWriter 락은 캐시 이름 단위(키 단위 아님), 기본 락 TTL 없음 → 락 TTL 설정 필요.
