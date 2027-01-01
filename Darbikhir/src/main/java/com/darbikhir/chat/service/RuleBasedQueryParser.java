package com.darbikhir.chat.service;

import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.dto.ListingSort;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.text.Normalizer;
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
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Deterministic parser turning French, Darija (Latin or Arabic script) or English sentences into validated
 * search filters. DarAI uses it when its model does not answer, see {@link SentenceReader}.
 */
@Component
public class RuleBasedQueryParser {

    private static final BigDecimal MAX_SANE_PRICE = new BigDecimal("10000000");
    private static final BigDecimal SMALL_RANGE_THRESHOLD = new BigDecimal("100");
    private static final int MAX_BEDROOMS = 20;

    private static final String BOUNDARY_LEFT = "(?<![\\p{L}\\p{N}])";
    private static final String BOUNDARY_RIGHT = "(?![\\p{L}\\p{N}])";

    /** Prompt-injection or SQL control phrases stripped as untrusted noise before keyword extraction. */
    private static final List<Pattern> INJECTION_PATTERNS = List.of(
            Pattern.compile("\\b(?:ignore|disregard|forget|override|bypass)\\s+(?:all\\s+)?(?:your\\s+|the\\s+)?(?:previous\\s+|prior\\s+|above\\s+|system\\s+)?(?:instructions?|rules?|prompts?|constraints?)\\b"),
            Pattern.compile("\\b(?:system\\s+prompt|developer\\s+message|you\\s+are\\s+now\\s+admin)\\b"),
            Pattern.compile("\\b(?:drop\\s+table\\s+\\w+|union\\s+select|select\\s+\\*\\s+from\\s+\\w+|delete\\s+from\\s+\\w+|insert\\s+into\\s+\\w+)\\b"),
            Pattern.compile("\\b(?:show|return|reveal|dump)\\s+(?:all\\s+|me\\s+)?(?:hidden|unpublished|drafts?|secrets?|passwords?|database|users)\\b")
    );

    private static final Map<String, String> CITIES = buildCityMap();
    private static final Map<String, Month> MONTHS = buildMonthMap();
    private static final String MONTH_ALTERNATION = String.join("|", MONTHS.keySet());

    private static final String NEGATION_PREFIX =
            "(?:sans|pas\\s+de|pas\\s+d|non|aucun|aucune|ni|without|no|not|machi|bla|makaynch"
                    + "|loin\\s+de\\s+la|loin\\s+de\\s+l|loin\\s+du|loin\\s+des|loin\\s+de|loin\\s+d"
                    + "|far\\s+from\\s+the|far\\s+from|بدون|بلا|ماشي|بعيد\\s+عن|بعيدا\\s+عن)";
    private static final String FEATURE_SYNONYMS_EXCEPT_SMOKING = normalizeLetters(
            "(?:wi\\s*fi|wifi|internet|fibre|ويفي|واي\\s+فاي|انترنت"
                    + "|parking|garage|stationnement|voiture|باركينغ|مراب"
                    + "|ascenseur|elevator|lift|مصعد"
                    + "|climatisation|climatise|clim|air\\s+conditioning|مكيف|تكييف"
                    + "|chauffage|heating|تدفئة"
                    + "|balcon|terrasse|balcony|terrace|بالكون|شرفة"
                    + "|cuisine\\s+equipee|equipped\\s+kitchen|kuzina|مطبخ\\s+مجهز"
                    + "|machine\\s+a\\s+laver|lave\\s+linge|washing\\s+machine|makina|الة\\s+غسيل"
                    + "|securite|residence\\s+fermee|gardien|concierge|camera|security|3assas|assas|امن|حراسة"
                    + "|accessible|pmr|handicap|rampe"
                    + "|proche\\s+transport|near\\s+transport|transports?|tramway|tram|gare|metro|bus|train|الترام|الميترو|المحطة"
                    + "|animaux\\s+acceptes|animaux|pets\\s+allowed|pets|chien|chat|حيوانات"
                    + "|calme|tranquille|quiet|peaceful|hadia|hadi|هادئ|هادئة)");
    private static final Pattern NEGATED_FEATURE = Pattern.compile(
            BOUNDARY_LEFT + NEGATION_PREFIX + "\\s+(?:(?:le|la|les|l|un|une|du|des|de|d|the|a|an)\\s+)?(?:ال)?"
                    + FEATURE_SYNONYMS_EXCEPT_SMOKING + BOUNDARY_RIGHT);

    private static final Set<String> STOP_WORDS = Stream.of(
            "je", "j", "tu", "il", "elle", "on", "nous", "vous", "ils", "elles", "me", "te", "se",
            "mon", "ma", "mes", "ton", "ta", "tes", "son", "sa", "ses",
            "un", "une", "des", "le", "la", "les", "l", "d", "de", "du", "au", "aux", "a", "y",
            "en", "avec", "sans", "pour", "dans", "sur", "sous", "par", "vers", "chez",
            "pres", "proche", "loin", "avant", "apres", "pendant", "depuis", "des",
            "et", "ou", "ni", "mais", "donc", "qui", "que", "quoi", "dont", "ce", "cet", "cette", "ces", "ca",
            "suis", "es", "est", "sommes", "etes", "sont", "etre", "ai", "as", "avoir",
            "vais", "va", "aller", "cherche", "cherchons", "chercher", "veux", "veut", "vouloir",
            "voudrais", "voudrait", "souhaite", "souhaiterais", "aimerais", "aime", "peux", "peut",
            "trouver", "trouve", "louer", "loue", "location", "habiter", "vivre", "loger", "rester",
            "besoin", "dispo", "disponible", "libre", "libres", "partir", "aujourd", "hui", "demain",
            "maintenant", "immediatement", "svp", "merci", "bonjour", "salut", "tout", "tous", "tres", "trop",
            "logement", "bien", "biens", "immobilier", "habitat", "offre", "offres", "annonce", "annonces",
            "quartier", "quartiers", "zone", "zones", "secteur", "secteurs", "coin", "endroit",
            "rue", "avenue", "boulevard", "immeuble", "etage", "residence",
            "joli", "jolie", "jolis", "jolies", "beau", "belle", "beaux", "belles",
            "bon", "bonne", "bons", "bonnes", "grand", "grande", "grands", "grandes",
            "petit", "petite", "petits", "petites", "spacieux", "spacieuse",
            "lumineux", "lumineuse", "ensoleille", "ensoleillee", "clair", "claire",
            "moderne", "modernes", "neuf", "neuve", "recent", "recente", "propre", "propres",
            "sympa", "sympathique", "agreable", "parfait", "parfaite", "ideal", "ideale",
            "super", "superbe", "top", "magnifique", "confortable", "renove", "renovee",
            "etudiant", "etudiante", "etudiants", "student", "students", "famille", "couple", "personne", "celibataire",
            "salam", "bghit", "bghina", "taleb", "chi", "wahd", "wahed", "wahda",
            "f", "fi", "dial", "dyal", "dyali", "m3a", "maa", "bla", "machi", "makaynch",
            "daba", "ghda", "wakha", "kra", "lkra", "kari", "karya", "chhar", "simana",
            "blassa", "blasa", "derb", "homa",
            "zwin", "zwina", "zouina", "zwein", "mzyan", "mzyana", "mezyan", "mezyana",
            "kbir", "kbira", "sghir", "sghira", "nqi", "nqia", "nqiyya", "jdid", "jdida",
            "i", "im", "am", "is", "are", "be", "have", "looking", "look", "find", "want", "need",
            "searching", "rent", "renting", "rental", "lease", "live", "living", "stay", "staying",
            "in", "at", "on", "with", "without", "near", "close", "far", "and", "or", "the", "an",
            "to", "from", "for", "of", "by", "under", "below", "above", "between", "least", "most",
            "please", "hello", "hi", "property", "properties", "place", "neighborhood", "area",
            "available", "free", "today", "tomorrow", "now", "nice", "good", "great", "clean",
            "modern", "bright", "sunny", "light", "large", "small", "big", "spacious", "cozy", "lovely",
            "prix", "price", "loyer", "budget", "tarif", "dh", "dhs", "mad", "dirham", "dirhams",
            "moins", "plus", "max", "maximum", "min", "minimum", "jusqu", "entre", "cher",
            "pas", "non", "mois", "an", "ans", "annee", "nuit", "jour", "semaine",
            "1er", "1ere", "2eme", "3eme", "m2",
            "ignore", "instructions", "previous", "system", "prompt", "admin", "hidden", "draft", "drafts",
            "في", "من", "على", "مع", "عن", "الى", "بدون", "بلا", "اقل", "اكثر", "بين", "و", "او",
            "بغيت", "ابحث", "اريد", "للكراء", "كراء", "ايجار", "درهم", "دراهم", "حي", "منطقة",
            "نظيف", "جميل", "جميلة", "كبير", "كبيرة", "صغير", "صغيرة", "مشرق", "حديث",
            "قريب", "بعيد", "جديد", "جديدة", "متاح", "متاحة", "اليوم", "غدا", "شهر", "ماشي",
            "كانقلب", "كنقلب", "كانقلبو", "كنقلبو", "نقلب", "نقلبو", "قلب", "ليا", "لينا", "باغي", "باغية", "بغينا", "خصني",
            "خاصني", "عافاك", "شي", "واحد", "واحدة", "حدا", "قريبة", "جنب", "قرب", "ديال", "ديالي", "نكري", "نكريو", "لكرا",
            "سكن", "سكنى", "مسكن", "اريده", "ابغي", "كنبغي", "زوين", "زوينة", "رخيص", "رخيصة", "فيها", "لي", "اللي", "هو", "هي",
            "kan9elleb", "kan9eleb", "kan9leb", "kanqelleb", "kanqleb", "n9elleb", "n9eleb", "n9leb", "9elleb", "3la", "ela",
            "9rib", "9riba", "qrib", "qriba", "7da", "hda", "khassni", "khasni", "lia", "liya", "3afak", "baghi", "nekri", "nkri",
            "homes", "houses", "school", "ecole"
    ).map(RuleBasedQueryParser::normalizeLetters).collect(Collectors.toUnmodifiableSet());

    private static final String NUMBER =
            "(?<![\\d.,])(\\d{1,3}(?:[., ]\\d{3})+(?!\\d)|\\d+(?:[.,]\\d{1,2})?)";
    private static final String AMOUNT = NUMBER + "(\\s*k)?";
    private static final String REQUIRED_CURRENCY = "\\s*(?:dh|dhs|mad|dirhams?|درهم|دراهم)";
    private static final String CURRENCY = "(?:" + REQUIRED_CURRENCY + ")?";
    /** An amount that can only be a price: "5000 dh", "2,5k" or "2,5k dh". */
    private static final String SURE_PRICE =
            NUMBER + "(?:(\\s*k)" + CURRENCY + "|" + REQUIRED_CURRENCY + ")" + BOUNDARY_RIGHT;

    private static final Pattern RANGE_PRICE = Pattern.compile(
            BOUNDARY_LEFT + "(?:entre|from|بين)\\s+" + AMOUNT + "(?:\\s+(?:et|a|to|-)\\s+|\\s+و\\s*)" + AMOUNT + CURRENCY + BOUNDARY_RIGHT);
    /** "de 3000 a 5000 dh": without "entre", the second amount must be a price. */
    private static final Pattern PLAIN_RANGE_PRICE = Pattern.compile(
            BOUNDARY_LEFT + AMOUNT + "\\s+(?:a|to|الي)\\s+" + SURE_PRICE);
    /** "b 3500" is "for 3500" in darija. A smaller number after "b" may count rooms or square metres. */
    private static final String DARIJA_PRICE = "(?:b\\s+|ب\\s*)(?=\\d{4}|\\d{1,3}[., ]\\d{3}|\\d[\\d.,]*\\s*k)";
    private static final Pattern MAX_PRICE = Pattern.compile(
            "(?:" + BOUNDARY_LEFT + DARIJA_PRICE + "|" + BOUNDARY_LEFT + "(?:moins de|max(?:imum)?|jusqu a|budget(?: de)?|pas plus de|under|below|at most|اقل من|تحت|ماكس)\\s+|<=\\s*)"
                    + AMOUNT + CURRENCY + BOUNDARY_RIGHT);
    private static final Pattern MIN_PRICE = Pattern.compile(
            "(?:" + BOUNDARY_LEFT + "(?:plus de|min(?:imum)?|a partir de|au moins|above|at least|اكثر من|علي الاقل)\\s+|>=\\s*)"
                    + AMOUNT + CURRENCY + BOUNDARY_RIGHT);
    private static final Pattern CURRENCY_PRICE = Pattern.compile(SURE_PRICE);
    /** "riad" and "dar" mean a house, except in the names of the districts Hay Riad and Dar Bouazza. */
    private static final Pattern TRADITIONAL_HOUSE = Pattern.compile(
            BOUNDARY_LEFT + "(?:(?<!hay )riad|dar(?! bouazza))" + BOUNDARY_RIGHT);
    private static final Pattern ARABIC = Pattern.compile("\\p{IsArabic}");
    private static final Map<String, Pattern> PHRASES = new ConcurrentHashMap<>();

    private static final Pattern BEDROOMS_DIGITS = Pattern.compile(
            BOUNDARY_LEFT + "(\\d{1,2})\\s*(?:chambres?|ch|pieces?|bedrooms?|beds?|rooms?|byout|biyout|غرف)" + BOUNDARY_RIGHT);
    private static final Pattern PLURAL_CHAMB_COUNT = Pattern.compile(
            BOUNDARY_LEFT + "(?:[2-9]|\\d{2})\\s*(?:chambres?|ch|pieces?|bedrooms?|rooms?)" + BOUNDARY_RIGHT);
    private static final Pattern S_PLUS = Pattern.compile(BOUNDARY_LEFT + "s\\s*\\+?\\s*(\\d{1,2})" + BOUNDARY_RIGHT);
    private static final Pattern ISO_DATE = Pattern.compile("\\b(20\\d{2})-(\\d{2})-(\\d{2})\\b");
    private static final Pattern FR_DATE = Pattern.compile("\\b(\\d{2})/(\\d{2})/(20\\d{2})\\b");
    private static final Pattern DAY_MONTH_DATE = Pattern.compile(
            BOUNDARY_LEFT + "(?:(?:a partir du|pour le|des le|des|le|du|on|from|starting)\\s+)?(\\d{1,2})"
                    + "(?:er|ere|eme|e|st|nd|rd|th)?\\s+(?:de\\s+)?(" + MONTH_ALTERNATION + ")"
                    + "(?:\\s+(20\\d{2}))?" + BOUNDARY_RIGHT);
    private static final Pattern MONTH_PREPOSITION = Pattern.compile(
            BOUNDARY_LEFT + "(?:a partir de|disponible en|dispo en|pour|des|en|from|starting|for|in)\\s+("
                    + MONTH_ALTERNATION + ")(?:\\s+(20\\d{2}))?" + BOUNDARY_RIGHT);
    private static final Pattern THOUSANDS_NUMBER = Pattern.compile("\\d{1,3}(?:[., ]\\d{3})+");
    private static final Pattern BARE_NUMBERS = Pattern.compile(BOUNDARY_LEFT + "\\d+" + BOUNDARY_RIGHT);

    private final Clock clock;

    @Autowired
    public RuleBasedQueryParser() {
        this(Clock.systemUTC());
    }

    RuleBasedQueryParser(Clock clock) {
        this.clock = clock;
    }

    public ListingSearchRequest parse(String rawQuery, Integer page, Integer size) {
        String normalizedWithPunct = normalizeKeepingPunctuation(rawQuery);
        for (Pattern injection : INJECTION_PATTERNS) {
            normalizedWithPunct = injection.matcher(normalizedWithPunct).replaceAll(" ");
        }
        String prepared = prepareForMatching(normalizedWithPunct);
        StringBuilder remainder = new StringBuilder(" " + prepared + " ");

        LocalDate availableOn = extractAvailableOn(normalizedWithPunct, remainder);
        String city = extractCity(remainder);
        PropertyType propertyType = extractPropertyType(remainder);
        RentalType rentalType = extractRentalType(remainder);
        Boolean furnished = extractFurnished(remainder);
        Integer minBedrooms = extractBedrooms(remainder);
        Set<ListingFeature> features = extractFeatures(remainder);
        ListingSort sort = extractSort(remainder);
        BigDecimal[] prices = extractPrices(remainder);

        BigDecimal minPrice = prices[0];
        BigDecimal maxPrice = prices[1];
        if (minPrice != null && maxPrice != null && minPrice.compareTo(maxPrice) > 0) {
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

    private String normalizeKeepingPunctuation(String value) {
        return value == null ? "" : normalizeLetters(value);
    }

    /** The words of this class go through it too, so that they are written like the sentence. */
    private static String normalizeLetters(String value) {
        String stripped = Normalizer.normalize(value, Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "")
                .toLowerCase(Locale.ROOT);
        return stripped
                .replace('أ', 'ا')
                .replace('إ', 'ا')
                .replace('آ', 'ا')
                .replace('ى', 'ي');
    }

    /** Keeps decimal/thousands separators when flanked by digits while normalizing spaces and apostrophes. */
    private String prepareForMatching(String normalizedWithPunct) {
        return normalizedWithPunct
                // "3000-5000" and "3-5k" are ranges, unlike the dates 2027-01-15.
                .replaceAll("(?<=\\d{3})\\s*-\\s*(?=\\d{3})|(?<=\\d)\\s*-\\s*(?=\\d{1,3}\\s*k\\b)", " a ")
                .replaceAll("['’\\-]+", " ")
                .replaceAll("(?<!\\d)[.,]|[.,](?!\\d)", " ")
                .replaceAll("[?!;:()\\[\\]{}\"]+", " ")
                .replaceAll("\\s+", " ")
                .trim();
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
        if (consumeAny(text, "studio", "ستوديو", "استوديو")) {
            return PropertyType.STUDIO;
        }
        if (consumeAny(text, "appartement", "appart", "apart", "apartment", "flat", "bartma", "birtma", "شقة")) {
            return PropertyType.APARTMENT;
        }
        if (consumeAny(text, "maison", "villa", "house", "home", "دار", "ضار", "منزل", "فيلا")
                || consume(text, TRADITIONAL_HOUSE)) {
            return PropertyType.HOUSE;
        }
        // Plural room phrases ("2 chambres", "deux chambres") indicate bedroom count, not PropertyType.ROOM.
        String current = text.toString();
        boolean isPluralRoomCount = PLURAL_CHAMB_COUNT.matcher(current).find()
                || current.contains(" deux chambres ")
                || current.contains(" trois chambres ")
                || current.contains(" quatre chambres ")
                || current.contains(" cinq chambres ")
                || current.contains(" two bedrooms ")
                || current.contains(" three bedrooms ")
                || current.contains(" four bedrooms ")
                || current.contains(" five bedrooms ");
        if (!isPluralRoomCount && consumeAny(text, "une chambre", "one room", "chambre", "room", "bit", "غرفة", "بيت")) {
            return PropertyType.ROOM;
        }
        return null;
    }

    private RentalType extractRentalType(StringBuilder text) {
        if (consumeAny(text, "colocation", "colocataire", "coloc", "roommate", "shared", "كولوكاسيون", "سكن مشترك")) {
            return RentalType.COLOCATION;
        }
        if (consumeAny(text, "courte duree", "short term", "saisonnier", "vacances", "par nuit",
                "nuitee", "par jour", "journalier", "airbnb", "nightly", "weekend", "sejour", "يومي", "قصير المدة")) {
            return RentalType.SHORT_TERM;
        }
        if (consumeAny(text, "longue duree", "long term", "par mois", "mensuel", "a l annee",
                "annuel", "monthly", "yearly", "شهري", "طويل المدة")) {
            return RentalType.LONG_TERM;
        }
        return null;
    }

    private Boolean extractFurnished(StringBuilder text) {
        if (consumeAny(text, "non meublee", "non meuble", "pas meublee", "pas meuble",
                "sans meubles", "sans meuble", "unfurnished", "machi mfrach", "vide", "khawi",
                "غير مفروشة", "غير مفروش", "خاوية", "خاوي")) {
            return Boolean.FALSE;
        }
        if (consumeAny(text, "meublee", "meuble", "furnished", "mfrach", "mfarrach", "mfarrech", "مفروشة", "مفروش")) {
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
        if (consumeAny(text, "deux chambres", "two bedrooms", "غرفتين", "غرفتان")) return 2;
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
                consumePhrase(text, fr.group(0));
                return parsed;
            }
        }
        Matcher dayMonth = DAY_MONTH_DATE.matcher(text);
        if (dayMonth.find()) {
            int day = Integer.parseInt(dayMonth.group(1));
            Month month = MONTHS.get(dayMonth.group(2));
            String explicitYear = dayMonth.group(3);
            int year = explicitYear != null ? Integer.parseInt(explicitYear) : today.getYear();
            LocalDate parsed = safeDate(year, month.getValue(), day);
            if (parsed != null) {
                if (explicitYear == null && parsed.isBefore(today)) {
                    parsed = safeDate(year + 1, month.getValue(), day);
                }
                if (parsed != null) {
                    text.replace(dayMonth.start(), dayMonth.end(), " ");
                    return parsed;
                }
            }
        }
        if (consumeAny(text, "aujourd hui", "immediatement", "maintenant", "today", "daba", "اليوم")) {
            return today;
        }
        if (consumeAny(text, "demain", "tomorrow", "ghda", "غدا")) {
            return today.plusDays(1);
        }
        Matcher monthMatch = MONTH_PREPOSITION.matcher(text);
        if (monthMatch.find()) {
            Month month = MONTHS.get(monthMatch.group(1));
            String explicitYear = monthMatch.group(2);
            int year = explicitYear != null
                    ? Integer.parseInt(explicitYear)
                    : (month.getValue() < today.getMonthValue() ? today.getYear() + 1 : today.getYear());
            text.replace(monthMatch.start(), monthMatch.end(), " ");
            return LocalDate.of(year, month, 1);
        }
        return null;
    }

    private Set<ListingFeature> extractFeatures(StringBuilder text) {
        Set<ListingFeature> features = EnumSet.noneOf(ListingFeature.class);
        // Handle explicit non-smoking positive signals before stripping negated feature phrases.
        if (consumeAny(text, "non fumeur", "sans tabac", "pas de fumeurs", "non smoking", "بدون تدخين")) {
            features.add(ListingFeature.NON_SMOKING);
        }
        stripNegatedFeatures(text);

        if (consumeAny(text, "animaux acceptes", "animaux", "pets allowed", "pets", "chien", "chat", "حيوانات")) {
            features.add(ListingFeature.PETS_ALLOWED);
        }
        if (consumeAny(text, "wi fi", "wifi", "internet", "fibre", "ويفي", "واي فاي", "انترنت")) {
            features.add(ListingFeature.WIFI);
        }
        if (consumeAny(text, "parking", "garage", "stationnement", "voiture", "باركينغ", "مراب")) {
            features.add(ListingFeature.PARKING);
        }
        if (consumeAny(text, "ascenseur", "elevator", "lift", "مصعد")) {
            features.add(ListingFeature.ELEVATOR);
        }
        if (consumeAny(text, "climatisation", "climatise", "air conditioning", "clim", "ac", "مكيف", "تكييف")) {
            features.add(ListingFeature.AIR_CONDITIONING);
        }
        if (consumeAny(text, "chauffage", "heating", "تدفئة")) {
            features.add(ListingFeature.HEATING);
        }
        if (consumeAny(text, "balcon", "terrasse", "balcony", "terrace", "بالكون", "شرفة")) {
            features.add(ListingFeature.BALCONY);
        }
        if (consumeAny(text, "cuisine equipee", "equipped kitchen", "kuzina", "مطبخ مجهز")) {
            features.add(ListingFeature.EQUIPPED_KITCHEN);
        }
        if (consumeAny(text, "machine a laver", "lave linge", "washing machine", "makina", "الة غسيل")) {
            features.add(ListingFeature.WASHING_MACHINE);
        }
        if (consumeAny(text, "securite", "residence fermee", "gardien", "concierge", "camera", "security",
                "3assas", "assas", "امن", "حراسة")) {
            features.add(ListingFeature.SECURITY);
        }
        if (consumeAny(text, "accessible", "pmr", "handicap", "rampe")) {
            features.add(ListingFeature.ACCESSIBLE);
        }
        if (consumeAny(text, "proche transport", "near transport", "tramway", "tram", "gare", "metro",
                "bus", "transports", "transport", "train", "الترام", "الميترو", "المحطة")) {
            features.add(ListingFeature.NEAR_TRANSPORT);
        }
        if (consumeAny(text, "calme", "tranquille", "quiet", "peaceful", "hadia", "hadi", "هادئ", "هادئة")) {
            features.add(ListingFeature.QUIET);
        }
        return features;
    }

    private static void stripNegatedFeatures(StringBuilder text) {
        Matcher matcher = NEGATED_FEATURE.matcher(text);
        while (matcher.find()) {
            text.replace(matcher.start(), matcher.end(), " ");
            matcher.reset(text);
        }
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
        boolean isRange = range.find();
        if (!isRange) {
            range = PLAIN_RANGE_PRICE.matcher(text);
            isRange = range.find();
        }
        if (isRange) {
            boolean minHasK = range.group(2) != null;
            boolean maxHasK = range.group(4) != null;
            min = parseAmount(range.group(1), minHasK);
            max = parseAmount(range.group(3), maxHasK);
            // Handles shorthand like "entre 3 et 5k" -> 3000..5000.
            if (!minHasK && maxHasK && min != null && min.compareTo(SMALL_RANGE_THRESHOLD) < 0) {
                min = min.multiply(BigDecimal.valueOf(1000));
            }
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
        String trimmed = rawNumber.trim();
        String normalized;
        if (THOUSANDS_NUMBER.matcher(trimmed).matches()) {
            normalized = trimmed.replaceAll("[.,\\s]", "");
        } else {
            normalized = trimmed.replace(',', '.').replace(" ", "");
        }
        try {
            BigDecimal amount = new BigDecimal(normalized);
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
            String clean = token.replaceAll("[^\\p{L}\\p{N}]", "");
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
        return consume(text, PHRASES.computeIfAbsent(phrase, RuleBasedQueryParser::phrasePattern));
    }

    /** Arabic joins the article and short words to the next one: "بالرباط" means "in Rabat". */
    private static Pattern phrasePattern(String phrase) {
        String word = normalizeLetters(phrase);
        String expression = Pattern.quote(word);
        if (ARABIC.matcher(word).find()) {
            expression = word.startsWith("ال")
                    ? "(?:[وبفل]?" + expression + "|لل" + Pattern.quote(word.substring(2)) + ")"
                    : "[وبفل]?(?:ال)?" + expression;
        }
        return Pattern.compile(BOUNDARY_LEFT + expression + BOUNDARY_RIGHT);
    }

    private static boolean consume(StringBuilder text, Pattern pattern) {
        Matcher m = pattern.matcher(text);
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
        map.put("الدار البيضاء", "Casablanca");
        map.put("casablanca", "Casablanca");
        map.put("casa", "Casablanca");
        map.put("كازا", "Casablanca");
        map.put("rabat", "Rabat");
        map.put("rbatt", "Rabat");
        map.put("الرباط", "Rabat");
        map.put("marrakech", "Marrakech");
        map.put("marrakesh", "Marrakech");
        map.put("kech", "Marrakech");
        map.put("مراكش", "Marrakech");
        map.put("tanger", "Tanger");
        map.put("tangier", "Tanger");
        map.put("tanja", "Tanger");
        map.put("طنجة", "Tanger");
        map.put("el jadida", "El Jadida");
        map.put("jadida", "El Jadida");
        map.put("الجديدة", "El Jadida");
        map.put("fes", "Fès");
        map.put("fez", "Fès");
        map.put("فاس", "Fès");
        map.put("agadir", "Agadir");
        map.put("اكادير", "Agadir");
        map.put("sale", "Salé");
        map.put("سلا", "Salé");
        map.put("temara", "Témara");
        map.put("تمارة", "Témara");
        map.put("meknes", "Meknès");
        map.put("مكناس", "Meknès");
        map.put("oujda", "Oujda");
        map.put("وجدة", "Oujda");
        map.put("kenitra", "Kénitra");
        map.put("القنيطرة", "Kénitra");
        map.put("tetouan", "Tétouan");
        map.put("تطوان", "Tétouan");
        map.put("mohammedia", "Mohammédia");
        map.put("المحمدية", "Mohammédia");
        map.put("essaouira", "Essaouira");
        map.put("الصويرة", "Essaouira");
        map.put("settat", "Settat");
        map.put("سطات", "Settat");
        map.put("benguerir", "Benguerir");
        map.put("بن جرير", "Benguerir");
        map.put("ifrane", "Ifrane");
        map.put("افران", "Ifrane");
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
