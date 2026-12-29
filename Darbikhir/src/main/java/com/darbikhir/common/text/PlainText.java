package com.darbikhir.common.text;

import com.darbikhir.common.exception.BadRequestException;

import java.net.URI;
import java.net.URISyntaxException;
import java.text.Normalizer;
import java.util.Locale;

/**
 * Cleans what members write. Texts are stored and shown as plain text, never as HTML, so a tag is only
 * letters on the screen. What is removed here is invisible: it can hide words or reverse how a text reads.
 */
public final class PlainText {

    private static final int MAX_LINK_LENGTH = 500;

    private PlainText() {
    }

    /** @return the text without invisible characters or long empty gaps; never blank */
    public static String require(String value, String field) {
        String clean = clean(value);
        if (clean.isEmpty()) {
            throw new BadRequestException(field + " is required");
        }
        return clean;
    }

    public static String clean(String value) {
        if (value == null) {
            return "";
        }
        return Normalizer.normalize(value, Normalizer.Form.NFC)
                .replace("\r\n", "\n")
                // Control characters, except tabs and new lines.
                .replaceAll("[\\p{Cc}&&[^\\n\\t]]", "")
                // Marks that reverse the direction of a text, empty characters and byte order marks.
                // The joiners U+200C and U+200D stay: Arabic and emojis need them.
                .replaceAll("[\\u202A-\\u202E\\u2066-\\u2069\\u200B\\u2060\\uFEFF]", "")
                .replaceAll("\\n{3,}", "\n\n")
                .strip();
    }

    /** One line, for titles and names. */
    public static String cleanLine(String value) {
        return clean(value).replaceAll("\\s+", " ");
    }

    /** @return a web address that is safe to open, or null when the value is blank */
    public static String cleanLink(String value) {
        String link = clean(value);
        if (link.isEmpty()) {
            return null;
        }
        try {
            URI uri = new URI(link);
            String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
            // A user part can disguise the real site: https://banque.ma@site-pirate.com
            if ((scheme.equals("https") || scheme.equals("http"))
                    && uri.getHost() != null && uri.getRawUserInfo() == null) {
                String address = uri.toASCIIString();
                if (address.length() <= MAX_LINK_LENGTH) {
                    return address;
                }
            }
        } catch (URISyntaxException ex) {
            // Refused below, like any other address that cannot be opened.
        }
        throw new BadRequestException("The link must be a complete http or https address");
    }
}
