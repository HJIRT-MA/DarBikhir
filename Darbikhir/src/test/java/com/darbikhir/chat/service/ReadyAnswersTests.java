package com.darbikhir.chat.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.regex.MatchResult;
import java.util.regex.Pattern;

import org.junit.jupiter.api.Test;

import tools.jackson.databind.json.JsonMapper;

class ReadyAnswersTests {

    private static final Pattern PLACEHOLDER = Pattern.compile("\\{\\w+}");

    private final ReadyAnswers answers = new ReadyAnswers(JsonMapper.builder().build());

    @Test
    void everyAnswerExistsInEveryLanguageWithTheSameValues() {
        answers.texts().forEach((key, texts) -> {
            assertThat(texts).as(key).containsOnlyKeys(ReplyLanguage.values());
            assertThat(texts.values()).as(key).allSatisfy(text ->
                    assertThat(placeholders(text)).isEqualTo(placeholders(texts.get(ReplyLanguage.FRENCH))));
        });
    }

    @Test
    void theStepsAreNumbered() {
        assertThat(answers.steps(ReplyLanguage.FRENCH, List.of("Ouvrez « Profil ».", "Touchez.")))
                .isEqualTo("Voici comment faire :\n1. Ouvrez «\u00A0Profil\u00A0».\n2. Touchez.");
    }

    private static List<String> placeholders(String text) {
        return PLACEHOLDER.matcher(text).results().map(MatchResult::group).sorted().toList();
    }
}
