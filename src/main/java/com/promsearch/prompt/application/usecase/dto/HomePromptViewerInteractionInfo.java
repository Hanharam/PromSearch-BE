package com.promsearch.prompt.application.usecase.dto;

import java.io.Serializable;

public record HomePromptViewerInteractionInfo(
        boolean liked,
        boolean bookmarked
) implements Serializable {

    public static HomePromptViewerInteractionInfo none() {
        return new HomePromptViewerInteractionInfo(false, false);
    }
}
