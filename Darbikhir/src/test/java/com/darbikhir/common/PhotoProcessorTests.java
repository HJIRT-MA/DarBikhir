package com.darbikhir.common;

import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.storage.PhotoProcessor;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.support.TestImages;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.awt.Color;
import java.awt.image.BufferedImage;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class PhotoProcessorTests {

    private final PhotoProcessor processor = new PhotoProcessor();

    @Test
    void largePhotosAreReducedAndConvertedToJpeg() throws Exception {
        BufferedImage result = TestImages.decode(processor.toCleanJpeg(TestImages.png(4000, 2000)));

        assertThat(result.getWidth()).isEqualTo(1600);
        assertThat(result.getHeight()).isEqualTo(800);
    }

    @Test
    void metadataSuchAsGpsPositionIsRemoved() throws Exception {
        byte[] upload = TestImages.jpegWithExif(60, 40, 1, "GPS 33.5731,-7.5898");
        assertThat(new String(upload, StandardCharsets.ISO_8859_1)).contains("Exif", "33.5731");

        byte[] result = processor.toCleanJpeg(upload);

        assertThat(new String(result, StandardCharsets.ISO_8859_1)).doesNotContain("Exif", "33.5731");
    }

    /** The source is red in its top left corner; the table gives where this corner must be displayed. */
    @ParameterizedTest
    @CsvSource({
            "1, 80, 40, left, top", "2, 80, 40, right, top", "3, 80, 40, right, bottom", "4, 80, 40, left, bottom",
            "5, 40, 80, left, top", "6, 40, 80, right, top", "7, 40, 80, right, bottom", "8, 40, 80, left, bottom"
    })
    void phoneOrientationIsApplied(int orientation, int width, int height, String side, String edge) throws Exception {
        byte[] upload = TestImages.jpegWithExif(80, 40, orientation, "");

        BufferedImage result = TestImages.decode(processor.toCleanJpeg(upload));

        assertThat(result.getWidth()).isEqualTo(width);
        assertThat(result.getHeight()).isEqualTo(height);
        int x = side.equals("left") ? 6 : width - 7;
        int y = edge.equals("top") ? 6 : height - 7;
        Color corner = new Color(result.getRGB(x, y));
        assertThat(corner.getRed()).isGreaterThan(180);
        assertThat(corner.getBlue()).isLessThan(90);
        Color opposite = new Color(result.getRGB(width - 1 - x, height - 1 - y));
        assertThat(opposite.getBlue()).isGreaterThan(180);
    }

    @Test
    void filesThatAreNotImagesAreRejected() throws Exception {
        byte[] png = TestImages.png(50, 50);

        assertThatThrownBy(() -> processor.toCleanJpeg("<script>alert(1)</script>".getBytes(StandardCharsets.UTF_8)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> processor.toCleanJpeg(new byte[0])).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> processor.toCleanJpeg(Arrays.copyOf(png, 40)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> processor.toCleanJpeg(TestImages.encode(new BufferedImage(9, 9, 1), "gif")))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void imagesDescribingHugeDimensionsAreRejectedBeforeDecoding() throws Exception {
        assertThatThrownBy(() -> processor.toCleanJpeg(TestImages.pngClaiming(60000, 60000)))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("dimensions");
    }

    @Test
    void searchTextIgnoresCaseAccentsAndSeparators() {
        assertThat(SearchText.normalize("  FÈS   Médina ")).isEqualTo("fes medina");
        assertThat(SearchText.normalize("Aït-Melloul")).isEqualTo(SearchText.normalize("ait melloul"));
        assertThat(SearchText.normalize(null)).isEmpty();
    }
}
