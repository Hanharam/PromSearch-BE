package com.promsearch.prompt.application.usecase.dto;

import com.promsearch.prompt.domain.enums.TagType;
import java.io.Serializable;

public record HomePromptTagInfo(
        Long tagId,
        TagType tagType,
        String name
) implements Serializable {
}
