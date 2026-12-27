package com.darbikhir.verification.dto;

import org.springframework.core.io.Resource;

public record DocumentFile(Resource content, String contentType) {
}
