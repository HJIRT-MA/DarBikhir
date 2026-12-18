package com.darbikhir.common.storage;

import org.springframework.core.io.Resource;
import org.springframework.web.multipart.MultipartFile;

import java.util.Set;

public interface FileStorageService {

    StoredFile store(MultipartFile file, String folder, Set<String> allowedContentTypes);

    Resource loadAsResource(String storageKey);

    void deleteIfExists(String storageKey);

    record StoredFile(String storageKey, String safeFilename, String contentType, long sizeBytes) {
    }
}
