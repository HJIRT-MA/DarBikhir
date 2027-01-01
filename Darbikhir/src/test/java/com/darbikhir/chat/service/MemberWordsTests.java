package com.darbikhir.chat.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;

import com.darbikhir.listing.entity.PropertyType;

class MemberWordsTests {

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "bghit chi appartement f hay hassani | APARTMENT",
            "بغيت شي برطمة فالحي الحسني | APARTMENT",
            "أبحث عن الشقة | APARTMENT",
            "Two STUDIOS please | STUDIO",
            "un studio ou un appartement | ",
            "bghit dar f rabat | ",
            "la rue de l'apparition | ",
    })
    void readsTheTypeOnlyWhenItIsClear(String text, PropertyType expected) {
        assertThat(MemberWords.propertyType(text).orElse(null)).isEqualTo(expected);
    }

    @ParameterizedTest
    @ValueSource(strings = {"au moins 2 chambres", "3+ bedrooms", "2 bedrooms or more", "جوج بيوت على الأقل"})
    void readsAMinimum(String text) {
        assertThat(MemberWords.wantAtLeast(text)).isTrue();
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Hay Hassani, peu importe le prix | true",
            "n’importe quel prix | true",
            "بأي ثمن | true",
            "le prix est trop haut | false",
    })
    void readsThatThePriceDoesNotMatter(String text, boolean expected) {
        assertThat(MemberWords.acceptAnyPrice(text)).isEqualTo(expected);
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "une maison plutôt | true",
            "bghit dar | false",
            "كانقلب على ضار | false",
            "bghit villa | true",
            "ghir li fihom 2 byout | false",
            "sift message l moul dar | false",
            "عيط لمول الدار | false",
            "صيفط ل مول الدار | false",
    })
    void readsWhenATypeMayBeNamed(String text, boolean expected) {
        assertThat(MemberWords.mayNameAType(text)).isEqualTo(expected);
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "كانقلب على ضار حدا مدرسة emsi orangers | true",
            "bghit dar 9rib l EMSI | true",
            "je cherche un studio à Agdal | true",
            "I need a room in Rabat | true",
            "فين كاينة مدرسة emsi | false",
            "où se trouve l'appartement | false",
            "comment trouver un logement ? | false",
            "bghit nhder m3a moul dar | false",
            "je cherche une école | false",
    })
    void readsThatTheMemberLooksForAHome(String text, boolean expected) {
        assertThat(MemberWords.searchForAHome(text)).isEqualTo(expected);
    }

    @ParameterizedTest
    @ValueSource(strings = {"only with 2 bedrooms", "avec 2 chambres", "bghit ghir li fihom 2 byout"})
    void aNumberAloneIsNotAMinimum(String text) {
        assertThat(MemberWords.wantAtLeast(text)).isFalse();
    }
}
