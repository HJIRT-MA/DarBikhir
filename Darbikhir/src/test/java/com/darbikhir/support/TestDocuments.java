package com.darbikhir.support;

import java.nio.charset.StandardCharsets;

public final class TestDocuments {

    private TestDocuments() {
    }

    /** A small PDF whose first object holds the given entries. */
    public static byte[] pdf(String entries) {
        return ("%PDF-1.7\n1 0 obj\n<< " + entries + " >>\nendobj\ntrailer\n<< /Root 1 0 R >>\n%%EOF\n")
                .getBytes(StandardCharsets.US_ASCII);
    }
}
