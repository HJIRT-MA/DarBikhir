package com.darbikhir.chat.service;

import com.darbikhir.common.text.SearchText;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.PostSort;
import com.darbikhir.community.dto.TopPeriod;
import com.darbikhir.community.service.CommunityService;
import com.darbikhir.community.service.PostService;
import com.darbikhir.crm.dto.ProspectResponse;
import com.darbikhir.crm.entity.ProspectStage;
import com.darbikhir.crm.service.ProspectService;
import com.darbikhir.deal.dto.ConversationResponse;
import com.darbikhir.deal.service.ConversationService;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.service.ListingService;
import com.darbikhir.user.service.UserService;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.List;
import java.util.Objects;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/** Finds what the member means, only among what the services let them see. */
@Component
class ActionTargets {

    static final int MAX_SHOWN = 8;
    private static final int MAX_READ = 50;

    private final ListingService listingService;
    private final CommunityService communityService;
    private final PostService postService;
    private final ConversationService conversationService;
    private final ProspectService prospectService;
    private final UserService userService;
    private final ReadyAnswers answers;

    ActionTargets(
            ListingService listingService,
            CommunityService communityService,
            PostService postService,
            ConversationService conversationService,
            ProspectService prospectService,
            UserService userService,
            ReadyAnswers answers) {
        this.listingService = listingService;
        this.communityService = communityService;
        this.postService = postService;
        this.conversationService = conversationService;
        this.prospectService = prospectService;
        this.userService = userService;
        this.answers = answers;
    }

    /** @param name empty for everything */
    List<ActionTarget> find(ActionTarget.Kind kind, String name, ChatConversation conversation, Jwt jwt) {
        ReplyLanguage language = conversation.language();
        Stream<ActionTarget> found = switch (kind) {
            case NONE -> Stream.empty();
            case LISTING -> conversation.shown().stream().map(listing -> new ActionTarget(
                    kind, listing.id().toString(), listing.title(), null, "/listings/" + listing.id(), listing));
            case FAVORITE -> listingService.listFavorites(jwt, 0, MAX_READ).content().stream()
                    .map(listing -> of(kind, listing, language));
            case MY_LISTING -> listingService.listMine(jwt, 0, MAX_READ).content().stream()
                    .map(listing -> of(kind, listing, language));
            // The search of the application already ignores the accents and the spaces.
            case COMMUNITY -> communityService.search(name, jwt).stream().map(community -> of(kind, community));
            case JOINED_COMMUNITY -> communityService.listJoined(jwt).stream().map(community -> of(kind, community));
            case MODERATED_COMMUNITY -> communityService.listJoined(jwt).stream()
                    .filter(CommunityResponse::moderator).map(community -> of(kind, community));
            case POST -> postService.search(name, null, PostSort.HOT, TopPeriod.ALL, 0, MAX_SHOWN, jwt)
                    .content().stream().map(post -> of(kind, post));
            case MY_POST -> postService.listWrittenBy(
                            userService.requireActiveUser(jwt).getId(), PostSort.NEWEST, 0, MAX_READ, jwt)
                    .content().stream().map(post -> of(kind, post));
            case SAVED_POST -> postService.listSaved(0, MAX_READ, jwt).content().stream().map(post -> of(kind, post));
            case CONVERSATION -> conversationService.list(null, 0, MAX_READ, jwt).content().stream().map(this::of);
            case PROSPECT -> Arrays.stream(ProspectStage.values())
                    .flatMap(stage -> prospectService.list(stage, 0, MAX_READ, jwt).content().stream())
                    .map(prospect -> of(prospect, language));
        };
        List<ActionTarget> all = found.toList();
        String wanted = SearchText.normalize(name);
        if (wanted.isEmpty()) {
            return all.stream().limit(MAX_SHOWN).toList();
        }
        List<ActionTarget> same = all.stream()
                .filter(target -> SearchText.normalize(target.title()).equals(wanted)).toList();
        if (!same.isEmpty()) {
            return same;
        }
        List<ActionTarget> close = kind == ActionTarget.Kind.COMMUNITY || kind == ActionTarget.Kind.POST ? all
                : all.stream().filter(target -> SearchText.normalize(target.title()).contains(wanted)).toList();
        // Nobody has to join before writing: every community is a possible answer.
        return close.isEmpty() && kind == ActionTarget.Kind.JOINED_COMMUNITY
                ? find(ActionTarget.Kind.COMMUNITY, name, conversation, jwt)
                : close.stream().limit(MAX_SHOWN).toList();
    }

    private ActionTarget of(ActionTarget.Kind kind, ListingResponse listing, ReplyLanguage language) {
        String status = kind == ActionTarget.Kind.MY_LISTING
                ? " · " + answers.say(language, "choice." + listing.status()) : "";
        return new ActionTarget(kind, listing.id().toString(), listing.title(),
                listing.price().stripTrailingZeros().toPlainString() + " DH" + status,
                "/listings/" + listing.id(), null);
    }

    private static ActionTarget of(ActionTarget.Kind kind, CommunityResponse community) {
        return new ActionTarget(kind, community.slug(), community.name(), community.description(),
                "/community/" + community.slug(), null);
    }

    private static ActionTarget of(ActionTarget.Kind kind, PostResponse post) {
        return new ActionTarget(kind, post.id().toString(), post.title(), post.communityName(),
                "/posts/" + post.id(), null);
    }

    private ActionTarget of(ConversationResponse conversation) {
        String title = Stream.of(conversation.otherName(), conversation.listingTitle())
                .filter(Objects::nonNull).collect(Collectors.joining(" · "));
        return new ActionTarget(ActionTarget.Kind.CONVERSATION, conversation.id().toString(),
                title.isEmpty() ? "…" : title,
                conversation.lastMessage() == null ? null : conversation.lastMessage().body(),
                "/messages/" + conversation.id(), null);
    }

    private ActionTarget of(ProspectResponse prospect, ReplyLanguage language) {
        return new ActionTarget(ActionTarget.Kind.PROSPECT, prospect.id().toString(), prospect.name(),
                answers.say(language, "choice." + prospect.stage()), "/pro", null);
    }
}
