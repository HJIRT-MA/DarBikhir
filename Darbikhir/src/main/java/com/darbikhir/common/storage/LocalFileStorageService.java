package com.darbikhir.common.storage;

import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.config.AppProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;

@Service
public class LocalFileStorageService implements FileStorageService {

    private static final Logger log = LoggerFactory.getLogger(LocalFileStorageService.class);

    private final Path root;

    public LocalFileStorageService(AppProperties appProperties) {
        this.root = Path.of(appProperties.getStorage().getLocalRoot()).toAbsolutePath().normalize();
    }

    @Override
    public String store(byte[] content, String folder, String extension) {
        String storageKey = folder + "/" + UUID.randomUUID() + "." + extension;
        Path target = resolve(storageKey);
        try {
            Files.createDirectories(target.getParent());
            Files.write(target, content);
        } catch (IOException ex) {
            throw new UncheckedIOException("Failed to store file " + storageKey, ex);
        }
        onTransactionEnd(TransactionSynchronization.STATUS_ROLLED_BACK, target);
        return storageKey;
    }

    @Override
    public Resource load(String storageKey) {
        Path file = resolve(storageKey);
        if (!Files.isReadable(file)) {
            throw new ResourceNotFoundException("File not found");
        }
        return new FileSystemResource(file);
    }

    @Override
    public void delete(String storageKey) {
        Path file = resolve(storageKey);
        if (!onTransactionEnd(TransactionSynchronization.STATUS_COMMITTED, file)) {
            deleteQuietly(file);
        }
    }

    private boolean onTransactionEnd(int expectedStatus, Path fileToDelete) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            return false;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int status) {
                if (status == expectedStatus) {
                    deleteQuietly(fileToDelete);
                }
            }
        });
        return true;
    }

    private Path resolve(String storageKey) {
        Path file = root.resolve(storageKey).normalize();
        if (!file.startsWith(root)) {
            throw new IllegalArgumentException("Storage key points outside the storage folder");
        }
        return file;
    }

    private void deleteQuietly(Path file) {
        try {
            Files.deleteIfExists(file);
        } catch (IOException ex) {
            log.warn("Could not delete stored file {}", file, ex);
        }
    }
}
