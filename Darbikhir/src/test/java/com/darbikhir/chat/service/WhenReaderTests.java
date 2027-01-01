package com.darbikhir.chat.service;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.time.LocalDate;
import java.time.LocalDateTime;

import static org.assertj.core.api.Assertions.assertThat;

class WhenReaderTests {

    /** A Thursday. */
    private static final LocalDateTime NOW = LocalDateTime.of(2026, 12, 31, 12, 0);

    @ParameterizedTest
    @CsvSource(delimiter = '|', textBlock = """
            demain à 15h30            | 2027-01-01T15:30
            samedi à 10h              | 2027-01-02T10:00
            ghedda m3a 3              | 2027-01-01T15:00
            غدا مع 10                 | 2027-01-01T10:00
            tomorrow at 4 pm          | 2027-01-01T16:00
            15 mai 18h                | 2027-05-15T18:00
            25/06/2027 15:00          | 2027-06-25T15:00
            2027-01-15T15:00          | 2027-01-15T15:00
            """)
    void aDayAndAnHourAreReadAsPeopleWriteThem(String text, LocalDateTime expected) {
        assertThat(WhenReader.dateTime(text, NOW)).contains(expected);
    }

    @Test
    void thePastTheImpossibleAndTheVagueAreRefused() {
        assertThat(WhenReader.dateTime("aujourd’hui à 9h", NOW)).isEmpty();
        assertThat(WhenReader.dateTime("demain", NOW)).isEmpty();
        assertThat(WhenReader.dateTime("demain à 27h", NOW)).isEmpty();
        assertThat(WhenReader.date("2020-01-01", LocalDate.of(2026, 12, 31))).isEmpty();
        assertThat(WhenReader.date("31/02/2027", LocalDate.of(2026, 12, 31))).isEmpty();
        assertThat(WhenReader.date("bientôt", LocalDate.of(2026, 12, 31))).isEmpty();
    }
}
