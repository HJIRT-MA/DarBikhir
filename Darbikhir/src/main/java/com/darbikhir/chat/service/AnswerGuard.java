package com.darbikhir.chat.service;

import java.util.HashSet;
import java.util.Set;
import java.util.function.Consumer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Lets the text of the model through one sentence at a time, without the sentences holding a number that comes
 * neither from the member nor from a tool: a small model may invent a price.
 */
final class AnswerGuard implements Consumer<String> {

    private static final Pattern NUMBER = Pattern.compile("\\d{1,3}(?:[ \\u00A0\\u202F.,]\\d{3})+(?!\\d)|\\d+");
    private static final Pattern SENTENCE_END = Pattern.compile("[.!?؟…](?=\\s)|\\n");
    /** Small numbers count listings, bedrooms or steps. */
    private static final long ALWAYS_ALLOWED = 99;
    /** Only the server says that something is done, once it is: a small model likes to pretend. */
    private static final Pattern DONE = Pattern.compile(
            "j'ai (?:bien )?(?:cr[ée]é|envoyé|publié|ajouté|supprimé|enregistré|modifié|signalé|accepté|refusé|archivé)"
                    + "|a (?:bien )?été (?:cr[ée]ée?|envoyée?|publiée?|ajoutée?|supprimée?|enregistrée?|modifiée?)"
                    + "|\\bI(?:'ve| have)? (?:created|sent|published|posted|added|deleted|saved|updated|changed)\\b"
                    + "|(?:has|have) been (?:created|sent|published|posted|added|deleted|saved|updated)"
                    + "|\\b(?:sifett?|cr[ée]it|n9adit|qadit|zedt|mse7t) (?:lik|lk)\\b"
                    + "|تم (?:إنشاء|انشاء|إرسال|ارسال|نشر|إضافة|اضافة|حذف|حفظ|تعديل)|(?:صيفطت|قاديت|نشرت|زدت|مسحت|أنشأت|أرسلت)",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final Pattern CHINESE = Pattern.compile("\\p{IsHan}");

    private final Set<Long> known = new HashSet<>();
    private final Consumer<String> output;
    private final StringBuilder waiting = new StringBuilder();
    private final StringBuilder accepted = new StringBuilder();

    AnswerGuard(Consumer<String> output) {
        this.output = output;
    }

    /** The numbers of this text may be repeated. */
    void trust(String text) {
        Matcher matcher = NUMBER.matcher(text);
        while (matcher.find()) {
            known.add(valueOf(matcher.group()));
            // "between 2 500 4 000": the groups may also be separate numbers.
            for (String part : matcher.group().split("\\D+")) {
                known.add(valueOf(part));
            }
        }
    }

    @Override
    public void accept(String text) {
        waiting.append(text);
        Matcher end = SENTENCE_END.matcher(waiting);
        int done = 0;
        while (end.find()) {
            release(waiting.substring(done, end.end()));
            done = end.end();
        }
        waiting.delete(0, done);
    }

    void flush() {
        release(waiting.toString());
        waiting.setLength(0);
    }

    /** What the member read. */
    String accepted() {
        return accepted.toString().strip();
    }

    /** What was held back will not be said. */
    void forget() {
        accepted.setLength(0);
    }

    private void release(String sentence) {
        if (sentence.isBlank() && accepted.isEmpty() || !isTrusted(sentence)) {
            return;
        }
        String clean = sentence.replace("**", "").replace("`", "");
        accepted.append(clean);
        output.accept(clean);
    }

    private boolean isTrusted(String sentence) {
        if (CHINESE.matcher(sentence).find() || DONE.matcher(sentence.replace('’', '\'')).find()) {
            return false;
        }
        Matcher matcher = NUMBER.matcher(sentence);
        while (matcher.find()) {
            long value = valueOf(matcher.group());
            if (value > ALWAYS_ALLOWED && !known.contains(value)) {
                return false;
            }
        }
        return true;
    }

    /** Also reads the Arabic digits. */
    private static long valueOf(String number) {
        long value = 0;
        for (int i = 0; i < number.length() && value < Long.MAX_VALUE / 100; i++) {
            int digit = Character.digit(number.charAt(i), 10);
            if (digit >= 0) {
                value = value * 10 + digit;
            }
        }
        return value;
    }
}
