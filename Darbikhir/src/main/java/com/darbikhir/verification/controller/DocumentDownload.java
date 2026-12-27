package com.darbikhir.verification.controller;

import com.darbikhir.verification.dto.DocumentFile;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;

/** Private documents are never cached, and never displayed as a page of this server. */
final class DocumentDownload {

    private DocumentDownload() {
    }

    static ResponseEntity<Resource> of(DocumentFile file) {
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(file.contentType()))
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().build().toString())
                .cacheControl(CacheControl.noStore())
                .body(file.content());
    }
}
