package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.chat.dto.ChatEvent.Field.Kind;
import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Arrays;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

/** Reads what the member writes for a detail, and writes it back so that they can check it. */
@Component
class ActionFields {

    static final ZoneId MOROCCO = ZoneId.of("Africa/Casablanca");

    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("dd/MM/yyyy");
    private static final DateTimeFormatter DAY_AND_HOUR = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");
    private static final Pattern NUMBER = Pattern.compile("\\d{1,3}(?:[ \\u00A0\\u202F.,]\\d{3})+(?!\\d)|\\d+(?:[.,]\\d{1,2})?");
    private static final Pattern POINT = Pattern.compile("(-?\\d{1,2}(?:\\.\\d+)?);(-?\\d{1,3}(?:\\.\\d+)?)(?:;.*)?");
    private static final Pattern PHONE = Pattern.compile("[+0-9 ()-]{6,32}");
    private static final String CITY_HINT = "city";

    private final ReadyAnswers answers;
    private final PlaceFinder placeFinder;
    private final PlaceDirectory directory;

    ActionFields(ReadyAnswers answers, PlaceFinder placeFinder, PlaceDirectory directory) {
        this.answers = answers;
        this.placeFinder = placeFinder;
        this.directory = directory;
    }

    /** A place as it is kept in a draft: "latitude;longitude;city;district". */
    record Spot(double lat, double lng, String city, String district) {

        static Spot read(String value) {
            String[] parts = value.split(";", 4);
            return new Spot(Double.parseDouble(parts[0]), Double.parseDouble(parts[1]), parts[2], parts[3]);
        }

        private String write() {
            return lat + ";" + lng + ";" + city.replace(';', ' ') + ";" + district.replace(';', ' ');
        }
    }

    /** The draft with this detail, or empty when the text does not give it. */
    Optional<ActionDraft> fill(ActionDraft draft, ActionField field, String text, Jwt jwt) {
        if (field.kind() == Kind.PLACE) {
            return place(draft, field, text, jwt);
        }
        return (field.kind() == Kind.CHOICE ? readChoice(field, text) : read(field, text)).map(value -> draft.with(field.name(), value));
    }

    private static Optional<String> read(ActionField field, String text) {
        return switch (field.kind()) {
            case TEXT -> within(field, PlainText.cleanLine(text));
            case LONG_TEXT -> within(field, PlainText.clean(text));
            case NUMBER -> number(text).filter(value -> value.compareTo(BigDecimal.valueOf(field.min())) >= 0
                    && value.compareTo(BigDecimal.valueOf(field.max())) <= 0)
                    // Only an amount of money has decimals.
                    .filter(value -> field.max() > 10_000 || value.stripTrailingZeros().scale() <= 0)
                    .map(ActionFields::plain);
            case DATE -> WhenReader.date(text, LocalDate.now(MOROCCO)).map(LocalDate::toString);
            case DATE_TIME -> WhenReader.dateTime(text, LocalDateTime.now(MOROCCO)).map(LocalDateTime::toString);
            case PHONE -> Optional.of(text.trim()).filter(phone -> PHONE.matcher(phone).matches());
            case CHOICE, PLACE -> throw new IllegalArgumentException(field.name());
        };
    }

    private Optional<String> readChoice(ActionField field, String text) {
        String wanted = SearchText.normalize(text);
        return field.choices().stream()
                .filter(choice -> SearchText.normalize(choice.replace('_', ' ')).equals(wanted.replace('_', ' '))
                        || labels(choice).anyMatch(wanted::equals))
                .findFirst()
                // "c'est un appartement"
                .or(() -> field.choices().stream()
                        .filter(choice -> labels(choice).anyMatch(label -> (" " + wanted + " ").contains(" " + label + " ")))
                        .findFirst())
                .or(() -> field.name().equals("propertyType")
                        ? MemberWords.propertyType(text).map(Enum::name) : Optional.empty());
    }

    private Stream<String> labels(String choice) {
        return Arrays.stream(ReplyLanguage.values())
                .map(language -> SearchText.normalize(answers.say(language, "choice." + choice)));
    }

    /** A whole city is not enough for a listing: it is kept to understand the district that comes next. */
    private Optional<ActionDraft> place(ActionDraft draft, ActionField field, String text, Jwt jwt) {
        Matcher point = POINT.matcher(text.trim());
        if (point.matches()) {
            GeoPoint chosen = new GeoPoint(Double.parseDouble(point.group(1)), Double.parseDouble(point.group(2)));
            return cityOf(chosen).map(city -> draft.with(field.name(), new Spot(chosen.latitude(),
                    chosen.longitude(), city.city(), directory.nearest(chosen).map(Place::name).orElse(city.name()))
                    .write()));
        }
        PlaceResponse found = draft.find(CITY_HINT)
                .flatMap(city -> first(text + " " + city, jwt))
                .or(() -> first(text, jwt)).orElse(null);
        if (found == null) {
            return Optional.empty();
        }
        if (found.kind() == PlaceKind.CITY) {
            return Optional.of(draft.with(CITY_HINT, found.name()));
        }
        return cityOf(new GeoPoint(found.lat(), found.lng())).map(city -> draft.with(field.name(),
                new Spot(found.lat(), found.lng(), city.city(), shortened(found.name(), 120)).write()));
    }

    private Optional<PlaceResponse> first(String text, Jwt jwt) {
        return placeFinder.find(text, null, jwt).places().stream().findFirst();
    }

    private Optional<Place> cityOf(GeoPoint point) {
        return directory.all().stream().filter(place -> place.kind() == Place.Kind.CITY)
                .min(Comparator.comparingDouble(city -> city.center().distanceTo(point)));
    }

    /** @return the question for this field, in the language of the conversation */
    String question(ActionDraft draft, ActionField field, ReplyLanguage language) {
        return field.kind() == Kind.PLACE && draft.has(CITY_HINT)
                ? answers.say(language, "say.district", "city", draft.get(CITY_HINT))
                : answers.say(language, "ask." + field.name());
    }

    String problem(ActionField field, ReplyLanguage language) {
        String key = switch (field.kind()) {
            case TEXT, LONG_TEXT -> "wrong.length";
            case NUMBER -> "wrong.number";
            case CHOICE -> "wrong.choice";
            case DATE -> "wrong.date";
            case DATE_TIME -> "wrong.dateTime";
            case PLACE -> "wrong.place";
            case PHONE -> "wrong.phone";
        };
        return answers.say(language, key,
                "min", Integer.toString(field.min()), "max", Integer.toString(field.max()));
    }

    ChatEvent.Field show(ActionDraft draft, ActionField field, ReplyLanguage language) {
        String value = draft.find(field.name()).orElse("");
        return new ChatEvent.Field(field.name(), answers.say(language, "field." + field.name()), field.kind(),
                value, value.isEmpty() ? "" : readable(field, value, language), !field.isFixed(), field.isRequired(),
                field.min(), field.max(), options(field, language));
    }

    List<ChatEvent.Option> options(ActionField field, ReplyLanguage language) {
        return field.choices().stream()
                .map(choice -> new ChatEvent.Option(choice, answers.say(language, "choice." + choice))).toList();
    }

    private String readable(ActionField field, String value, ReplyLanguage language) {
        return switch (field.kind()) {
            case TEXT, LONG_TEXT, PHONE -> value;
            case NUMBER -> switch (field.name()) {
                case "price", "amount" -> value + " DH";
                case "area" -> value + " m²";
                default -> value;
            };
            case CHOICE -> answers.say(language, "choice." + value);
            case DATE -> LocalDate.parse(value).format(DAY);
            case DATE_TIME -> LocalDateTime.parse(value).format(DAY_AND_HOUR);
            case PLACE -> {
                Spot spot = Spot.read(value);
                yield spot.district().equals(spot.city()) ? spot.city() : spot.district() + ", " + spot.city();
            }
        };
    }

    static Instant instant(String dateTime) {
        return LocalDateTime.parse(dateTime).atZone(MOROCCO).toInstant();
    }

    static String dateTime(Instant instant) {
        return LocalDateTime.ofInstant(instant, MOROCCO).toString();
    }

    static String plain(BigDecimal value) {
        return value.stripTrailingZeros().toPlainString();
    }

    static String shortened(String text, int max) {
        String line = PlainText.cleanLine(text);
        if (line.length() <= max) {
            return line;
        }
        int space = line.lastIndexOf(' ', max - 1);
        return line.substring(0, space > max / 2 ? space : max - 1) + "…";
    }

    private static Optional<String> within(ActionField field, String text) {
        return text.length() < field.min() || text.length() > field.max() ? Optional.empty() : Optional.of(text);
    }

    private static Optional<BigDecimal> number(String text) {
        Matcher matcher = NUMBER.matcher(text);
        if (!matcher.find()) {
            return Optional.empty();
        }
        String found = matcher.group();
        boolean hasGroups = found.matches("\\d{1,3}(?:[ \\u00A0\\u202F.,]\\d{3})+");
        return Optional.of(hasGroups ? new BigDecimal(found.replaceAll("\\D", ""))
                : new BigDecimal(found.replace(',', '.')).setScale(2, RoundingMode.HALF_UP));
    }
}
