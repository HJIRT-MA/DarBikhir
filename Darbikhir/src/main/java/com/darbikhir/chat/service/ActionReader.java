package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ActionType;
import com.darbikhir.listing.dto.ListingSearchRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.util.Map;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Recognizes the most usual orders without the model, which is small and sometimes explains instead of acting.
 * It only prepares a card, so a sentence read wrongly changes nothing.
 */
@Component
class ActionReader {

    private static final String START = "(?<![\\p{L}\\p{N}])";
    private static final String END = "(?![\\p{L}\\p{N}])";
    /** In Arabic, "and", "in", "to" and "the" are written with the next word. */
    private static final String JOINED = "(?:[وفلب]?ال|[وفلب]|لل)?";

    private static final Pattern QUESTION = words(
            "comment|how|kifach|kifash|kifch|كيفاش|كيف|pourquoi|why|3lach|علاش|c'est quoi|what is|chno hiya|شنو هي");
    private static final Pattern COMMUNITY = words(
            "communaut[ée]s?|commu|community|communities|groupes?|groups?|grouppe|jama3a|majmou3a|mjmou3a|tajamo3"
                    + "|tajammo3|تجمع|مجموعة|مجموعه|كوميونوتي|كومينوتي|كوميونيتي|جماعة|مجتمع|كروب|گروب|جروب");
    private static final Pattern CREATE = words(
            "cr[ée]er|cr[ée]e|cr[ée]ons|cr[ée]es|ouvrir|lancer|monter|fonder|faire|create|start|make|open|set up|build"
                    + "|n[9q]a?dd?|n[9q]ad|n[9q]ado|nsaweb|nsawb|nssaweb|sawb|saweb|ndir|ndiro|dir|dirli|ncr[ée]er?|ncreyi"
                    + "|n7ell?|nbda|nkhle9|khle9"
                    + "|نقاد|نقادو|نقد|قاد|قاد ليا|نصاوب|نصايب|صاوب|صايب|ندير|نديرو|دير|نكريي|كريي|نخلق|خلق|اخلق|نحل|نفتح"
                    + "|ننشئ|انشاء|إنشاء|أنشئ|انشئ|إنشئ|اعمل|نبدا");
    private static final Pattern POST = words(
            "posts?|poste|publications?|bosts?|lpost|بوست|لبوست|بوسط|منشور|بوستات");
    private static final Pattern WRITE = words(
            "publier|publie|publiez|poster|[ée]crire|[ée]cris|mettre|mets|ajouter|ajoute|faire|fais|cr[ée]er|cr[ée]e"
                    + "|write|post|publish|add|make|create|n7et|7et|n7ett|7ett|nkteb|kteb|ndir|dir|nzid|zid|nposter|nnecher|necher"
                    + "|نحط|حط|نكتب|كتب|اكتب|أكتب|ندير|دير|نزيد|زيد|ننشر|نشر|انشر|أنشر");
    private static final Pattern LISTING = words(
            "annonces?|l'annonce|listings?|ad|لانونص|لانونس|اعلان|إعلان"
                    + "|(?:mon|ma|notre|my|our) (?:\\p{L}+ )?(?:appartement|appart|studio|maison|villa|chambre|logement|bien"
                    + "|apartment|flat|house|room|home|place)"
                    + "|(?:dari|darna|bertmti|lbertma dyali|dar dyali|studio dyali|appartement dyali)"
                    + "|داري|دارنا|برطمتي|(?:ال)?(?:برطمة|دار|ضار|شقة|ستوديو|بيت|استوديو) ديالي|شقتي|منزلي");
    private static final Pattern PUBLISH = words(
            "publier|publie|publiez|poster|mettre|d[ée]poser|ajouter|ajoute|cr[ée]er|cr[ée]e|louer|faire"
                    + "|publish|post|list|add|create|advertise|rent out|put"
                    + "|nnecher|necher|npublier|n7et|7et|nzid|ndir|nkri|npublie"
                    + "|ننشر|نشر|انشر|أنشر|نحط|حط|نزيد|زيد|ندير|نكري|نبوبلي|إضافة|اضافة|أضف|اضف");
    /** Nobody searches with these verbs: with them, "a studio" is enough, without "my" or "listing". */
    private static final Pattern PUT_ONLINE = words(
            "publier|publie|publiez|d[ée]poser|d[ée]pose|(?:mettre|mets) en (?:ligne|location)"
                    + "|publish|advertise|rent out|list|nnecher|necher|npublier|npublie|n7et|7et|n7ett|7ett"
                    + "|ننشر|نشر|انشر|أنشر|نحط|حط|نبوبلي");
    /** "This listing" is one on the screen, and "search" is not "publish". */
    private static final Pattern NOT_NEW = words(
            "cette|ces|celle|celle-ci|this|that|these|had|hadi|hado|dak|هاد|هادي|هذا|هذه|هادو|favoris?|favorites?|lfavoris|المفضلة"
                    + "|cherche|chercher|recherche|trouver|find|looking|search|n9elleb|kan9elleb|9elleb|نقلب|كنقلب|كانقلب"
                    + "|modifier|supprimer|archiver|retirer|edit|change|delete|remove|archive|nbddel|bddel|n7eyyed"
                    + "|نبدل|بدل|نحيد|حيد|نمسح|مسح|voir|show|see|montre|nchouf|نشوف|وريني|mes annonces|my listings");
    private static final Pattern OFFER = words(
            "offre|offer|3ard|3rd|l3ard|عرض|عرضا|proposition");
    private static final Pattern PROPOSE = words(
            "faire|fais|propose|proposer|make|send|envoyer|envoie|submit|n9ddem|n9eddem|9ddem|nqeddem|ndir|dir|nsift|n3ti"
                    + "|نقدم|قدم|أقدم|اقدم|ندير|دير|نعطي|نصيفط|صيفط|تقديم|أعرض|نعرض");
    private static final Pattern ANSWERS_AN_OFFER = words(
            "accepte|accepter|refuse|refuser|annule|annuler|contre|contre-offre|accept|reject|cancel|counter"
                    + "|n9bel|9bel|nerfed|rfed|نقبل|قبل|نرفض|رفض|لغي|visite|visit|زيارة");
    /** What only the member does, by hand, or what the application does not have. */
    private static final Map<String, Pattern> MANUAL = Map.of(
            "manual.deleteAccount", Pattern.compile(
                    "(?iu)(?:supprim|effac|ferm|delete|remove|close|(?:n?mse?7|n?7eyy?ed)|مسح|نمسح|حذف|احذف|حيد|نحيد|إغلاق)"
                            + ".{0,20}(?:compte|account|lcompte|حساب|كونط)"),
            "manual.password", Pattern.compile(
                    "(?iu)(?:mot de passe|password|mdp|modpass|code secret|كلمة السر|كلمة المرور|الموت دو باس)"),
            "manual.payment", Pattern.compile(
                    "(?iu)" + START + "(?:payer|paye|paie|payez|virement|pay|nkhelles|nkhles|khelles|نخلص|خلص|أدفع|ادفع)" + END
                            + ".{0,25}(?:loyer|caution|avance|propri[ée]taire|rent|deposit|owner|lkra|moul|الكراء|كرا|العربون|التسبيق|مول)"),
            "manual.alert", Pattern.compile(
                    "(?iu)(?:alerte|pr[ée]viens[- ]moi|avertis[- ]moi|notify me when|alert me|let me know when"
                            + "|3lemni|nebbehni|نبهني|علمني ملي|تنبيه)"));
    private static final Pattern AREA = Pattern.compile(
            "(?<![\\p{L}\\p{N}.,])(\\d{1,5})\\s?(?:m²|m2|m\\^2|m[eè]tres? carr[ée]s?|square met(?:er|re)s?|sqm|متر مربع|متر)"
                    + "(?![\\p{L}\\p{N}])", Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final Pattern NAME = Pattern.compile(
            "(?:appel[ée]e?s?|nomm[ée]e?s?|qui s'appelle|s'appelle|intitul[ée]e?s?|du nom de|nom ?:|au nom de"
                    + "|called|named|name is|titled"
                    + "|" + START + "(?:smiy?t?ha|smiy?to|smiy?tou|smitha|smito|smiytha|smiyto|semmiha|smmiha|b smiyt|b smiya)" + END
                    + "|سميتو|سميتها|سميتهم|سميته|سميها|سميه|سميوها|اسمها|اسمو|اسمه|إسمها|إسمه|باسم|بإسم|بسمية|بسميت|سمية)"
                    + "\\s*[:=]?\\s*[«\"“']?\\s*([^\\n,،.!?؟;«»\"“”]{2,80})",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final Pattern QUOTED = Pattern.compile("[«\"“]\\s*([^«»\"“”]{2,200}?)\\s*[»\"”]");
    /** The name ends where another part of the sentence starts. */
    private static final Pattern AFTER_NAME = Pattern.compile(
            "\\s+(?:qui|avec|with|where|about|et (?:d[ée]cris|ajoute)|and (?:describe|add)|w fiha|fiha|bach|و ?فيها|فيها|باش|وصفها)"
                    + "\\s.*$", Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    /** "A post in Casablanca": probably a community, without the word. */
    private static final Pattern IN = Pattern.compile(
            START + "(?:dans|in|sur|f|fi|ف|في)\\s+(\\p{L}[\\p{L}\\p{N} '-]{1,40})$",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final Pattern CONTENT = Pattern.compile("[:：]\\s*(.{2,})$", Pattern.DOTALL);

    private final RuleBasedQueryParser parser;
    private final SentenceReader sentenceReader;
    private final ActionFields fields;

    ActionReader(RuleBasedQueryParser parser, SentenceReader sentenceReader, ActionFields fields) {
        this.parser = parser;
        this.sentenceReader = sentenceReader;
        this.fields = fields;
    }

    /**
     * @param targetName community to write in, or null
     * @param isGuess    the sentence does not say that it is a community
     */
    record Order(ActionDraft draft, String targetName, boolean isGuess) {

        Order(ActionDraft draft, String targetName) {
            this(draft, targetName, false);
        }
    }

    /** Quick and without any search, to know whether a sentence can be answered when the model is off. */
    static Optional<ActionType> typeOf(String message) {
        String text = message.replace('’', '\'');
        if (QUESTION.matcher(text).find()) {
            return Optional.empty();
        }
        if (OFFER.matcher(text).find() && PROPOSE.matcher(text).find() && !ANSWERS_AN_OFFER.matcher(text).find()) {
            return Optional.of(ActionType.MAKE_OFFER);
        }
        // What comes after the colon is the post itself, and may contain any word.
        String order = CONTENT.matcher(text).replaceFirst("");
        if (WRITE.matcher(order).find() && POST.matcher(order).find() && !NOT_NEW.matcher(order).find()) {
            return Optional.of(ActionType.WRITE_POST);
        }
        if (CREATE.matcher(text).find() && COMMUNITY.matcher(text).find()
                && !words("dans|in|rejoindre|join").matcher(text).find()) {
            return Optional.of(ActionType.CREATE_COMMUNITY);
        }
        if (PUBLISH.matcher(text).find() && LISTING.matcher(text).find() && !NOT_NEW.matcher(text).find()) {
            return Optional.of(ActionType.PUBLISH_LISTING);
        }
        if (PUT_ONLINE.matcher(text).find() && MemberWords.speakOfAHome(text)
                && !COMMUNITY.matcher(text).find() && !NOT_NEW.matcher(text).find()) {
            return Optional.of(ActionType.PUBLISH_LISTING);
        }
        return Optional.empty();
    }

    /** Key of the text that says what DarAI does not do. */
    static Optional<String> manual(String message) {
        String text = CONTENT.matcher(message.replace('’', '\'')).replaceFirst("");
        return MANUAL.entrySet().stream().filter(entry -> entry.getValue().matcher(text).find())
                .map(Map.Entry::getKey).sorted().findFirst();
    }

    Optional<Order> read(String message, Jwt jwt) {
        String text = message.replace('’', '\'').strip();
        return typeOf(text).map(type -> switch (type) {
            case CREATE_COMMUNITY -> new Order(newCommunity(text, jwt), null);
            case WRITE_POST -> newPost(text, jwt);
            case MAKE_OFFER -> new Order(newOffer(text, jwt), null);
            default -> new Order(newListing(text, jwt), null);
        });
    }

    private ActionDraft newOffer(String text, Jwt jwt) {
        ActionDraft draft = ActionDraft.of(ActionType.MAKE_OFFER);
        ListingSearchRequest understood = parser.parse(text, 0, 1);
        BigDecimal amount = understood.maxPrice() != null ? understood.maxPrice() : understood.minPrice();
        return amount == null ? draft
                : fill(draft, "amount", amount.toPlainString(), jwt).orElse(draft);
    }

    private ActionDraft newCommunity(String text, Jwt jwt) {
        ActionDraft draft = ActionDraft.of(ActionType.CREATE_COMMUNITY);
        return nameIn(text).flatMap(name -> fill(draft, "name", name, jwt)).orElse(draft);
    }

    private static Optional<String> nameIn(String text) {
        Matcher named = NAME.matcher(text);
        if (named.find()) {
            return Optional.of(AFTER_NAME.matcher(named.group(1)).replaceAll("").strip());
        }
        Matcher quoted = QUOTED.matcher(text);
        return quoted.find() ? Optional.of(quoted.group(1)) : Optional.empty();
    }

    private Order newPost(String text, Jwt jwt) {
        ActionDraft draft = ActionDraft.of(ActionType.WRITE_POST);
        Matcher content = CONTENT.matcher(text);
        String order = text;
        if (content.find()) {
            order = text.substring(0, content.start());
            draft = fill(draft, "body", content.group(1).strip(), jwt).orElse(draft);
        }
        Matcher community = COMMUNITY.matcher(order);
        String name = null;
        if (community.find()) {
            name = nameIn(order).orElse(order.substring(community.end()))
                    .replaceAll("[«»\"“”.,!?؟،]", " ").strip()
                    .replaceFirst("(?iu)^(?:de|des|du|d'|of|dyal|dial|ديال|تاع)\\s*", "").strip();
        }
        if (name == null) {
            Matcher place = IN.matcher(order.strip());
            return new Order(draft, place.find() ? place.group(1).strip() : null, true);
        }
        return new Order(draft, name.length() < 2 ? null : name);
    }

    /** The words of a search describe the home as well; only the order itself is taken away. */
    private ActionDraft newListing(String text, Jwt jwt) {
        String home = PUBLISH.matcher(text).replaceAll(" ").replaceAll(
                "(?iu)" + START + "(?:je|j'|veux|voudrais|mon|ma|mes|une?|annonces?|bghit|bghina|i|want|to|my|an?|listing"
                        + "|bien|logement|dyali|pour|l'annonce|en ligne|online"
                        + "|بغيت|بغينا|ديالي|إعلان|اعلان|أريد|اريد)" + END, " ").strip();
        Matcher area = AREA.matcher(home);
        // The number of square metres is neither a price nor a number of rooms.
        ListingSearchRequest understood = parser.parse(area.replaceAll(" "), 0, 1);
        ActionDraft draft = ActionDraft.of(ActionType.PUBLISH_LISTING);
        if (area.reset().find()) {
            draft = fill(draft, "area", area.group(1), jwt).orElse(draft);
        }
        if (understood.propertyType() != null) {
            draft = draft.with("propertyType", understood.propertyType().name());
        }
        BigDecimal price = understood.maxPrice() != null ? understood.maxPrice() : understood.minPrice();
        if (price != null) {
            draft = fill(draft, "price", price.toPlainString(), jwt).orElse(draft);
        }
        if (understood.minBedrooms() != null) {
            draft = draft.with("bedrooms", Integer.toString(understood.minBedrooms()));
        }
        if (understood.furnished() != null) {
            draft = draft.with("furnished", understood.furnished() ? "YES" : "NO");
        }
        if (understood.rentalType() != null) {
            draft = draft.with("rentalType", understood.rentalType().name());
        }
        ActionDraft known = draft;
        return sentenceReader.placeIn(understood, jwt)
                .flatMap(place -> fill(known, "place", place, jwt)).orElse(known);
    }

    private Optional<ActionDraft> fill(ActionDraft draft, String field, String text, Jwt jwt) {
        return fields.fill(draft, ActionSpec.of(draft.type()).field(field).orElseThrow(), text, jwt);
    }

    private static Pattern words(String words) {
        return Pattern.compile(START + JOINED + "(?:" + words + ")" + END,
                Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    }
}
