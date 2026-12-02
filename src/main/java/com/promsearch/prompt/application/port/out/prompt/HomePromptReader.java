package com.promsearch.prompt.application.port.out.prompt;

import com.promsearch.prompt.application.usecase.dto.HomePromptListInfo;
import com.promsearch.prompt.application.usecase.dto.HomePromptListQuery;
import com.promsearch.prompt.application.usecase.dto.HomePromptViewerInteractionInfo;
import java.util.List;
import java.util.Map;

public interface HomePromptReader {

    HomePromptListInfo listPrompts(HomePromptListQuery query);

    HomePromptListInfo listPopularPrompts(HomePromptListQuery query);

    HomePromptListInfo listJobPrompts(HomePromptListQuery query);

    /** 프롬프트별 로그인 사용자의 좋아요·북마크 여부. 상호작용이 없는 프롬프트는 결과에 없다. */
    Map<Long, HomePromptViewerInteractionInfo> listViewerInteractions(Long viewerUserId, List<Long> promptIds);
}
