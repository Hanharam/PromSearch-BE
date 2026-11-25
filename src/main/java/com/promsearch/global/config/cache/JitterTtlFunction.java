package com.promsearch.global.config.cache;

import java.time.Duration;
import java.util.concurrent.ThreadLocalRandom;
import org.springframework.data.redis.cache.RedisCacheWriter;

final class JitterTtlFunction implements RedisCacheWriter.TtlFunction {

    private final long minimumTtlMillis;
    private final long maximumTtlMillis;

    JitterTtlFunction(Duration ttl, Duration jitter) {
        if (ttl.isZero() || ttl.isNegative()) {
            throw new IllegalArgumentException("Cache TTL must be positive");
        }
        if (jitter.isNegative() || jitter.compareTo(ttl) >= 0) {
            throw new IllegalArgumentException("Cache TTL jitter must be non-negative and smaller than TTL");
        }

        this.minimumTtlMillis = ttl.minus(jitter).toMillis();
        this.maximumTtlMillis = ttl.plus(jitter).toMillis();
    }

    @Override
    public Duration getTimeToLive(Object key, Object value) {
        long ttlMillis = ThreadLocalRandom.current()
                .nextLong(minimumTtlMillis, maximumTtlMillis + 1);
        return Duration.ofMillis(ttlMillis);
    }
}
