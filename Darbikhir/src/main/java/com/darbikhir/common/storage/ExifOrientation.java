package com.darbikhir.common.storage;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/** Reads the EXIF orientation (1 to 8) that phones write instead of rotating the pixels. */
final class ExifOrientation {

    static final int NORMAL = 1;

    private static final int ORIENTATION_TAG = 0x0112;

    private ExifOrientation() {
    }

    /** Returns {@link #NORMAL} when the file is not a JPEG or has no valid orientation. */
    static int read(byte[] file) {
        try {
            return find(ByteBuffer.wrap(file));
        } catch (IndexOutOfBoundsException | IllegalArgumentException ex) {
            return NORMAL;
        }
    }

    private static int find(ByteBuffer file) {
        if (file.getShort(0) != (short) 0xFFD8) {
            return NORMAL;
        }
        int position = 2;
        while ((file.get(position) & 0xFF) == 0xFF) {
            int marker = file.get(position + 1) & 0xFF;
            int length = file.getShort(position + 2) & 0xFFFF;
            boolean startOfScan = marker == 0xDA;
            if (startOfScan || length < 2) {
                return NORMAL;
            }
            boolean exif = marker == 0xE1 && length >= 8 && file.getInt(position + 4) == 0x45786966;
            if (exif) {
                return readTiff(file.slice(position + 10, length - 8));
            }
            position += 2 + length;
        }
        return NORMAL;
    }

    private static int readTiff(ByteBuffer tiff) {
        tiff.order(tiff.getShort(0) == 0x4949 ? ByteOrder.LITTLE_ENDIAN : ByteOrder.BIG_ENDIAN);
        int directory = tiff.getInt(4);
        int entries = tiff.getShort(directory) & 0xFFFF;
        for (int i = 0; i < entries; i++) {
            int entry = directory + 2 + i * 12;
            if ((tiff.getShort(entry) & 0xFFFF) == ORIENTATION_TAG) {
                int value = tiff.getShort(entry + 8);
                return value >= 1 && value <= 8 ? value : NORMAL;
            }
        }
        return NORMAL;
    }
}
