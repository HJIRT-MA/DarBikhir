package com.darbikhir.chat.service;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import static org.assertj.core.api.Assertions.assertThat;

class ReplyLanguageTests {

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "I'm looking for an apartment in Hay Hassani between 2500 and 4000 DH | ENGLISH",
            "Show them on the map | ENGLISH",
            "How do I publish a listing? | ENGLISH",
            "Only with 2 bedrooms | ENGLISH",
            "Je cherche un appartement à Hay Hassani jusqu’à la fin du mois | FRENCH",
            "avec 3 chambres, au 3eme étage | FRENCH",
            "bghit chi studio 9rib l EMSI Orangers | DARIJA",
            "bghit chi appartement f hay hassani b 3000 dh | DARIJA",
            "wach kayn chi 7aja rkhissa | DARIJA",
            "بغيت شي شقة فالحي الحسني | DARIJA_ARABIC",
            "كانقلب على ضار حدا مدرسة emsi orangers | DARIJA_ARABIC",
            "بغيت نقاد تجمع جديد سميتو stagiaires casa | DARIJA_ARABIC",
            "زيد ليا هادي فالمفضلة | DARIJA_ARABIC",
            "kan9elleb 3la dar 7da EMSI | DARIJA",
            "un appartement à Dar Bouazza avec parking | FRENCH",
            "أبحث عن شقة في الدار البيضاء | ARABIC"
    })
    void theLanguageOfASentenceIsRecognized(String text, ReplyLanguage expected) {
        assertThat(ReplyLanguage.of(text)).contains(expected);
    }

    @Test
    void aNameOrAnAmountSaysNothing() {
        assertThat(ReplyLanguage.of("Hay Hassani")).isEmpty();
        assertThat(ReplyLanguage.of("3000 DH")).isEmpty();
    }
}
