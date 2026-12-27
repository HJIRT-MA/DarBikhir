package com.darbikhir.common;

import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.storage.DocumentProcessor;
import com.darbikhir.common.storage.PhotoProcessor;
import com.darbikhir.support.TestDocuments;
import com.darbikhir.support.TestImages;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.nio.charset.StandardCharsets;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class DocumentProcessorTests {

    private final DocumentProcessor processor = new DocumentProcessor(new PhotoProcessor());

    @Test
    void aPdfIsKeptAsItIs() {
        byte[] pdf = TestDocuments.pdf("/Type /Catalog");
        DocumentProcessor.Document document = processor.process(pdf);
        assertThat(document.contentType()).isEqualTo("application/pdf");
        assertThat(document.extension()).isEqualTo("pdf");
        assertThat(document.content()).isEqualTo(pdf);
    }

    @Test
    void anImageLosesItsMetadata() throws Exception {
        byte[] photo = TestImages.jpegWithExif(60, 40, 1, "GPS 33.58 -7.62");
        DocumentProcessor.Document document = processor.process(photo);
        assertThat(document.contentType()).isEqualTo("image/jpeg");
        assertThat(new String(document.content(), StandardCharsets.ISO_8859_1)).doesNotContain("GPS");
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "/S /JavaScript /JS (app.alert(1))", "/S /J#61vaScript", "/S /Launch /F (cmd.exe)",
            "/Names << /EmbeddedFiles 3 0 R >>", "/Subtype /RichMedia"})
    void aPdfWithActiveContentIsRefused(String content) {
        assertThatThrownBy(() -> processor.process(TestDocuments.pdf(content)))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void otherFilesAreRefused() {
        byte[] incomplete = "%PDF-1.7\n1 0 obj".getBytes(StandardCharsets.US_ASCII);
        byte[] page = "<html><script>alert(1)</script></html>".getBytes(StandardCharsets.US_ASCII);
        byte[] disguised = ("<script></script>" + new String(TestDocuments.pdf(""), StandardCharsets.US_ASCII))
                .getBytes(StandardCharsets.US_ASCII);
        for (byte[] file : new byte[][]{incomplete, page, disguised, new byte[0]}) {
            assertThatThrownBy(() -> processor.process(file)).isInstanceOf(BadRequestException.class);
        }
    }
}
