package com.promsearch.prompt.application.usecase.dto;

import java.io.Serializable;

public record HomePromptStatisticsInfo(
        long viewCount,
        long likeCount,
        long commentCount,
        long copyCount
) implements Serializable {
}
