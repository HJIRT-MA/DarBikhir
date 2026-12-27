package com.darbikhir.verification.dto;

import com.darbikhir.verification.entity.DocumentKind;
import com.darbikhir.verification.entity.SemsarDocument;

import java.util.UUID;

/** @param available false once the file is deleted */
public record DocumentResponse(UUID id, DocumentKind kind, String contentType, boolean available) {

    static DocumentResponse from(SemsarDocument document) {
        return new DocumentResponse(
                document.getId(), document.getKind(), document.getContentType(), document.getStorageKey() != null);
    }
}
