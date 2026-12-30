package com.darbikhir.chat.service;

import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class AnswerGuardTests {

    private final List<String> sent = new ArrayList<>();
    private final AnswerGuard guard = new AnswerGuard(sent::add);

    @Test
    void aSentenceIsSentAsSoonAsItEnds() {
        guard.accept("Bonjour, je ");
        assertThat(sent).isEmpty();
        guard.accept("cherche. Voici");
        assertThat(sent).containsExactly("Bonjour, je cherche.");
        guard.accept(" la suite");
        guard.flush();
        assertThat(guard.accepted()).isEqualTo("Bonjour, je cherche. Voici la suite");
    }

    @Test
    void onlyKnownAmountsPassHoweverTheyAreWritten() {
        guard.trust("{\"priceDh\":\"3500\"} entre 2 500 et 4.000 DH");
        guard.accept("À 3 500 DH. À 3500 DH. À 2.500 DH. À 4\u202F000 DH. À ٣٥٠٠ DH. À 9 999 DH. Avec 2 chambres.");
        guard.flush();
        assertThat(guard.accepted())
                .isEqualTo("À 3 500 DH. À 3500 DH. À 2.500 DH. À 4\u202F000 DH. À ٣٥٠٠ DH. Avec 2 chambres.");
    }

    @Test
    void markdownAndChineseNeverAppear() {
        guard.accept("**Voici** une `annonce`. 你好 mon ami. Fin.");
        guard.flush();
        assertThat(guard.accepted()).isEqualTo("Voici une annonce. Fin.");
    }
}
