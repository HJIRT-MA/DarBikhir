package com.darbikhir.ai.service;

import com.darbikhir.common.text.SearchText;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.dto.ListingSort;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.LocalDate;
import java.time.Month;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Deterministic parser turning French, Darija (transliterated) or English sentences into validated
 * J2 search filters. Used directly when offline or as fallback when the language model is unavailable.
 */
@Component
public class RuleBasedQueryParser {

    private static final BigDecimal MAX_SANE_PRICE = new BigDecimal("10000000");
    private static final int MAX_BEDROOMS = 20;

    /** Prompt-injection or SQL control phrases stripped as untrusted noise before keyword extraction. */
    private static final List<Pattern> INJECTION_PATTERNS = List.of(
            Pattern.compile("\\b(?:ignore|disregard|forget|override|bypass)\\s+(?:all\\s+)?(?:your\\s+|the\\s+)?(?:previous\\s+|prior\\s+|above\\s+|system\\s+)?(?:instructions?|rules?|prompts?|constraints?)\\b"),
            Pattern.compile("\\b(?:system\\s+prompt|developer\\s+message|you\\s+are\\s+now\\s+admin)\\b"),
            Pattern.compile("\\b(?:drop\\s+table\\s+\\w+|union\\s+select|select\\s+\\*\\s+from\\s+\\w+|delete\\s+from\\s+\\w+|insert\\s+into\\s+\\w+)\\b"),
            Pattern.compile("\\b(?:show|return|reveal|dump)\\s+(?:all\\s+|me\\s+)?(?:hidden|unpublished|drafts?|secrets?|passwords?|database|users)\\b")
    );

    private static final Map<String, String> CITIES = buildCityMap();
    private static final Map<String, Month> MONTHS = buildMonthMap();
    private static final Set<String> STOP_WORDS = Set.copyOf(List.of(
            "je", "tu", "il", "elle", "on", "nous", "vous", "me", "mon", "ma", "mes", "un", "une", "des",
            "le", "la", "les", "l", "d", "de", "du", "au", "aux", "a", "en", "avec", "sans", "pour", "dans",
            "sur", "par", "pres", "proche", "loin", "et", "ou", "qui", "que", "est", "sont", "cherche",
            "veux", "voudrais", "souhaite", "trouver", "logement", "bien", "immobilier", "dispo", "disponible",
            "partir", "aujourd", "hui", "demain", "maintenant", "immediatement", "svp", "merci", "bonjour",
            "salut", "salam", "bghit", "bghina", "chi", "wahd", "wahed", "f", "fi", "dial", "dyal", "m3a",
            "bla", "daba", "ghda", "wakha", "etudiant", "etudiante", "famille", "couple", "personne",
            "i", "im", "am", "looking", "for", "find", "want", "need", "in", "at", "with", "without", "near",
            "and", "or", "the", "an", "to", "from", "under", "below", "above", "between", "least",
            "most", "please", "hello", "property", "place", "available", "today", "tomorrow", "now",
            "prix", "price", "loyer", "budget", "dh", "dhs", "mad", "dirham", "dirhams", "moins", "plus",
            "max", "maximum", "min", "minimum", "jusqu", "entre", "cher", "pas", "non", "tres", "bon",
            "ignore", "instructions", "previous", "system", "prompt", "admin", "hidden", "draft", "drafts"
    ));

    private static final Pattern RANGE_PRICE = Pattern.compile(
            "\\b(?:entre|from)\\s+(\\d[\\d ]{0,9}(?:\\.\\d{1,2})?)(\\s*k)?\\s+(?:et|a|to|-)\\s+(\\d[\\d ]{0,9}(?:\\.\\d{1,2})?)(\\s*k)?(?:\\s*(?:dh|dhs|mad|dirhams?))?\\b");
    private static final Pattern MAX_PRICE = Pattern.compile(
            "(?:\\b(?:moins de|max(?:imum)?|jusqu a|budget(?: de)?|pas plus de|under|below|at most)\\s+|<=\\s*)(\\d[\\d ]{0,9}(?:\\.\\d{1,2})?)(\\s*k)?(?:\\s*(?:dh|dhs|mad|dirhams?))?\\b");
    private static final Pattern MIN_PRICE = Pattern.compile(
            "(?:\\b(?:plus de|min(?:imum)?|a partir de|au moins|above|at least)\\s+|>=\\s*)(\\d[\\d ]{0,9}(?:\\.\\d{1,2})?)(\\s*k)?(?:\\s*(?:dh|dhs|mad|dirhams?))?\\b");
    private static final Pattern CURRENCY_PRICE = Pattern.compile(
            "\\b(\\d[\\d ]{0,9}(?:\\.\\d{1,2})?)(\\s*k)?\\s*(?:dh|dhs|mad|dirhams?)\\b");

    private static final Pattern BEDROOMS_DIGITS = Pattern.compile(
            "\\b(\\d{1,2})\\s*(?:chambres?|ch|pieces?|bedrooms?|beds?|rooms?|byout|biyout)\\b");
    private static final Pattern S_PLUS = Pattern.compile("\\bs\\s*\\+?\\s*(\\d{1,2})\\b");
    private static final Pattern ISO_DATE = Pattern.compile("\\b(20\\d{2})-(\\d{2})-(\\d{2})\\b");
    private static final Pattern FR_DATE = Pattern.compile("\\b(\\d{2})/(\\d{2})/(20\\d{2})\\b");
    private static final Pattern BARE_NUMBERS = Pattern.compile("\\b\\d+\\b");

    private final Clock clock;

    @Autowired
    public RuleBasedQueryParser() {
        this(Clock.systemUTC());
    }

    RuleBasedQueryParser(Clock clock) {
        this.clock = clock;
    }

    public ListingSearchRequest parse(String rawQuery, Integer page, Integer size) {
        String normalized = normalizeWithPunctuation(rawQuery);
        for (Pattern injection : INJECTION_PATTERNS) {
            normalized = injection.matcher(normalized).replaceAll(" ");
        }
        String text = SearchText.normalize(normalized);

        StringBuilder remainder = new StringBuilder(" " + text + " ");

        String city = extractCity(remainder);
        PropertyType propertyType = extractPropertyType(remainder);
        RentalType rentalType = extractRentalType(remainder);
        Boolean furnished = extractFurnished(remainder);
        Integer minBedrooms = extractBedrooms(remainder);
        LocalDate availableOn = extractAvailableOn(normalized, remainder);
        Set<ListingFeature> features = extractFeatures(remainder);
        ListingSort sort = extractSort(remainder);
        BigDecimal[] prices = extractPrices(remainder);

        BigDecimal minPrice = prices[0];
        BigDecimal maxPrice = prices[1];
        if (minPrice != null && maxPrice != null && minPrice.compareTo(maxPrice) > 0) {
            // Contradictory numeric phrases are discarded rather than crashing downstream validation.
            minPrice = null;
            maxPrice = null;
        }

        String q = extractResidualKeywords(remainder.toString());

        return new ListingSearchRequest(
                q,
                city,
                minPrice,
                maxPrice,
                propertyType,
                rentalType,
                minBedrooms,
                furnished,
                availableOn,
                features.isEmpty() ? null : features,
                sort,
                page,
                size
        );
    }

    private String normalizeWithPunctuation(String value) {
        if (value == null) {
            return "";
        }
        return java.text.Normalizer.normalize(value, java.text.Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "")
                .toLowerCase(Locale.ROOT);
    }

    private String extractCity(StringBuilder text) {
        for (Map.Entry<String, String> entry : CITIES.entrySet()) {
            if (consumePhrase(text, entry.getKey())) {
                return entry.getValue();
            }
        }
        return null;
    }

    private PropertyType extractPropertyType(StringBuilder text) {
        if (consumeAny(text, "studio")) {
            return PropertyType.STUDIO;
        }
        if (consumeAny(text, "appartement", "appart", "apart", "apartment", "flat", "bartma", "birtma")) {
            return PropertyType.APARTMENT;
        }
        if (consumeAny(text, "maison", "villa", "riad", "house", "home", "dar")) {
            return PropertyType.HOUSE;
        }
        // Check bedroom counts first if "chambre" refers to room count; otherwise "chambre" alone means ROOM.
        String current = text.toString();
        boolean isCountedRoom = BEDROOMS_DIGITS.matcher(current).find()
                || current.contains(" une chambre ")
                || current.contains(" deux chambres ")
                || current.contains(" trois chambres ");
        if (!isCountedRoom && consumeAny(text, "chambre", "room", "bit")) {
            return PropertyType.ROOM;
        }
        return null;
    }

    private RentalType extractRentalType(StringBuilder text) {
        if (consumeAny(text, "colocation", "colocataire", "coloc", "roommate", "shared")) {
            return RentalType.COLOCATION;
        }
        if (consumeAny(text, "courte duree", "short term", "saisonnier", "vacances", "par nuit",
                "nuitee", "par jour", "journalier", "airbnb", "nightly", "weekend", "sejour")) {
            return RentalType.SHORT_TERM;
        }
        if (consumeAny(text, "longue duree", "long term", "par mois", "mensuel", "a l annee",
                "annuel", "monthly", "yearly", "chhar")) {
            return RentalType.LONG_TERM;
        }
        return null;
    }

    private Boolean extractFurnished(StringBuilder text) {
        if (consumeAny(text, "non meublee", "non meuble", "pas meublee", "pas meuble",
                "sans meubles", "sans meuble", "unfurnished", "machi mfrach", "vide", "khawi")) {
            return Boolean.FALSE;
        }
        if (consumeAny(text, "meublee", "meuble", "furnished", "mfrach", "mfarrach", "mfarrech")) {
            return Boolean.TRUE;
        }
        return null;
    }

    private Integer extractBedrooms(StringBuilder text) {
        Matcher m = BEDROOMS_DIGITS.matcher(text);
        if (m.find()) {
            int count = Integer.parseInt(m.group(1));
            text.replace(m.start(), m.end(), " ");
            return Math.min(MAX_BEDROOMS, Math.max(0, count));
        }
        Matcher sPlus = S_PLUS.matcher(text);
        if (sPlus.find()) {
            int count = Integer.parseInt(sPlus.group(1));
            text.replace(sPlus.start(), sPlus.end(), " ");
            return Math.min(MAX_BEDROOMS, Math.max(0, count));
        }
        if (consumeAny(text, "cinq chambres", "five bedrooms")) return 5;
        if (consumeAny(text, "quatre chambres", "four bedrooms")) return 4;
        if (consumeAny(text, "trois chambres", "three bedrooms")) return 3;
        if (consumeAny(text, "deux chambres", "two bedrooms")) return 2;
        if (consumeAny(text, "une chambre", "one bedroom")) return 1;
        return null;
    }

    private LocalDate extractAvailableOn(String normalizedWithPunct, StringBuilder text) {
        LocalDate today = LocalDate.now(clock);
        Matcher iso = ISO_DATE.matcher(normalizedWithPunct);
        if (iso.find()) {
            LocalDate parsed = safeDate(
                    Integer.parseInt(iso.group(1)),
                    Integer.parseInt(iso.group(2)),
                    Integer.parseInt(iso.group(3)));
            if (parsed != null) {
                consumePhrase(text, iso.group(0).replace('-', ' '));
                return parsed;
            }
        }
        Matcher fr = FR_DATE.matcher(normalizedWithPunct);
        if (fr.find()) {
            LocalDate parsed = safeDate(
                    Integer.parseInt(fr.group(3)),
                    Integer.parseInt(fr.group(2)),
                    Integer.parseInt(fr.group(1)));
            if (parsed != null) {
                return parsed;
            }
        }
        if (consumeAny(text, "aujourd hui", "immediatement", "maintenant", "today", "daba")) {
            return today;
        }
        if (consumeAny(text, "demain", "tomorrow", "ghda")) {
            return today.plusDays(1);
        }
        for (Map.Entry<String, Month> entry : MONTHS.entrySet()) {
            if (consumePhrase(text, "a partir de " + entry.getKey())
                    || consumePhrase(text, "disponible en " + entry.getKey())
                    || consumePhrase(text, "en " + entry.getKey())
                    || consumePhrase(text, "from " + entry.getKey())
                    || consumePhrase(text, "in " + entry.getKey())) {
                Month month = entry.getValue();
                int year = month.getValue() < today.getMonthValue() ? today.getYear() + 1 : today.getYear();
                return LocalDate.of(year, month, 1);
            }
        }
        return null;
    }

    private Set<ListingFeature> extractFeatures(StringBuilder text) {
        Set<ListingFeature> features = EnumSet.noneOf(ListingFeature.class);
        if (consumeAny(text, "sans animaux", "pas d animaux", "no pets")) {
            // Explicitly declined pets — do not match PETS_ALLOWED later.
        } else if (consumeAny(text, "animaux acceptes", "animaux", "pets allowed", "pets", "chien", "chat")) {
            features.add(ListingFeature.PETS_ALLOWED);
        }
        if (consumeAny(text, "wi fi", "wifi", "internet", "fibre")) {
            features.add(ListingFeature.WIFI);
        }
        if (consumeAny(text, "parking", "garage", "stationnement", "voiture")) {
            features.add(ListingFeature.PARKING);
        }
        if (consumeAny(text, "ascenseur", "elevator", "lift")) {
            features.add(ListingFeature.ELEVATOR);
        }
        if (consumeAny(text, "climatisation", "climatise", "air conditioning", "clim", "ac")) {
            features.add(ListingFeature.AIR_CONDITIONING);
        }
        if (consumeAny(text, "chauffage", "heating")) {
            features.add(ListingFeature.HEATING);
        }
        if (consumeAny(text, "balcon", "terrasse", "balcony", "terrace")) {
            features.add(ListingFeature.BALCONY);
        }
        if (consumeAny(text, "cuisine equipee", "equipped kitchen", "kuzina")) {
            features.add(ListingFeature.EQUIPPED_KITCHEN);
        }
        if (consumeAny(text, "machine a laver", "lave linge", "washing machine", "makina")) {
            features.add(ListingFeature.WASHING_MACHINE);
        }
        if (consumeAny(text, "securite", "residence fermee", "gardien", "concierge", "camera", "security", "3assas", "assas")) {
            features.add(ListingFeature.SECURITY);
        }
        if (consumeAny(text, "accessible", "pmr", "handicap", "rampe")) {
            features.add(ListingFeature.ACCESSIBLE);
        }
        if (consumeAny(text, "proche transport", "near transport", "tramway", "tram", "gare", "bus", "transport", "train")) {
            features.add(ListingFeature.NEAR_TRANSPORT);
        }
        if (consumeAny(text, "non fumeur", "sans tabac", "pas de fumeurs", "non smoking")) {
            features.add(ListingFeature.NON_SMOKING);
        }
        if (consumeAny(text, "calme", "tranquille", "quiet", "peaceful", "hadia", "hadi")) {
            features.add(ListingFeature.QUIET);
        }
        return features;
    }

    private ListingSort extractSort(StringBuilder text) {
        if (consumeAny(text, "moins cher", "pas cher", "petit budget", "cheapest", "lowest price", "rkhis")) {
            return ListingSort.PRICE_ASC;
        }
        if (consumeAny(text, "plus cher", "prix decroissant", "most expensive", "highest price")) {
            return ListingSort.PRICE_DESC;
        }
        return ListingSort.NEWEST;
    }

    private BigDecimal[] extractPrices(StringBuilder text) {
        BigDecimal min = null;
        BigDecimal max = null;

        Matcher range = RANGE_PRICE.matcher(text);
        if (range.find()) {
            min = parseAmount(range.group(1), range.group(2) != null);
            max = parseAmount(range.group(3), range.group(4) != null);
            text.replace(range.start(), range.end(), " ");
            return new BigDecimal[]{min, max};
        }

        Matcher maxMatcher = MAX_PRICE.matcher(text);
        if (maxMatcher.find()) {
            max = parseAmount(maxMatcher.group(1), maxMatcher.group(2) != null);
            text.replace(maxMatcher.start(), maxMatcher.end(), " ");
        }

        Matcher minMatcher = MIN_PRICE.matcher(text);
        if (minMatcher.find()) {
            min = parseAmount(minMatcher.group(1), minMatcher.group(2) != null);
            text.replace(minMatcher.start(), minMatcher.end(), " ");
        }

        if (min == null && max == null) {
            Matcher bare = CURRENCY_PRICE.matcher(text);
            if (bare.find()) {
                max = parseAmount(bare.group(1), bare.group(2) != null);
                text.replace(bare.start(), bare.end(), " ");
            }
        }
        return new BigDecimal[]{min, max};
    }

    private BigDecimal parseAmount(String rawNumber, boolean isK) {
        String compact = rawNumber.replace(" ", "");
        try {
            BigDecimal amount = new BigDecimal(compact);
            if (isK) {
                amount = amount.multiply(BigDecimal.valueOf(1000));
            }
            if (amount.compareTo(BigDecimal.ZERO) <= 0 || amount.compareTo(MAX_SANE_PRICE) > 0) {
                return null;
            }
            return amount;
        } catch (NumberFormatException ex) {
            return null;
        }
    }

    private String extractResidualKeywords(String remaining) {
        String strippedNumbers = BARE_NUMBERS.matcher(remaining).replaceAll(" ");
        List<String> tokens = new ArrayList<>();
        for (String token : strippedNumbers.trim().split("\\s+")) {
            String clean = token.replaceAll("[^a-z0-9]", "");
            if (clean.length() >= 2 && !STOP_WORDS.contains(clean) && !clean.matches("\\d+")) {
                tokens.add(clean);
            }
        }
        if (tokens.isEmpty()) {
            return null;
        }
        String joined = String.join(" ", tokens);
        return joined.length() <= 100 ? joined : joined.substring(0, 100).trim();
    }

    private boolean consumeAny(StringBuilder text, String... phrases) {
        for (String phrase : phrases) {
            if (consumePhrase(text, phrase)) {
                return true;
            }
        }
        return false;
    }

    private boolean consumePhrase(StringBuilder text, String phrase) {
        Pattern p = Pattern.compile("(?<![a-z0-9])" + Pattern.quote(phrase) + "(?![a-z0-9])");
        Matcher m = p.matcher(text);
        if (!m.find()) {
            return false;
        }
        text.replace(m.start(), m.end(), " ");
        return true;
    }

    private static LocalDate safeDate(int year, int month, int day) {
        try {
            return LocalDate.of(year, month, day);
        } catch (RuntimeException ex) {
            return null;
        }
    }

    private static Map<String, String> buildCityMap() {
        Map<String, String> map = new LinkedHashMap<>();
        map.put("dar el beida", "Casablanca");
        map.put("casablanca", "Casablanca");
        map.put("casa", "Casablanca");
        map.put("rabat", "Rabat");
        map.put("rbatt", "Rabat");
        map.put("marrakech", "Marrakech");
        map.put("marrakesh", "Marrakech");
        map.put("kech", "Marrakech");
        map.put("tanger", "Tanger");
        map.put("tangier", "Tanger");
        map.put("tanja", "Tanger");
        map.put("el jadida", "El Jadida");
        map.put("jadida", "El Jadida");
        map.put("fes", "Fès");
        map.put("fez", "Fès");
        map.put("agadir", "Agadir");
        map.put("sale", "Salé");
        map.put("temara", "Témara");
        map.put("meknes", "Meknès");
        map.put("oujda", "Oujda");
        map.put("kenitra", "Kénitra");
        map.put("tetouan", "Tétouan");
        map.put("mohammedia", "Mohammédia");
        map.put("essaouira", "Essaouira");
        map.put("settat", "Settat");
        map.put("benguerir", "Benguerir");
        map.put("ifrane", "Ifrane");
        return map;
    }

    private static Map<String, Month> buildMonthMap() {
        Map<String, Month> map = new LinkedHashMap<>();
        map.put("janvier", Month.JANUARY);
        map.put("january", Month.JANUARY);
        map.put("fevrier", Month.FEBRUARY);
        map.put("february", Month.FEBRUARY);
        map.put("mars", Month.MARCH);
        map.put("march", Month.MARCH);
        map.put("avril", Month.APRIL);
        map.put("april", Month.APRIL);
        map.put("mai", Month.MAY);
        map.put("may", Month.MAY);
        map.put("juin", Month.JUNE);
        map.put("june", Month.JUNE);
        map.put("juillet", Month.JULY);
        map.put("july", Month.JULY);
        map.put("aout", Month.AUGUST);
        map.put("august", Month.AUGUST);
        map.put("septembre", Month.SEPTEMBER);
        map.put("september", Month.SEPTEMBER);
        map.put("octobre", Month.OCTOBER);
        map.put("october", Month.OCTOBER);
        map.put("novembre", Month.NOVEMBER);
        map.put("november", Month.NOVEMBER);
        map.put("decembre", Month.DECEMBER);
        map.put("december", Month.DECEMBER);
        return map;
    }
}
