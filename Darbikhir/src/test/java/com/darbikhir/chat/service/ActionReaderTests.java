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
            publie un studio à Maârif à 3000 dh                | PUBLISH_LISTING
            mets en location un appartement à Agdal            | PUBLISH_LISTING
            bghit n7et bertma f Maarif b 3000 dh               | PUBLISH_LISTING
            بغيت نحط برطمة فالمعاريف ب 3000 درهم               | PUBLISH_LISTING
            publish a flat in Rabat for 4000                   | PUBLISH_LISTING
            بغيت نحط إعلان ديال برطمة                          | PUBLISH_LISTING
            bghit n9ddem 3ard b 2500 dh                        | MAKE_OFFER
            je veux faire une offre de 3000 dh                 | MAKE_OFFER
            بغيت نقدم عرض ديال 2500 درهم                       | MAKE_OFFER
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
            "je veux louer un studio à Maârif", "bghit nkri bertma f Agdal", "montre la liste des studios",
            "je veux rejoindre la communauté Agdal", "supprime ma publication", "accepte l’offre",
            "fais une contre-offre à 2800", "bonjour"})
    void questionsSearchesAndOtherActionsAreLeftToTheModel(String text) {
        assertThat(ActionReader.typeOf(text)).isEmpty();
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', textBlock = """
            supprime mon compte                                | manual.deleteAccount
            بغيت نمسح الحساب ديالي                             | manual.deleteAccount
            change mon mot de passe                            | manual.password
            je veux payer le loyer                             | manual.payment
            préviens-moi quand il y a un studio                | manual.alert
            """)
    void whatTheMemberDoesByHandIsSaid(String text, String expected) {
        assertThat(ActionReader.manual(text)).contains(expected);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "je peux payer 3000 dh pour un studio", "supprime ma publication", "supprime ce favori",
            "écris un post : j’ai perdu mon mot de passe"})
    void theRestIsNotManual(String text) {
        assertThat(ActionReader.manual(text)).isEmpty();
    }
}
