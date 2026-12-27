package com.darbikhir.common.text;

import java.text.Normalizer;
import java.util.Locale;

public final class SearchText {

    private SearchText() {
    }

    /** Lower case, without accents or repeated spaces: "  FÈS  Médina" becomes "fes medina". */
    public static String normalize(String value) {
        if (value == null) {
            return "";
        }
        return Normalizer.normalize(value, Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "")
                .toLowerCase(Locale.ROOT)
                .replaceAll("[\\s'’-]+", " ")
                .trim();
    }
}
