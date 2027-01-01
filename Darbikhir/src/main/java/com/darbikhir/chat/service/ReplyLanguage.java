package com.darbikhir.chat.service;

import java.util.Optional;
import java.util.regex.Pattern;

/** The language of a message. A small model follows a clear order better than "answer in the user's language". */
enum ReplyLanguage {

    FRENCH("French", "Je n’ai pas compris. Pouvez-vous le dire autrement ?", "Voici ce que j’ai trouvé."),
    ENGLISH("English", "I did not understand. Could you say it another way?", "Here is what I found."),
    ARABIC("Arabic, in Arabic letters", "لم أفهم. هل يمكنك قولها بطريقة أخرى؟", "هذا ما وجدته."),
    DARIJA("Moroccan Darija in Latin letters, as the user writes it",
            "Ma fhemtch mzyan. T9der t9olha b tari9a khra?", "Ha chno l9it."),
    DARIJA_ARABIC("Moroccan Darija in Arabic letters", "ما فهمتش مزيان. تقدر تقولها بطريقة خرى؟", "ها شنو لقيت.");

    private static final Pattern ARABIC_LETTERS = Pattern.compile("\\p{IsArabic}{2}");
    private static final Pattern DARIJA_IN_ARABIC = words(
            "بغيت|بغينا|واش|شنو|كيفاش|فين|ديال|شي|قريب ل|بشحال|شحال|دابا|عافاك|كاين|غير|ديالي|مزيان|وريني|خصني|رخيص|رخيصة|بيوت"
                    + "|كا?نقلبو?|قلب ليا|كتقلب|ضار|الضار|حدا|حدايا|نقادو?|قاد ليا|سميتو|سميتها|تجمع|هاد|هادي|هادو|هادشي|بزاف"
                    + "|ديالو|ديالها|ديالنا|ليا|ليها|لينا|والو|زوين|زوينة|برطمة|البرطمة|كراو?ي|نكريو?|نكري|بوست|صيفط|صيفطي|حط|زيد"
                    + "|وري|ورينا|بلاصة|البلاصة|شوية|كتر|ماشي|خاصني|خصنا|باغي|باغية|باغيين|كنبغي|عطيني|دير|ديري|ندير|نحط|نكتب|نشوف"
                    + "|كيدير|كاينة|كاينين|علاش|شكون|فاش|باش|معايا|فلوس|الفلوس|رخص|ارخص ليا|جوج|بيت النعاس|حيد|بدل|سيفط|لغي|أكد");
    /** The digits 3, 7 and 9 inside a word stand for Arabic letters. */
    private static final Pattern DARIJA_IN_LATIN = Pattern.compile(
            "(?<![\\p{L}\\p{N}])(?:bghit|bghina|wach|chno|chnou|kifach|kifash|dyal|dial|chi|hada|hado|chouf|chof|liya|walo|zwin|zwina|ndir|nzid|sifet|sift|smito|smiyto|bezzaf"
                    + "|kan9elleb|kanqelleb|kanqleb|n9elleb|7da|hda|khoya|bch7al|ch7al|daba|3afak"
                    + "|afak|kayn|kayna|dyali|mzyan|werrini|wrini|khassni|khasni|rkhis|rkhas|rkhissa|lia|9rib|salam"
                    + "|\\p{L}+[379]\\p{L}+|[379](?!eme|ème|ch|dh|km|bed|pi|room)\\p{L}{2,})(?![\\p{L}\\p{N}])",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern ENGLISH_WORDS = words(
            "the|i|i'm|im|is|are|looking|for|show|me|them|with|how|do|does|what|where|can|you|my|only|near|between"
                    + "|cheaper|ones|want|need|please|hello|thanks|bedrooms?|apartments?|and|in|house|rent"
                    + "|create|make|called|community|publish|post|save|send|open|delete|join|reply|first|this|it|of|to|on");
    private static final Pattern FRENCH_WORDS = words(
            "je|j|le|la|les|un|une|des|du|de|et|est|sont|cherche|pour|avec|dans|montre|moi|sur|comment|où|quel|quelle"
                    + "|pas|plus|moins|cher|chers|veux|voudrais|bonjour|merci|chambres?|appartements?|près|à|entre|seulement"
                    + "|crée|créer|publie|publier|enregistre|envoie|ouvre|supprime|ajoute|rejoindre|réponds|modifie|change"
                    + "|communauté|appelée|annonces?|mes|mon|ma|ce|cette|première|premier|en|que|qui|offre|visite");

    private final String instruction;
    private final String misunderstood;
    private final String found;

    ReplyLanguage(String instruction, String misunderstood, String found) {
        this.instruction = instruction;
        this.misunderstood = misunderstood;
        this.found = found;
    }

    String instruction() {
        return instruction;
    }

    /** Said when the model gave no usable text. */
    String misunderstood() {
        return misunderstood;
    }

    String found() {
        return found;
    }

    /** Empty when the message does not tell, such as a name or an amount: the language stays the same. */
    static Optional<ReplyLanguage> of(String text) {
        if (ARABIC_LETTERS.matcher(text).find()) {
            return Optional.of(DARIJA_IN_ARABIC.matcher(text).find() ? DARIJA_ARABIC : ARABIC);
        }
        String plain = text.replace('’', '\'');
        if (DARIJA_IN_LATIN.matcher(plain).find()) {
            return Optional.of(DARIJA);
        }
        long english = ENGLISH_WORDS.matcher(plain).results().count();
        long french = FRENCH_WORDS.matcher(plain).results().count();
        if (english == french) {
            return Optional.empty();
        }
        return Optional.of(english > french ? ENGLISH : FRENCH);
    }

    private static Pattern words(String words) {
        return Pattern.compile("(?<![\\p{L}\\p{N}])(?:" + words + ")(?![\\p{L}\\p{N}])",
                Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    }
}
