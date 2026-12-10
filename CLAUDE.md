# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository. These rules override generic workflow defaults. Review priorities and severity levels live in [REVIEW.md](REVIEW.md).

Respond in Korean unless code, package names, or technical identifiers require English. Act as a senior Java/Spring collaborator: optimize for reliable paid prompt access, point/unlock consistency, clear domain boundaries, and maintainable Hexagonal Architecture.

## Commands

```bash
./gradlew build                        # what CI runs (build-and-test): compile + all tests, API and worker
./gradlew test                         # API module tests only
./gradlew :worker:test                 # worker module tests only
./gradlew test --tests 'com.promsearch.prompt.application.service.command.PromptCommandServiceTest'
./gradlew test --tests '*PromptCommandServiceTest.methodName'
./gradlew bootRun                      # API, default profile local; loads root .env (explicit env vars win)
./gradlew :worker:bootRun              # image worker, separate JVM, no HTTP port
```

- Local run: `cp .env.example .env` first. The `local` profile expects PostgreSQL and runs Flyway.
- Health check: `GET /test/health-check` returns `OK`.
- Tests use `src/test/resources/application.yaml`:
  - H2 with `ddl-auto: create-drop`
  - Flyway disabled
  - `spring.cache.type: none`
- Because Flyway is off in tests, schema comes from JPA entities. A new `V*__*.sql` migration under `src/main/resources/db/migration` is not exercised by tests.
- CI also enforces `[Type] 한국어 요약` PR titles and `type/#issue-summary` branch names (`.github/workflows/convention.yml`).

## Architecture big picture

- Two Gradle projects:
  - The root project is the API (`promsearch-api.jar`).
  - `worker` (`promsearch-worker.jar`, main class `com.promsearch.worker.PromSearchImageWorkerApplication`) depends on the root project via `implementation project(':')`, so it reuses the API's domain, ports, and JPA entities.
  - Both must point at the same external DB; in-memory H2 is not shared between JVMs.
- Hexagonal layering is per domain (see "Layers" below).
  - Layout rules are enforced by `src/test/java/com/promsearch/architecture/PackageStructureTest.java`.
  - It covers usecase/service folders, persistence types staying in `infrastructure`, request/response DTO split, and auth ports/adapters.
  - Moving or creating classes in the wrong package fails the build.
- Image watermark pipeline (transactional outbox):
  1. Upload completion saves a `PromptImageWatermarkOutbox` row in the same transaction.
  2. `PromptImageWatermarkOutboxScheduler` (`@Scheduled`, in `prompt/infrastructure/messaging/sqs`) claims pending rows and publishes them to SQS.
  3. The worker's `SqsPromptImageWatermarkJobConsumer` long-polls and processes one message at a time:
     - downloads from S3
     - renders the wordmark (`Java2dPromptImageWatermarkRenderer`, tuned by `WATERMARK_*` env vars)
     - uploads the result
     - moves the image `PROCESSING → READY/FAILED`
  4. A message is deleted only after success; failures retry and end in the DLQ.
- Caching (`global/config/cache/CacheConfig`):
  - Redis cache with TTL jitter, active only when `spring.cache.type=redis`.
  - Home feed lists are cached and shared between guests and members.
  - Writes evict the latest-first first page after commit.
  - Benchmarks for this live in `performance/` (k6 script plus SQL explain plans; see `performance/README.md`).
- Secrets never go in yaml. They come from `.env` locally and from GitHub Secrets in deploys.
- Profiles: `application.yaml` holds the shared base, plus `local`, `dev`, `prod`; the worker has its own `application-worker*.yaml`.
- CD deploys only after CI passes on `prod` (see `INFRA_REFERENCE.md`).

## Domains (`com.promsearch.*`)

- `auth`: login, logout, token reissue
- `user`: member info, profile, roles, creator grade, user status
- `prompt`: prompt body, images, tags, search, statistics
- `commerce`: point history, paid prompt unlock, creator rewards
- `community`: comments, likes, bookmarks
- `moderation`: reports, auto-hide, hide/unhide, review policy. Keep it independent; its policy grows fast.
- `tracking`: card click, detail view, copy click event logs
- `admin`: admin API entry points only; delegates to other domains' UseCases
- `common`: `BaseEntity`, shared exceptions, shared S3 storage infrastructure
- `global`: config, security (`JwtAuthenticationFilter`, entry point and access-denied handlers), global exception handling, common response, validation, utils

## Layers

```text
{domain}
├── interfaces                     # Controller, API input/output conversion
│   └── dto/{request,response}     # response DTOs must not depend on request DTOs
├── application
│   ├── usecase                    # inbound UseCase interfaces only
│   │   └── dto                    # Command, Query, Info crossing the UseCase boundary
│   ├── service/{command,query}    # UseCase implementations; command owns transactions
│   └── port/out/{aggregate}       # output ports by aggregate; split load and save
├── domain                         # entities, value objects, domain services, rules
│   ├── enums
│   └── exception
└── infrastructure                 # JWT, OAuth, crypto, SQS, other integrations
    └── persistence                # adapters, Spring Data/QueryDSL repositories, mappers
        └── entity                 # JPA entities, embedded/composite IDs
```

Dependency rules:

- `interfaces` → `application` → `domain` and `application.port.out`. `infrastructure` implements ports.
- `domain` must not depend on Spring, JPA, `application`, `interfaces`, or `infrastructure`.
- `application` must not depend on controllers, request DTOs, or Spring Data repositories.
- Spring Data and QueryDSL repositories stay in `infrastructure.persistence`; services inject ports, not repositories. One adapter may implement several load/save ports of one aggregate.
- Controllers call UseCases, never repositories, and never return JPA entities.
- Convert request DTOs to Command/Query before calling UseCases; build response DTOs from `Info` objects.
- Reference other domains' aggregates by ID, not by object.

## Domain rules

- Paid prompt body exposure is always decided on the server. The client never receives the full `PREMIUM`/`MASTER` body before unlock permission is confirmed.
- `post_unlocks` is the source of truth for paid prompt access.
- Point deduction, unlock creation, and point history creation happen in one transaction.

## Entities and factories

- No setters on domain or JPA entities. Change state through explicit domain methods.
- Block direct construction with private/protected constructors. JPA entities use `@NoArgsConstructor(access = AccessLevel.PROTECTED)` and private builders.
- Create objects through static factories: `create` (new), `of` (from several values), `from` (convert one source), `reconstruct` (rebuild from persisted state).

## Naming

- Domain entity `Prompt`, `PointHistory`; JPA entity `{Domain}JpaEntity`
- UseCase `{Action}{Domain}UseCase`; service `{Domain}Service` or `{Domain}CommandService` / `{Domain}QueryService`
- Ports `Load{Domain}Port`, `Save{Domain}Port`, `{Action}{Domain}Port`
- Controller `{Domain}Controller`; DTOs end in `Request` / `Response`; application results end in `Info`
- Repositories `{Domain}Repository` (Spring Data), `{Domain}QueryRepository` (QueryDSL); adapter `{Domain}PersistenceAdapter`
- Read methods: `get[By]` must exist (throws), `find[By]` returns `Optional`, `list[By]` returns a non-null list, `batchGet[By]` throws on any missing row, `search[By]` for dynamic filters. Spring Data repositories may use standard Spring Data names.

## Testing

- Prefer focused domain and usecase tests; domain tests run without Spring where possible.
- Cover paid prompt masking, point deduction, duplicate unlock prevention, and permission checks.
- Command services use `@Transactional`; query services use `@Transactional(readOnly = true)`.

## Git and PR

- Commit: `<type>: <subject>`; types `feat`, `fix`, `refactor`, `docs`, `test`, `chore`; subject may be Korean.
- Branch: `type/#issue-number-english-summary`, e.g. `feat/#2-entity-config-setting`. Quote it in shell commands because of `#`: `git push -u origin 'feat/#2-entity-config-setting'`.
- PR title: `[Type] 한국어 요약` with `[Feat]`, `[Fix]`, `[Hotfix]`, `[Refactor]`, `[Chore]`, `[Docs]`, `[Test]`.
- Never add AI authorship or `Co-authored-by` trailers referencing AI agents.
- Review is split: run the `pre-pr` skill locally before opening a PR (intent check with full context; a hook blocks `gh pr create` until it has run for the current commit). The context-free bug/security review runs in CI (`.github/workflows/claude-review.yml`) and posts one `<!-- ai-review -->` comment; address it with `pre-pr` part B.
