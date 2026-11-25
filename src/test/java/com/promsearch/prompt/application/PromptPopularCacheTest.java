package com.promsearch.prompt.application;

import static org.assertj.core.api.Assertions.assertThat;

import com.promsearch.prompt.application.port.out.prompt.HomePromptReader;
import com.promsearch.prompt.application.service.query.PromptQueryService;
import com.promsearch.prompt.application.usecase.ListHomePromptsUseCase;
import com.promsearch.prompt.application.usecase.dto.HomePromptListInfo;
import com.promsearch.prompt.application.usecase.dto.HomePromptListQuery;
import java.util.List;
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
import org.springframework.test.context.junit.jupiter.SpringExtension;

@ExtendWith(SpringExtension.class)
@ContextConfiguration(classes = PromptPopularCacheTest.CacheTestConfig.class)
class PromptPopularCacheTest {

    @Autowired
    private ListHomePromptsUseCase promptQueryService;

    @Autowired
    private CountingHomePromptReader homePromptReader;

    @Autowired
    private CacheManager cacheManager;

    @BeforeEach
    void setUp() {
        homePromptReader.reset();
        cacheManager.getCacheNames().forEach(name -> cacheManager.getCache(name).clear());
    }

    @Test
    void guestPopularRequestsSharePageCache() {
        HomePromptListQuery query = HomePromptListQuery.popular(null, 0, 12);

        promptQueryService.listPopularPrompts(query);
        promptQueryService.listPopularPrompts(query);

        assertThat(homePromptReader.popularReads()).isEqualTo(1);
    }

    @Test
    void authenticatedPopularRequestsBypassSharedCache() {
        HomePromptListQuery query = HomePromptListQuery.popular(1L, 0, 12);

        promptQueryService.listPopularPrompts(query);
        promptQueryService.listPopularPrompts(query);

        assertThat(homePromptReader.popularReads()).isEqualTo(2);
    }

    @Configuration(proxyBeanMethods = false)
    @EnableCaching
    static class CacheTestConfig {

        @Bean
        CacheManager cacheManager() {
            return new ConcurrentMapCacheManager("homePopularPrompts");
        }

        @Bean
        CountingHomePromptReader homePromptReader() {
            return new CountingHomePromptReader();
        }

        @Bean
        PromptQueryService promptQueryService(CountingHomePromptReader reader) {
            return new PromptQueryService(reader, null);
        }
    }

    static class CountingHomePromptReader implements HomePromptReader {

        private int popularReads;

        @Override
        public HomePromptListInfo listPrompts(HomePromptListQuery query) {
            return empty(query);
        }

        @Override
        public HomePromptListInfo listPopularPrompts(HomePromptListQuery query) {
            popularReads++;
            return empty(query);
        }

        @Override
        public HomePromptListInfo listJobPrompts(HomePromptListQuery query) {
            return empty(query);
        }

        int popularReads() {
            return popularReads;
        }

        void reset() {
            popularReads = 0;
        }

        private HomePromptListInfo empty(HomePromptListQuery query) {
            return new HomePromptListInfo(List.of(), query.page(), query.size(), 0, false);
        }
    }
}
