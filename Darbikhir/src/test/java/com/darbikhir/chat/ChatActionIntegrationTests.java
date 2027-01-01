package com.darbikhir.chat;

import com.darbikhir.chat.dto.ActionType;
import com.darbikhir.chat.model.ChatModelException;
import com.darbikhir.support.TestImages;
import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.test.context.TestPropertySource;
import tools.jackson.databind.JsonNode;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Everything DarAI does for a member goes through a card, whatever the model says. */
@TestPropertySource(properties = {
        "app.limits.chat-messages-per-hour=100", "app.limits.communities-per-day=100"})
class ChatActionIntegrationTests extends ChatTestBase {

    private static final String ACCEPT = "{\"accepted\": true}";
    private static final String REFUSE = "{\"accepted\": false}";

    // --- Communities ---

    @Test
    void aSentenceInDarijaPreparesTheCommunityAndTheCardCreatesItOnce() throws Exception {
        String name = "stagiaires casa " + unique();
        List<Event> events = ask("بغيت نقاد تجمع جديد سميتو " + name);

        JsonNode card = only(events, "confirmation");
        assertThat(card.path("action").asString()).isEqualTo("CREATE_COMMUNITY");
        assertThat(card.path("title").asString()).isEqualTo("نقاد هاد المجموعة؟");
        assertThat(card.at("/labels/confirm").asString()).isEqualTo("أكد");
        assertThat(valueOf(card, "name")).isEqualTo(name);
        assertThat(valueOf(card, "kind")).isEqualTo("THEME");
        assertThat(valueOf(card, "description")).contains(name).hasSizeGreaterThan(10);
        assertThat(model.received).isEmpty();
        assertThat(communities(name)).isZero();

        List<Integer> answers = together(List.of(
                () -> create(member, decisionPath(card), ACCEPT), () -> create(member, decisionPath(card), ACCEPT)));
        assertThat(answers).containsExactlyInAnyOrder(200, 404);
        assertThat(communities(name)).isEqualTo(1);
    }

    @Test
    void theCardOpensWhatWasCreatedAndCancellingCreatesNothing() throws Exception {
        String name = "Stagiaires " + unique();
        JsonNode refused = only(ask("Crée une communauté appelée « " + name + " »"), "confirmation");
        create(member, decisionPath(refused), REFUSE).andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("Annulé, rien n’a été fait."))
                .andExpect(jsonPath("$.route").doesNotExist());
        create(member, decisionPath(refused), ACCEPT).andExpect(status().isNotFound());
        assertThat(communities(name)).isZero();

        JsonNode card = only(ask("Create a community called " + name), "confirmation");
        assertThat(card.path("title").asString()).isEqualTo("Create this community?");
        create(member, decisionPath(card), ACCEPT).andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("The community is created."))
                .andExpect(jsonPath("$.openLabel").value("Open community"))
                .andExpect(jsonPath("$.route").value(containsString("/community/stagiaires-")));

        // The same name is said before any card.
        List<Event> again = ask("Create a community called " + name);
        assertThat(named(again, "confirmation")).isEmpty();
        assertThat(textOf(again)).contains("already exists");
    }

    @Test
    void aMissingNameIsAskedAndTheMemberCanStop() throws Exception {
        assertThat(textOf(ask("je veux créer une communauté"))).isEqualTo("Quel nom voulez-vous ?");
        assertThat(textOf(ask("ab"))).contains("Entre 3 et 60 caractères", "Quel nom voulez-vous ?");
        String name = "Voisins " + unique();
        assertThat(valueOf(only(ask(name), "confirmation"), "name")).isEqualTo(name);

        ask("je veux créer une communauté");
        List<Event> stopped = ask("annule");
        assertThat(textOf(stopped)).contains("Rien n’a été fait");
        assertThat(named(stopped, "confirmation")).isEmpty();
    }

    @Test
    void theDetailsOnlyChangeOnANewCard() throws Exception {
        String name = "Voisins " + unique();
        JsonNode card = only(ask("Crée une communauté nommée " + name), "confirmation");
        JsonNode refused = edited(card, "{\"description\": \"court\"}");
        assertThat(refused.path("confirmation").isNull()).isTrue();
        assertThat(refused.at("/problems/description").asString()).isEqualTo("Entre 10 et 255 caractères.");

        JsonNode changed = edited(card, """
                {"name": "%s bis", "kind": "CITY", "rules": "Restons polis."}""".formatted(name)).path("confirmation");
        create(member, decisionPath(card), ACCEPT).andExpect(status().isNotFound());
        create(member("Autre"), decisionPath(changed), ACCEPT).andExpect(status().isNotFound());
        change(VISITOR, decisionPath(changed), "{\"values\": {}}").andExpect(status().isUnauthorized());
        change(member("Autre"), decisionPath(changed), "{\"values\": {}}").andExpect(status().isNotFound());
        create(member, decisionPath(changed), ACCEPT).andExpect(status().isOk());
        assertThat(communities(name)).isZero();
        assertThat(jdbc.queryForObject("SELECT rules FROM communities WHERE name = ?", String.class, name + " bis"))
                .isEqualTo("Restons polis.");
    }

    @Test
    void aFailureSaysWhyAndTheCardCanBeTriedAgain() throws Exception {
        String name = "Voisins " + unique();
        JsonNode card = only(ask("Crée une communauté nommée " + name), "confirmation");
        create(owner, "/communities", """
                {"kind": "THEME", "name": "%s", "description": "Déjà prise par un autre."}""".formatted(name))
                .andExpect(status().isCreated());
        create(member, decisionPath(card), ACCEPT).andExpect(status().isConflict())
                .andExpect(jsonPath("$.message").value(containsString("porte déjà ce nom")));
        create(member, decisionPath(edited(card, "{\"name\": \"" + name + " 2\"}").path("confirmation")), ACCEPT)
                .andExpect(status().isOk());
    }

    @Test
    void aSuspendedMemberCannotConfirm() throws Exception {
        String name = "Voisins " + unique();
        JsonNode card = only(ask("Crée une communauté nommée " + name), "confirmation");
        setStatus(member, UserStatus.SUSPENDED);
        create(member, decisionPath(card), ACCEPT).andExpect(status().isForbidden());
        change(member, decisionPath(card), "{\"values\": {}}").andExpect(status().isForbidden());
        assertThat(communities(name)).isZero();
    }

    @Test
    void joiningAndLeavingNeedACardAndOnlyAModeratorEdits() throws Exception {
        String slug = community("Voisins " + unique());
        String name = jdbc.queryForObject("SELECT name FROM communities WHERE slug = ?", String.class, slug);
        calls("community_action", "{\"action\": \"JOIN\", \"target\": \"%s\"}".formatted(name));
        accept(only(ask("je veux rejoindre la communauté " + name), "confirmation"));
        read(member, "/communities/" + slug).andExpect(jsonPath("$.joined").value(true));

        calls("community_action", "{\"action\": \"EDIT\", \"target\": \"%s\"}".formatted(name));
        assertThat(named(ask("modifie la communauté " + name), "confirmation")).isEmpty();

        calls("community_action", "{\"action\": \"LEAVE\", \"target\": \"%s\"}".formatted(name));
        accept(only(ask("quitte la communauté " + name), "confirmation"));
        read(member, "/communities/" + slug).andExpect(jsonPath("$.joined").value(false));
    }

    // --- Posts ---

    @Test
    void aPostIsAskedPreparedAndPublished() throws Exception {
        String slug = community("Casablanca " + unique());
        String name = jdbc.queryForObject("SELECT name FROM communities WHERE slug = ?", String.class, slug);
        assertThat(textOf(ask("حط ليا شي بوست فمجموعة " + name))).isEqualTo("شنو بغيتي تكتب؟");
        JsonNode card = only(ask("شكون كيعرف شي حي مزيان للطلبة؟"), "confirmation");
        assertThat(card.path("target").asString()).isEqualTo(name);
        assertThat(valueOf(card, "body")).isEqualTo("شكون كيعرف شي حي مزيان للطلبة؟");
        read(member, "/communities/" + slug + "/posts").andExpect(jsonPath("$.content.length()").value(0));
        String post = accept(card).path("route").asString().substring("/posts/".length());
        read(member, "/communities/" + slug + "/posts").andExpect(jsonPath("$.content[0].id").value(post));

        calls("post_action", "{\"action\": \"COMMENT\", \"body\": \"شكرا\"}");
        accept(only(ask("كتب فيه تعليق: شكرا"), "confirmation"));
        read(member, "/posts/" + post + "/comments").andExpect(jsonPath("$.content[0].body").value("شكرا"));

        calls("search_posts", "{\"which\": \"MINE\"}");
        assertThat(only(ask("montre mes publications"), "items").at("/items/0/route").asString())
                .isEqualTo("/posts/" + post);
        calls("post_action", "{\"action\": \"DELETE\", \"number\": 1}");
        JsonNode delete = only(ask("supprime cette publication"), "confirmation");
        read(member, "/posts/" + post).andExpect(status().isOk());
        accept(delete);
        read(member, "/posts/" + post).andExpect(status().isNotFound());
    }

    @Test
    void aPostWithItsTextGetsItsCardAtOnce() throws Exception {
        String slug = community("Marrakech " + unique());
        String name = jdbc.queryForObject("SELECT name FROM communities WHERE slug = ?", String.class, slug);
        JsonNode card = only(ask("Publie un post dans la communauté " + name + " : je cherche un colocataire"),
                "confirmation");
        assertThat(valueOf(card, "body")).isEqualTo("je cherche un colocataire");
        assertThat(card.path("target").asString()).isEqualTo(name);

        // Without the word "community", and when the place is none of them.
        conversationId = null;
        card = only(ask("Publie un post dans " + name + " : bonjour"), "confirmation");
        assertThat(card.path("target").asString()).isEqualTo(name);
        conversationId = null;
        assertThat(named(ask("Publie un post dans l’application : bonjour"), "confirmation")).isEmpty();
    }

    @Test
    void thePostOfAnotherMemberCanBeCommentedOrReportedButNotDeleted() throws Exception {
        String slug = community("Voisins " + unique());
        String word = "sujet" + unique();
        String post = idOf(create(owner, "/communities/" + slug + "/posts",
                "{\"title\": \"%s\", \"body\": \"Un texte.\"}".formatted(word)));
        calls("search_posts", "{\"text\": \"%s\"}".formatted(word));
        ask("cherche les publications " + word);
        calls("post_action", "{\"action\": \"COMMENT\", \"number\": 1, \"body\": \"Merci\"}");
        accept(only(ask("commente la première publication : Merci"), "confirmation"));
        read(member, "/posts/" + post + "/comments").andExpect(jsonPath("$.content[0].body").value("Merci"));

        calls("post_action", "{\"action\": \"REPORT\", \"number\": 1}");
        List<Event> asked = ask("signale cette publication");
        assertThat(textOf(asked)).isEqualTo("Pour quelle raison ?");
        assertThat(only(asked, "suggestions").path("suggestions").toString()).contains("Arnaque");
        assertThat(textOf(ask("Autre"))).isEqualTo("Pouvez-vous préciser ?");
        accept(only(ask("Ce n’est pas un vrai texte"), "confirmation"));

        calls("post_action", "{\"action\": \"DELETE\", \"target\": \"%s\"}".formatted(word));
        assertThat(named(ask("supprime la publication " + word), "confirmation")).isEmpty();
    }

    // --- Listings ---

    @Test
    void aListingIsPreparedOneQuestionAtATimeAndPublishedWithItsPhoto() throws Exception {
        List<Event> first = ask(owner, "je veux publier mon studio meublé à Maârif Casablanca à 3500 dh");
        assertThat(textOf(first)).isEqualTo("Quelle est la surface, en m² ?");
        JsonNode card = only(ask(owner, "45 m²"), "confirmation");
        assertThat(card.path("needsPhoto").asBoolean()).isTrue();
        assertThat(valueOf(card, "propertyType")).isEqualTo("STUDIO");
        assertThat(valueOf(card, "price")).isEqualTo("3500");
        assertThat(valueOf(card, "furnished")).isEqualTo("YES");
        assertThat(card.path("fields").toString()).contains("Maârif, Casablanca", "Studio à louer à Maârif");
        read(owner, "/listings/mine").andExpect(jsonPath("$.content.length()").value(0));

        JsonNode done = objectMapper.readTree(create(owner, decisionPath(card), ACCEPT).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8));
        String listing = done.path("draftListingId").asString();
        assertThat(done.path("draftText").asString()).contains("pas encore en ligne");
        read(owner, "/listings/" + listing).andExpect(jsonPath("$.status").value("DRAFT"));
        upload(owner, "/listings/" + listing + "/images", TestImages.png(120, 80)).andExpect(status().isCreated());
        create(owner, "/listings/" + listing + "/publish", null).andExpect(status().isOk());
        read(VISITOR, "/listings/" + listing).andExpect(jsonPath("$.district").value("Maârif"));
    }

    @ParameterizedTest
    @ValueSource(strings = {"publie un studio meublé à Maârif Casablanca à 3000 dh par mois, 35 m2",
            "بغيت نحط ستوديو فالمعاريف ب 3000 درهم 35 متر"})
    void whatTheSentenceSaysIsNotAskedAgain(String text) throws Exception {
        JsonNode card = only(ask(owner, text), "confirmation");
        assertThat(valueOf(card, "propertyType")).isEqualTo("STUDIO");
        assertThat(valueOf(card, "price")).isEqualTo("3000");
        assertThat(valueOf(card, "area")).isEqualTo("35");
    }

    @Test
    void whoeverIsNotAnOwnerFirstBecomesOneThenGoesOn() throws Exception {
        List<Event> events = ask("I want to publish my apartment");
        JsonNode role = only(events, "confirmation");
        assertThat(role.path("action").asString()).isEqualTo("BECOME_OWNER");
        create(member, decisionPath(role), ACCEPT).andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("You are now an owner."))
                .andExpect(jsonPath("$.next[0].name").value("text"))
                .andExpect(jsonPath("$.next[0].data.text").value(containsString("Where is the home?")));
        assertThat(textOf(ask("Casablanca"))).isEqualTo("Which district of Casablanca?");
        assertThat(textOf(ask("Maarif"))).isEqualTo("What is the price, in dirhams?");
        assertThat(textOf(ask("4 500 dh"))).isEqualTo("How many bedrooms?");
        assertThat(textOf(ask("2"))).isEqualTo("What is the area, in m²?");
        JsonNode card = only(ask("80"), "confirmation");
        assertThat(card.path("fields").toString()).contains("4500 DH", "Maârif, Casablanca");
        accept(card);
        read(member, "/listings/mine").andExpect(jsonPath("$.content[0].bedrooms").value(2));
    }

    @Test
    void onesOwnListingIsEditedAndArchivedAndNoOther() throws Exception {
        String mine = listing("Hay Hassani", 33.5659, -7.6740, 3000, "APARTMENT", 2);
        calls("my_listing_action", "{\"action\": \"EDIT\", \"price\": 2800}");
        JsonNode card = only(ask(owner, "modifie le prix de mon annonce à 2800"), "confirmation");
        assertThat(valueOf(card, "price")).isEqualTo("2800");
        create(owner, decisionPath(card), ACCEPT).andExpect(status().isOk());
        read(owner, "/listings/" + mine).andExpect(jsonPath("$.price").value(2800))
                .andExpect(jsonPath("$.bedrooms").value(2)).andExpect(jsonPath("$.district").value("Hay Hassani"));
        calls("my_listing_action", "{\"action\": \"ARCHIVE\"}");
        create(owner, decisionPath(only(ask(owner, "archive mon annonce"), "confirmation")), ACCEPT)
                .andExpect(status().isOk());
        read(owner, "/listings/" + mine).andExpect(jsonPath("$.status").value("ARCHIVED"));

        conversationId = null;
        Member other = member("Autre", "OWNER");
        calls("my_listing_action", "{\"action\": \"ARCHIVE\", \"target\": \"Logement\"}");
        assertThat(named(ask(other, "archive l’annonce Logement"), "confirmation")).isEmpty();
    }

    @Test
    void favoritesAreSavedShownAndRemoved() throws Exception {
        String listing = listing("Hay Hassani", 33.5659, -7.6740, 3000, "APARTMENT", 2);
        accept(proposed("save_favorite", "{}"));
        calls("my_favorites", "{}");
        assertThat(only(ask("montre mes favoris"), "items").at("/items/0/route").asString())
                .isEqualTo("/listings/" + listing);
        calls("remove_favorite", "{\"number\": 1}");
        accept(only(ask("retire le premier de mes favoris"), "confirmation"));
        read(member, "/listings/" + listing).andExpect(jsonPath("$.favorite").value(false));
    }

    // --- Conversations ---

    @Test
    void anOfferIsMadeThenAcceptedWithTheAmountOfTheCard() throws Exception {
        String conversation = conversation();
        assertThat(textOf(ask("je veux faire une offre"))).isEqualTo("Quel montant proposez-vous, en dirhams ?");
        accept(only(ask("2 700"), "confirmation"));

        conversationId = null;
        calls("conversation_action", "{\"action\": \"ACCEPT_OFFER\", \"amount\": 9000}");
        JsonNode card = only(ask(owner, "accepte l’offre"), "confirmation");
        assertThat(valueOf(card, "amount")).isEqualTo("2700");
        assertThat(card.at("/fields/0/isEditable").asBoolean()).isFalse();
        create(owner, decisionPath(card), ACCEPT).andExpect(status().isOk());
        read(member, "/conversations/" + conversation + "/thread").andExpect(jsonPath("$.offers[0].status").value("ACCEPTED"));

        calls("conversation_action", "{\"action\": \"REFUSE_OFFER\"}");
        assertThat(textOf(ask(owner, "refuse l’offre"))).contains("pas d’offre en attente");
    }

    @Test
    void aVisitAndAReplyAreSentOnlyAfterTheCard() throws Exception {
        String conversation = conversation();
        calls("conversation_action", "{\"action\": \"PROPOSE_VISIT\"}");
        assertThat(textOf(ask("je veux visiter"))).isEqualTo("Quel jour et à quelle heure ?");
        JsonNode visit = only(ask("demain à 15h30"), "confirmation");
        assertThat(valueOf(visit, "scheduledAt")).endsWith("T15:30");
        read(member, "/conversations/" + conversation + "/thread").andExpect(jsonPath("$.visits.length()").value(0));
        accept(visit);
        read(member, "/conversations/" + conversation + "/thread").andExpect(jsonPath("$.visits.length()").value(1));

        conversationId = null;
        calls("conversation_action", "{\"action\": \"CONFIRM_VISIT\"}");
        create(owner, decisionPath(only(ask(owner, "confirme la visite"), "confirmation")), ACCEPT)
                .andExpect(status().isOk());
        calls("conversation_action", "{\"action\": \"REPLY\", \"message\": \"À demain\"}");
        create(owner, decisionPath(only(ask(owner, "réponds : À demain"), "confirmation")), ACCEPT)
                .andExpect(status().isOk());
        read(member, "/conversations/" + conversation + "/thread")
                .andExpect(jsonPath("$.visits[0].status").value("CONFIRMED"))
                .andExpect(jsonPath("$.messages.length()").value(2));
    }

    // --- The account ---

    @Test
    void theProfileKeepsWhatIsNotChanged() throws Exception {
        calls("edit_profile", "{\"city\": \"Rabat\"}");
        accept(only(ask("change la ville de mon profil : Rabat"), "confirmation"));
        read(member, "/users/me").andExpect(jsonPath("$.city").value("Rabat"))
                .andExpect(jsonPath("$.fullName").value("Sara"));
    }

    @Test
    void theToolsOfASemsarAreRefusedToTheOthers() throws Exception {
        calls("add_prospect", "{\"name\": \"Client\"}");
        List<Event> refused = ask("ajoute un prospect Client");
        assertThat(named(refused, "confirmation")).isEmpty();
        assertThat(only(refused, "screen").path("route").asString()).isEqualTo("/semsar-application");

        conversationId = null;
        Member semsar = member("Nora", "SEMSAR");
        calls("add_prospect", "{\"name\": \"Client\"}");
        create(semsar, decisionPath(only(ask(semsar, "ajoute un prospect Client"), "confirmation")), ACCEPT)
                .andExpect(status().isOk());
        calls("prospect_action", "{\"action\": \"MOVE\", \"stage\": \"VISIT\"}");
        List<Event> moved = ask(semsar, "le prospect Client passe en visite");
        create(semsar, decisionPath(only(moved, "confirmation")), ACCEPT)
                .andExpect(status().isOk());
        read(semsar, "/crm/prospects?stage=VISIT").andExpect(jsonPath("$.content[0].stage").value("VISIT"));
    }

    @Test
    void aScreenOpensAtOnceUnlessTheRoleIsMissing() throws Exception {
        calls("open_screen", "{\"topic\": \"FAVORITES\"}");
        JsonNode screen = only(ask("ouvre mes favoris"), "screen");
        assertThat(screen.path("opens").asBoolean()).isTrue();
        assertThat(screen.path("route").asString()).isEqualTo("/favorites");
        calls("open_screen", "{\"topic\": \"MANAGE_LISTINGS\"}");
        assertThat(only(ask("ouvre mes annonces"), "screen").path("opens").asBoolean()).isFalse();
    }

    // --- The model ---

    @Test
    void theModelCannotPretendThatSomethingIsDone() throws Exception {
        says("J’ai créé la communauté Voisins. Que voulez-vous faire ensuite ?");
        assertThat(textOf(ask("voisins"))).doesNotContain("créé").contains("Que voulez-vous");
    }

    @Test
    void anActionStillWorksWhenTheModelIsOff() throws Exception {
        model.isConfigured = false;
        model.failure = new ChatModelException("No model");
        String name = "Voisins " + unique();
        ask("bghit n9ad communauté");
        accept(only(ask(name), "confirmation"));
        assertThat(communities(name)).isEqualTo(1);
    }

    @Test
    void everyActionHasItsTextsAndTheModelOnlySeesTheToolsOfTheSubject() throws Exception {
        assertThat(ActionType.values()).hasSizeGreaterThan(30);
        says("Bonjour !");
        ask("bonjour");
        assertThat(model.offered).contains("search_listings", "save_favorite", "open_screen")
                .doesNotContain("conversation_action", "edit_profile");
        says("Bien.");
        ask("je veux répondre à un message");
        assertThat(model.offered).contains("conversation_action").doesNotContain("edit_profile");
    }

    // --- Shared ---

    private JsonNode accept(JsonNode card) throws Exception {
        return objectMapper.readTree(create(member, decisionPath(card), ACCEPT).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8));
    }

    private int communities(String name) {
        return jdbc.queryForObject("SELECT count(*) FROM communities WHERE name = ?", Integer.class, name);
    }

    /** Created by the owner, so that the member has to join it. */
    private String community(String name) throws Exception {
        return objectMapper.readTree(create(owner, "/communities", """
                {"kind": "THEME", "name": "%s", "description": "Une communauté de test."}""".formatted(name))
                .andExpect(status().isCreated()).andReturn().getResponse()
                .getContentAsString(StandardCharsets.UTF_8)).path("slug").asString();
    }

    private String conversation() throws Exception {
        String listing = listing("Hay Hassani", 33.5659, -7.6740, 3000, "APARTMENT", 2);
        return idOf(create(member, "/conversations", """
                {"listingId": "%s", "message": "Bonjour"}""".formatted(listing)));
    }

    private static String unique() {
        return UUID.randomUUID().toString().substring(0, 8);
    }
}
