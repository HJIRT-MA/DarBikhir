package com.darbikhir.common.storage;

import com.darbikhir.common.exception.BadRequestException;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.util.regex.MatchResult;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Checks an uploaded document. Images are decoded and encoded again; a PDF is stored as it is, after a
 * simple check that refuses visible scripts, automatic actions and attachments. It does not replace an antivirus.
 */
@Component
public class DocumentProcessor {

    private static final Pattern ESCAPED_CHARACTER = Pattern.compile("#([0-9A-Fa-f]{2})");
    private static final Pattern ACTIVE_CONTENT =
            Pattern.compile("/(JavaScript|Launch|EmbeddedFiles?|RichMedia)(?![A-Za-z0-9])");
    /**
     * Two letters also appear by chance in compressed images, so /JS and /AA only count with their value: a
     * text, a dictionary or a reference. /OpenAction is common and harmless when it only gives the first page
     * to show, as in [1 0 R /Fit]; any other form can run something.
     */
    private static final Pattern AUTOMATIC_ACTION = Pattern.compile(
            "/JS[\\s\\x00]*(\\(|<|\\d+\\s+\\d+\\s+R)"
                    + "|/AA[\\s\\x00]*(<<|\\d+\\s+\\d+\\s+R)"
                    + "|/OpenAction(?![A-Za-z0-9])(?![\\s\\x00]*\\[)");
    private static final int TAIL_LENGTH = 1024;

    private final PhotoProcessor photoProcessor;

    public DocumentProcessor(PhotoProcessor photoProcessor) {
        this.photoProcessor = photoProcessor;
    }

    public Document process(byte[] upload) {
        // One byte gives one character, so binary content is never lost.
        String text = new String(upload, StandardCharsets.ISO_8859_1);
        if (!text.startsWith("%PDF-")) {
            return new Document(
                    photoProcessor.toCleanJpeg(upload), PhotoProcessor.CONTENT_TYPE, PhotoProcessor.EXTENSION);
        }
        if (!text.substring(Math.max(0, text.length() - TAIL_LENGTH)).contains("%%EOF")) {
            throw new BadRequestException("The PDF file is incomplete");
        }
        // A PDF name can hide its letters: /J#61vaScript means /JavaScript.
        String names = ESCAPED_CHARACTER.matcher(text).replaceAll(DocumentProcessor::unescape);
        if (ACTIVE_CONTENT.matcher(names).find() || AUTOMATIC_ACTION.matcher(names).find()) {
            throw new BadRequestException("PDF files with scripts or attachments are not accepted");
        }
        return new Document(upload, "application/pdf", "pdf");
    }

    private static String unescape(MatchResult match) {
        return Matcher.quoteReplacement(
                String.valueOf((char) Integer.parseInt(match.group(1), 16)));
    }

    public record Document(byte[] content, String contentType, String extension) {
    }
}
