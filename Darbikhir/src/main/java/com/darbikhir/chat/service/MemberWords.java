package com.darbikhir.chat.service;

import java.util.Map;
import java.util.Optional;
import java.util.regex.Pattern;

import com.darbikhir.listing.entity.PropertyType;

/** What the member clearly wrote. It wins over the arguments of the model, which sometimes adds or mixes things. */
final class MemberWords {

    private static final Pattern AT_LEAST = words(
            "au moins|minimum|min|ou plus|plus de|at least|or more|more than|3la l2a9al|3al a9al|wla kter|kter mn"
                    + "|على الأقل|على الاقل|أو أكثر|أكثر من|اكثر من|ولا كثر|كثر من");
    private static final Pattern ANY_PRICE = words(
            "peu importe le prix|n'importe quel prix|sans limite de prix|sans budget|any price|whatever the price"
                    + "|price does(?:n't| not) matter|ay taman|b ay taman|taman machi mochkil|lprix machi mochkil"
                    + "|بأي ثمن|باي ثمن|الثمن ماشي مشكل|مهما كان الثمن|مهما كان السعر|بأي سعر");
    private static final Pattern PLUS = Pattern.compile("\\d\\s?\\+");
    /** "Dar" and "maison" are left out: many people use them for any home. */
    private static final Map<PropertyType, Pattern> TYPES = Map.of(
            PropertyType.APARTMENT, words("appartements?|appart|apparts|apartments?|flats?|bertma|bartma|partma"
                    + "|شقة|شقق|برطمة|برطما"),
            PropertyType.STUDIO, words("studios?|stoudio|ستوديو|استوديو|سطوديو"));

    private static final Pattern OTHER_TYPES = words(
            "maisons?|villas?|riads?|houses?|chambres?|rooms?|dar|diour|bit|دار|ديور|منزل|بيت|فيلا|غرفة");

    /** "Moul dar" is the owner, not a house. */
    private static final Pattern OWNER = words("moul (?:l ?)?dar|mol (?:l ?)?dar|ل?مول الدار|ل?مولات الدار");

    private MemberWords() {
    }

    static boolean wantAtLeast(String text) {
        return AT_LEAST.matcher(text).find() || PLUS.matcher(text).find();
    }

    static boolean acceptAnyPrice(String text) {
        return ANY_PRICE.matcher(text.replace('’', '\'')).find();
    }

    /** Empty when no type is named, or several. */
    static Optional<PropertyType> propertyType(String text) {
        var named = TYPES.entrySet().stream().filter(type -> type.getValue().matcher(text).find())
                .map(Map.Entry::getKey).toList();
        return named.size() == 1 ? Optional.of(named.getFirst()) : Optional.empty();
    }

    /** False when a new type can only come from the model. "2 chambres" is a doubt that the model settles. */
    static boolean mayNameAType(String text) {
        return OTHER_TYPES.matcher(OWNER.matcher(text).replaceAll(" ")).find()
                || TYPES.values().stream().anyMatch(type -> type.matcher(text).find());
    }

    private static Pattern words(String words) {
        return Pattern.compile("(?<![\\p{L}\\p{N}])(?:ال)?(?:" + words + ")(?![\\p{L}\\p{N}])",
                Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    }
}
