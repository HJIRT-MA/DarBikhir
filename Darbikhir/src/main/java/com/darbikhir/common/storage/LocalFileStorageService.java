package com.darbikhir.common.storage;

import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.config.AppProperties;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.net.MalformedURLException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Service
public class LocalFileStorageService implements FileStorageService {

    private final Path rootLocation;
    private final long maxFileSizeBytes;

    public LocalFileStorageService(AppProperties appProperties) {
        this.rootLocation = Paths.get(appProperties.getStorage().getLocalRoot()).toAbsolutePath().normalize();
        this.maxFileSizeBytes = appProperties.getStorage().getMaxFileSizeBytes();
    }

    @Override
    public StoredFile store(MultipartFile file, String folder, Set<String> allowedContentTypes) {
        if (file == null || file.isEmpty()) {
            throw new BadRequestException("File must not be empty");
        }
        if (file.getSize() > maxFileSizeBytes) {
            throw new BadRequestException("File size exceeds allowed limit of " + maxFileSizeBytes + " bytes");
        }
        String contentType = file.getContentType() != null
                ? file.getContentType().toLowerCase(Locale.ROOT)
                : "";
        if (!allowedContentTypes.contains(contentType)) {
            throw new BadRequestException("Unsupported file content type: " + contentType);
        }

        String sanitizedFolder = sanitizeFolder(folder);
        String extension = resolveSafeExtension(file.getOriginalFilename(), contentType);
        String generatedName = UUID.randomUUID() + extension;
        String storageKey = sanitizedFolder + "/" + generatedName;

        Path targetDir = rootLocation.resolve(sanitizedFolder).normalize();
        Path targetFile = targetDir.resolve(generatedName).normalize();
        if (!targetFile.startsWith(rootLocation)) {
            throw new BadRequestException("Invalid storage path");
        }

        try {
            Files.createDirectories(targetDir);
            try (InputStream inputStream = file.getInputStream()) {
                Files.copy(inputStream, targetFile, StandardCopyOption.REPLACE_EXISTING);
            }
            return new StoredFile(storageKey, generatedName, contentType, file.getSize());
        } catch (IOException ex) {
            throw new IllegalStateException("Failed to store file safely", ex);
        }
    }

    @Override
    public Resource loadAsResource(String storageKey) {
        Path file = rootLocation.resolve(storageKey).normalize();
        if (!file.startsWith(rootLocation) || !Files.exists(file)) {
            throw new ResourceNotFoundException("Stored file not found");
        }
        try {
            Resource resource = new UrlResource(file.toUri());
            if (!resource.exists() || !resource.isReadable()) {
                throw new ResourceNotFoundException("Stored file is not readable");
            }
            return resource;
        } catch (MalformedURLException ex) {
            throw new ResourceNotFoundException("Stored file not found");
        }
    }

    @Override
    public void deleteIfExists(String storageKey) {
        if (!StringUtils.hasText(storageKey)) {
            return;
        }
        Path file = rootLocation.resolve(storageKey).normalize();
        if (file.startsWith(rootLocation)) {
            try {
                Files.deleteIfExists(file);
            } catch (IOException ignored) {
            }
        }
    }

    private String sanitizeFolder(String folder) {
        String cleaned = folder == null ? "misc" : folder.replaceAll("[^a-zA-Z0-9/_-]", "");
        cleaned = cleaned.replaceAll("\\.\\.+", "");
        return StringUtils.hasText(cleaned) ? cleaned : "misc";
    }

    private String resolveSafeExtension(String originalFilename, String contentType) {
        return switch (contentType) {
            case "image/jpeg" -> ".jpg";
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            case "application/pdf" -> ".pdf";
            default -> {
                String ext = StringUtils.getFilenameExtension(originalFilename);
                yield StringUtils.hasText(ext) ? "." + ext.replaceAll("[^a-zA-Z0-9]", "") : "";
            }
        };
    }
}
