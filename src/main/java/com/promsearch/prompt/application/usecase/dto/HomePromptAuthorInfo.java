package com.promsearch.prompt.application.usecase.dto;

import java.io.Serializable;

public record HomePromptAuthorInfo(
        Long userId,
        String nickname,
        String profileImageUrl
) implements Serializable {
}
