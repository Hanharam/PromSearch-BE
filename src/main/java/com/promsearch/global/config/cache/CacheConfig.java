package com.promsearch.global.config.cache;

import java.time.Duration;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.cache.annotation.EnableCaching;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.redis.cache.RedisCacheConfiguration;
import org.springframework.data.redis.cache.RedisCacheManager;
import org.springframework.data.redis.connection.RedisConnectionFactory;

@EnableCaching
@Configuration(proxyBeanMethods = false)
public class CacheConfig {

    private static final String HOME_PROMPTS_CACHE = "homePrompts";

    @Bean
    @ConditionalOnProperty(name = "spring.cache.type", havingValue = "redis")
    RedisCacheManager redisCacheManager(
            RedisConnectionFactory connectionFactory,
            @Value("${spring.cache.redis.time-to-live:60s}") Duration defaultTtl,
            @Value("${promsearch.cache.home-popular-prompts.ttl-jitter:10s}") Duration ttlJitter
    ) {
        RedisCacheConfiguration defaults = RedisCacheConfiguration.defaultCacheConfig()
                .entryTtl(defaultTtl)
                .disableCachingNullValues();
        RedisCacheConfiguration homePrompts = defaults
                .entryTtl(new JitterTtlFunction(defaultTtl, ttlJitter));

        return RedisCacheManager.builder(connectionFactory)
                .cacheDefaults(defaults)
                .withInitialCacheConfigurations(Map.of(HOME_PROMPTS_CACHE, homePrompts))
                // put/evict를 트랜잭션 커밋 이후에 반영해 커밋 전 데이터가 캐시에 남지 않게 한다.
                .transactionAware()
                .build();
    }
}
