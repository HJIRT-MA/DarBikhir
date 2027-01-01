package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ActionType;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;

class ActionReaderTests {

    @ParameterizedTest
    @CsvSource(delimiter = '|', textBlock = """
            بغيت نقاد تجمع جديد سميتو stagiaires casa          | CREATE_COMMUNITY
            bghit n9ad groupe jdid smito voisins               | CREATE_COMMUNITY
            Crée une communauté pour les étudiants             | CREATE_COMMUNITY
            create a community called Interns                  | CREATE_COMMUNITY
            أريد إنشاء مجتمع اسمه المتدربون                    | CREATE_COMMUNITY
            حط ليا شي بوست فمجموعة casablanca                  | WRITE_POST
            écris un post dans la communauté Agdal             | WRITE_POST
            bghit nkteb post f groupe casa                     | WRITE_POST
            je veux publier mon studio à Maârif                | PUBLISH_LISTING
            bghit nzid annonce                                 | PUBLISH_LISTING
            بغيت نحط إعلان ديال برطمة                          | PUBLISH_LISTING
            I want to list my apartment                        | PUBLISH_LISTING
            """)
    void ordersAreUnderstoodWithoutTheModel(String text, ActionType expected) {
        assertThat(ActionReader.typeOf(text)).contains(expected);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "Comment créer une communauté ?", "كيفاش نقاد تجمع", "how do I publish a listing?",
            "كانقلب على ضار حدا مدرسة emsi orangers", "je cherche un studio à Maârif", "bghit chi bertma f Agdal",
            "montre mes annonces", "ajoute cette annonce à mes favoris", "bghit nzid had annonce",
            "je veux rejoindre la communauté Agdal", "supprime ma publication", "bonjour"})
    void questionsSearchesAndOtherActionsAreLeftToTheModel(String text) {
        assertThat(ActionReader.typeOf(text)).isEmpty();
    }
}
