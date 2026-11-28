package com.promsearch.prompt.application;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.promsearch.prompt.application.service.query.PromptQueryService;
import com.promsearch.prompt.application.usecase.ListHomePromptsUseCase;
import com.promsearch.prompt.application.usecase.dto.HomePromptListInfo;
import com.promsearch.prompt.application.usecase.dto.HomePromptListQuery;
import com.promsearch.prompt.application.usecase.dto.HomePromptSort;
import com.promsearch.prompt.infrastructure.persistence.HomePromptPersistenceAdapter;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cache.CacheManager;
import org.springframework.cache.annotation.EnableCaching;
import org.springframework.cache.concurrent.ConcurrentMapCacheManager;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.util.AopTestUtils;
import org.springframework.test.context.junit.jupiter.SpringExtension;

/** 실제 어댑터 클래스의 @Cacheable 설정을 Mockito 대역 위에서 검증 */
@ExtendWith(SpringExtension.class)
@ContextConfiguration(classes = PromptPopularCacheTest.CacheTestConfig.class)
class PromptPopularCacheTest {

    @Autowired
    private ListHomePromptsUseCase promptQueryService;

    @Autowired
    private HomePromptPersistenceAdapter reader;

    @Autowired
    private CacheManager cacheManager;

    /** 캐시 프록시 뒤의 실제 mock. verify는 프록시를 거치지 않게 이 객체에 한다. */
    private HomePromptPersistenceAdapter target;

    @BeforeEach
    void setUp() {
        target = AopTestUtils.getUltimateTargetObject(reader);
        clearInvocations(target);
        cacheManager.getCacheNames().forEach(name -> cacheManager.getCache(name).clear());
    }

    @Test
    void guestAndMemberPopularRequestsShareCache() {
        promptQueryService.listPopularPrompts(HomePromptListQuery.popular(null, 0, 12));
        promptQueryService.listPopularPrompts(HomePromptListQuery.popular(1L, 0, 12));

        verify(target, times(1)).listPopularPrompts(any());
    }

    @Test
    void unfilteredLatestRequestsShareCache() {
        promptQueryService.listPrompts(latest(null));
        promptQueryService.listPrompts(latest(2L));

        verify(target, times(1)).listPrompts(any());
    }

    @Test
    void filteredRequestsBypassCache() {
        HomePromptListQuery filtered = HomePromptListQuery.filtered(
                null, null, List.of(), List.of(), List.of(), "keyword", HomePromptSort.LATEST, 0, 12
        );

        promptQueryService.listPrompts(filtered);
        promptQueryService.listPrompts(filtered);

        verify(target, times(2)).listPrompts(any());
    }

    private static HomePromptListQuery latest(Long viewerUserId) {
        return HomePromptListQuery.filtered(
                viewerUserId, null, List.of(), List.of(), List.of(), null, HomePromptSort.LATEST, 0, 12
        );
    }

    @Configuration(proxyBeanMethods = false)
    @EnableCaching(proxyTargetClass = true) // 운영의 Spring Boot 기본값(CGLIB 프록시)과 같게 맞춘다
    static class CacheTestConfig {

        @Bean
        CacheManager cacheManager() {
            return new ConcurrentMapCacheManager(HomePromptPersistenceAdapter.HOME_PROMPTS_CACHE);
        }

        @Bean
        HomePromptPersistenceAdapter homePromptReader() {
            HomePromptPersistenceAdapter reader = mock(HomePromptPersistenceAdapter.class);
            when(reader.listPrompts(any())).thenAnswer(invocation -> empty(invocation.getArgument(0)));
            when(reader.listPopularPrompts(any())).thenAnswer(invocation -> empty(invocation.getArgument(0)));
            when(reader.listViewerInteractions(any(), anyList())).thenReturn(Map.of());
            return reader;
        }

        @Bean
        PromptQueryService promptQueryService(HomePromptPersistenceAdapter reader) {
            return new PromptQueryService(reader, null);
        }

        private static HomePromptListInfo empty(HomePromptListQuery query) {
            return new HomePromptListInfo(List.of(), query.page(), query.size(), 0, false);
        }
    }
}
