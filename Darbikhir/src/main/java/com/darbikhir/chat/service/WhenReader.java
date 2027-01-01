package com.darbikhir.chat.service;

import com.darbikhir.common.text.SearchText;

import java.time.DateTimeException;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.temporal.TemporalAdjusters;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Reads a day and an hour as people write them: "samedi à 15h", "ghedda m3a 10", "25/06 18:30". */
final class WhenReader {

    private static final Pattern ISO = Pattern.compile("(\\d{4})-(\\d{1,2})-(\\d{1,2})");
    private static final Pattern NUMBERS = Pattern.compile("(?<!\\d)(\\d{1,2})[/.-](\\d{1,2})(?:[/.-](\\d{4}))?(?!\\d)");
    private static final Pattern DAY_AND_MONTH = Pattern.compile("(?<!\\d)(\\d{1,2})(?:er|st|nd|rd|th)? +(\\p{L}{3,})");
    private static final Pattern HOUR = Pattern.compile(
            "(?<![\\d/.-])(\\d{1,2}) ?(?:h|:) ?(\\d{2})?(?!\\d)|(?<!\\d)(\\d{1,2}) ?(am|pm)(?!\\p{L})"
                    + "|(?<!\\p{L})(?:m3a|at|a|vers|مع|على|الساعة) *(\\d{1,2})(?![\\d/.-]| ?(?:h|:|am|pm))");
    /** Offers of a home are planned in the day: "3" in the afternoon, "10" in the morning. */
    private static final int FIRST_HOUR = 8;

    private static final Map<DayOfWeek, List<String>> DAYS = new LinkedHashMap<>();
    private static final List<List<String>> MONTHS = List.of(
            List.of("janvier", "january", "يناير"), List.of("fevrier", "february", "فبراير"),
            List.of("mars", "march", "مارس"), List.of("avril", "april", "ابريل"), List.of("mai", "may", "ماي"),
            List.of("juin", "june", "يونيو"), List.of("juillet", "july", "يوليوز"),
            List.of("aout", "august", "غشت"), List.of("septembre", "september", "شتنبر"),
            List.of("octobre", "october", "اكتوبر"), List.of("novembre", "november", "نونبر"),
            List.of("decembre", "december", "دجنبر"));

    static {
        DAYS.put(DayOfWeek.MONDAY, List.of("lundi", "monday", "tnin", "ltnin", "الاثنين", "الاتنين", "التنين"));
        DAYS.put(DayOfWeek.TUESDAY, List.of("mardi", "tuesday", "tlat", "tlata", "الثلاثاء", "التلات"));
        DAYS.put(DayOfWeek.WEDNESDAY, List.of("mercredi", "wednesday", "larb3", "arb3", "الاربعاء", "الاربع"));
        DAYS.put(DayOfWeek.THURSDAY, List.of("jeudi", "thursday", "lkhmis", "khmis", "الخميس"));
        DAYS.put(DayOfWeek.FRIDAY, List.of("vendredi", "friday", "jem3a", "jm3a", "الجمعة"));
        DAYS.put(DayOfWeek.SATURDAY, List.of("samedi", "saturday", "sebt", "ssebt", "السبت"));
        DAYS.put(DayOfWeek.SUNDAY, List.of("dimanche", "sunday", "l7ed", "7ed", "الاحد", "الحد"));
    }

    private WhenReader() {
    }

    static Optional<LocalDate> date(String text, LocalDate today) {
        try {
            return find(plain(text), today).filter(date -> !date.isBefore(today));
        } catch (DateTimeException ex) {
            return Optional.empty();
        }
    }

    static Optional<LocalDateTime> dateTime(String text, LocalDateTime now) {
        try {
            String plain = plain(text);
            return find(plain, now.toLocalDate())
                    .flatMap(date -> hour(ISO.matcher(plain).replaceAll(" ").replace('t', ' ')).map(date::atTime))
                    .filter(when -> when.isAfter(now));
        } catch (DateTimeException ex) {
            return Optional.empty();
        }
    }

    private static Optional<LocalDate> find(String text, LocalDate today) {
        Matcher iso = ISO.matcher(text);
        if (iso.find()) {
            return Optional.of(LocalDate.of(number(iso, 1), number(iso, 2), number(iso, 3)));
        }
        Matcher numbers = NUMBERS.matcher(text);
        if (numbers.find()) {
            return Optional.of(numbers.group(3) == null
                    ? next(number(numbers, 1), number(numbers, 2), today)
                    : LocalDate.of(number(numbers, 3), number(numbers, 2), number(numbers, 1)));
        }
        Matcher named = DAY_AND_MONTH.matcher(text);
        while (named.find()) {
            for (int month = 0; month < MONTHS.size(); month++) {
                if (MONTHS.get(month).contains(named.group(2))) {
                    return Optional.of(next(number(named, 1), month + 1, today));
                }
            }
        }
        if (has(text, "apres demain|after tomorrow|b3d ghedda|be3d ghedda|بعد غد|بعد غدا|بعد غدة")) {
            return Optional.of(today.plusDays(2));
        }
        if (has(text, "demain|tomorrow|ghedda|ghda|غدا|غدة|غدا")) {
            return Optional.of(today.plusDays(1));
        }
        if (has(text, "aujourd hui|today|lyoum|lyouma|اليوم")) {
            return Optional.of(today);
        }
        return DAYS.entrySet().stream().filter(day -> has(text, String.join("|", day.getValue())))
                .findFirst().map(day -> today.with(TemporalAdjusters.next(day.getKey())));
    }

    private static Optional<LocalTime> hour(String text) {
        Matcher matcher = HOUR.matcher(text);
        if (!matcher.find()) {
            return Optional.empty();
        }
        if (matcher.group(1) != null) {
            int hour = number(matcher, 1);
            return Optional.of(LocalTime.of(hour, matcher.group(2) == null ? 0 : number(matcher, 2)));
        }
        if (matcher.group(3) != null) {
            int hour = number(matcher, 3) % 12;
            return Optional.of(LocalTime.of(matcher.group(4).equals("pm") ? hour + 12 : hour, 0));
        }
        int hour = number(matcher, 5);
        return Optional.of(LocalTime.of(hour < FIRST_HOUR ? hour + 12 : hour, 0));
    }

    private static LocalDate next(int day, int month, LocalDate today) {
        LocalDate date = LocalDate.of(today.getYear(), month, day);
        return date.isBefore(today) ? date.plusYears(1) : date;
    }

    private static boolean has(String text, String words) {
        return Pattern.compile("(?<![\\p{L}\\p{N}])(?:" + words + ")(?![\\p{L}\\p{N}])").matcher(text).find();
    }

    private static int number(Matcher matcher, int group) {
        return Integer.parseInt(matcher.group(group));
    }

    /** The accents are removed first, and SearchText turns the dash of a date into a space. */
    private static String plain(String text) {
        return SearchText.normalize(text.replace('-', '\u0001')).replace('\u0001', '-');
    }
}
