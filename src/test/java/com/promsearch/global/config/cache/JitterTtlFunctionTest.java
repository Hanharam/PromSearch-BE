package com.promsearch.global.config.cache;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Duration;
import java.util.HashSet;
import java.util.Set;
import org.junit.jupiter.api.Test;

class JitterTtlFunctionTest {

    @Test
    void createsTtlWithinConfiguredJitterRange() {
        JitterTtlFunction function = new JitterTtlFunction(
                Duration.ofSeconds(60),
                Duration.ofSeconds(10)
        );
        Set<Duration> generatedTtls = new HashSet<>();

        for (int index = 0; index < 100; index++) {
            generatedTtls.add(function.getTimeToLive("key-" + index, "value"));
        }

        assertThat(generatedTtls)
                .allMatch(ttl -> ttl.compareTo(Duration.ofSeconds(50)) >= 0)
                .allMatch(ttl -> ttl.compareTo(Duration.ofSeconds(70)) <= 0)
                .hasSizeGreaterThan(1);
    }

    @Test
    void rejectsJitterThatCanCreateNonPositiveTtl() {
        assertThatThrownBy(() -> new JitterTtlFunction(
                Duration.ofSeconds(60),
                Duration.ofSeconds(60)
        )).isInstanceOf(IllegalArgumentException.class);
    }
}
