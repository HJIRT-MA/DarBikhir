package com.darbikhir.common.storage;

import org.springframework.core.io.Resource;

public interface FileStorageService {

    /**
     * Stores the content under a generated name. When called inside a transaction that rolls back,
     * the file is removed again, so the disk never keeps files that the database does not know.
     *
     * @return the key to load or delete the file later
     */
    String store(byte[] content, String folder, String extension);

    Resource load(String storageKey);

    /** Deletes the file once the current transaction is committed, or immediately without a transaction. */
    void delete(String storageKey);
}
