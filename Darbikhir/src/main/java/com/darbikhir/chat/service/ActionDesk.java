package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ActionType;
import com.darbikhir.chat.dto.ChatEditResponse;
import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.chat.dto.ChatEvent.Confirmation;
import com.darbikhir.chat.dto.ChatEvent.Field.Kind;
import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ForbiddenOperationException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.exception.TooManyRequestsException;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.service.CommunityService;
import com.darbikhir.community.service.PostService;
import com.darbikhir.crm.dto.ProspectResponse;
import com.darbikhir.crm.service.ProspectService;
import com.darbikhir.deal.dto.OfferResponse;
import com.darbikhir.deal.dto.ThreadResponse;
import com.darbikhir.deal.dto.VisitResponse;
import com.darbikhir.deal.entity.OfferStatus;
import com.darbikhir.deal.entity.VisitStatus;
import com.darbikhir.deal.service.ConversationService;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.service.ListingService;
import com.darbikhir.security.AppRole;
import com.darbikhir.security.SecurityUtils;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Prepares the actions of DarAI: finds what is missing, asks for it one question at a time, then shows a card.
 * It changes nothing: only {@link #run} does, for a card that the member confirmed.
 */
@Component
class ActionDesk {

    /** The offer or the visit of an answer, kept with the action but not shown. */
    static final String ENTRY = "entry";
    private static final String TARGET = "target";
    private static final int MAX_TITLE = 80;
    private static final List<String> CARD_TEXTS =
            List.of("confirm", "edit", "cancel", "save", "retry", "running", "cancelled", "photo", "photoNeeded");
    private static final Pattern STOP = Pattern.compile(
            "(?:non |no |la |لا )?(?:annuler?|annulez|cancel|stop|laisse tomber|oublie|forget it|never mind|lghi|lghiha"
                    + "|khelli 3lik|khelliha|safi|لغي|لغيها|الغاء|الغ|الغي|خليها|خلي عليك|صافي|سير بلاش|بلاش)");

    /** A question waiting for the member. @param options what they can choose from, when it is not a detail */
    record Pending(ActionDraft draft, String field, List<ActionTarget> options) {
    }

    /** What to say, and what to show with it. */
    record Reply(String text, List<ChatEvent> events) {

        private Reply(String text) {
            this(text, List.of());
        }
    }

    /** A card and the action that it describes. */
    record Prepared(Confirmation card, ActionDraft draft) {
    }

    private final ReadyAnswers answers;
    private final ActionFields fields;
    private final ActionTargets targets;
    private final ActionRunner runner;
    private final PlaceDirectory places;
    private final CommunityService communityService;
    private final PostService postService;
    private final ListingService listingService;
    private final ConversationService conversationService;
    private final ProspectService prospectService;
    private final UserService userService;

    ActionDesk(
            ReadyAnswers answers,
            ActionFields fields,
            ActionTargets targets,
            ActionRunner runner,
            PlaceDirectory places,
            CommunityService communityService,
            PostService postService,
            ListingService listingService,
            ConversationService conversationService,
            ProspectService prospectService,
            UserService userService) {
        this.answers = answers;
        this.fields = fields;
        this.targets = targets;
        this.runner = runner;
        this.places = places;
        this.communityService = communityService;
        this.postService = postService;
        this.listingService = listingService;
        this.conversationService = conversationService;
        this.prospectService = prospectService;
        this.userService = userService;
    }

    // --- Prepare ---

    /** The next question, or the card when everything is known. */
    Reply prepare(ActionDraft draft, ChatConversation conversation, Jwt jwt) {
        return prepare(draft, conversation, jwt, false);
    }

    /** @param becameOwner the role was given by this very request, whose token does not have it yet */
    private Reply prepare(ActionDraft asked, ChatConversation conversation, Jwt jwt, boolean becameOwner) {
        ReplyLanguage language = conversation.language();
        ActionSpec spec = ActionSpec.of(asked.type());
        conversation.await(null);
        if (spec.role() == AppRole.OWNER && !becameOwner && !hasRole(AppRole.OWNER) && !hasRole(AppRole.SEMSAR)) {
            return new Reply(answers.say(language, "say.needOwner"),
                    List.of(card(ActionDraft.of(ActionType.BECOME_OWNER).before(asked), conversation)));
        }
        if (spec.role() == AppRole.SEMSAR && !hasRole(AppRole.SEMSAR)) {
            return new Reply(answers.say(language, "say.needSemsar"), List.of(new ChatEvent.Screen(
                    answers.say(language, "open.semsar"), "/semsar-application", false)));
        }
        ActionDraft draft = asked;
        if (spec.target() != ActionTarget.Kind.NONE && draft.target() == null) {
            List<ActionTarget> options = options(draft.type(), "", conversation, jwt);
            if (options.isEmpty() && spec.target() == ActionTarget.Kind.JOINED_COMMUNITY
                    && draft.type() == ActionType.WRITE_POST) {
                options = targets.find(ActionTarget.Kind.COMMUNITY, "", conversation, jwt);
            }
            if (options.isEmpty()) {
                return new Reply(answers.say(language, "say.none"));
            }
            if (options.size() > 1) {
                return which(draft, options, conversation);
            }
            draft = draft.about(options.getFirst());
        }
        try {
            draft = completed(draft, language, jwt);
        } catch (NothingToAnswer ex) {
            return new Reply(answers.say(language, ex.getMessage()));
        }
        for (ActionField field : spec.fields()) {
            boolean isMissing = field.isRequired() && !draft.has(field.name());
            boolean mustExplain = field.name().equals("details") && "OTHER".equals(draft.get("reason"))
                    && !draft.has("details");
            if (isMissing || mustExplain) {
                return ask(draft, field, conversation, "");
            }
        }
        Optional<CommunityResponse> sameName = draft.type() == ActionType.CREATE_COMMUNITY
                ? sameName(draft.get("name"), jwt) : Optional.empty();
        if (sameName.isPresent()) {
            conversation.await(new Pending(draft.with("name", null).with("description", null), "name", List.of()));
            return new Reply(answers.say(language, "say.exists", "name", sameName.get().name()),
                    List.of(new ChatEvent.Screen(answers.say(language, "open.community"),
                            "/community/" + sameName.get().slug(), false)));
        }
        return new Reply(answers.say(language, "say.ready"), List.of(card(draft, conversation)));
    }

    /** Finds the target by its name, then goes on. */
    Reply prepareFor(ActionDraft draft, ActionReader.Order order, ChatConversation conversation, Jwt jwt) {
        String name = order.targetName();
        List<ActionTarget> found = options(draft.type(), name, conversation, jwt);
        if (found.isEmpty() && order.isGuess()) {
            return prepare(draft, conversation, jwt);
        }
        if (found.isEmpty()) {
            return new Reply(answers.say(conversation.language(), "say.noneNamed", "name", name));
        }
        return found.size() == 1
                ? prepare(draft.about(found.getFirst()), conversation, jwt) : which(draft, found, conversation);
    }

    private List<ActionTarget> options(ActionType type, String name, ChatConversation conversation, Jwt jwt) {
        return targets.find(ActionSpec.of(type).target(), name, conversation, jwt).stream()
                // Nobody writes to themselves.
                .filter(target -> type != ActionType.CONTACT_OWNER || !target.listing().isMine())
                .toList();
    }

    private Reply which(ActionDraft draft, List<ActionTarget> options, ChatConversation conversation) {
        conversation.await(new Pending(draft, TARGET, options));
        conversation.list(options);
        return new Reply(answers.say(conversation.language(), "say.which"), List.of(items(options, true)));
    }

    static ChatEvent.Items items(List<ActionTarget> targets, boolean isChoice) {
        List<ChatEvent.Item> items = new ArrayList<>();
        for (ActionTarget target : targets) {
            items.add(new ChatEvent.Item((items.size() + 1) + ". " + target.title(), target.subtitle(), target.route()));
        }
        return new ChatEvent.Items(items, isChoice);
    }

    private Reply ask(ActionDraft draft, ActionField field, ChatConversation conversation, String before) {
        conversation.await(new Pending(draft, field.name(), List.of()));
        List<String> choices = fields.options(field, conversation.language()).stream()
                .map(ChatEvent.Option::label).toList();
        return new Reply(before + fields.question(draft, field, conversation.language()),
                choices.isEmpty() ? List.of() : List.of(new ChatEvent.Suggestions(choices, true)));
    }

    private Confirmation card(ActionDraft draft, ChatConversation conversation) {
        ReplyLanguage language = conversation.language();
        Confirmation card = new Confirmation(
                UUID.randomUUID(),
                draft.type(),
                answers.say(language, "title." + draft.type()),
                draft.target() == null ? null : draft.target().title(),
                draft.target() == null ? null : draft.target().listing(),
                ActionSpec.of(draft.type()).fields().stream()
                        .map(field -> fields.show(draft, field, language))
                        .filter(field -> field.isEditable() || !field.value().isEmpty()).toList(),
                draft.type() == ActionType.PUBLISH_LISTING,
                CARD_TEXTS.stream().collect(Collectors.toMap(
                        text -> text, text -> answers.say(language, "card." + text))));
        conversation.ask(new Prepared(card, draft));
        return card;
    }

    private Optional<CommunityResponse> sameName(String name, Jwt jwt) {
        String wanted = key(name);
        return communityService.search(name, jwt).stream()
                .filter(community -> key(community.name()).equals(wanted)).findFirst();
    }

    private static String key(String name) {
        return SearchText.normalize(name).replaceAll("[^\\p{L}\\p{N}]", "");
    }

    // --- What the server already knows, or proposes ---

    /** Stops the preparation with a sentence of actions.json. */
    private static final class NothingToAnswer extends RuntimeException {

        private NothingToAnswer(String key) {
            super(key, null, false, false);
        }
    }

    private ActionDraft completed(ActionDraft draft, ReplyLanguage language, Jwt jwt) {
        return switch (draft.type()) {
            case CREATE_COMMUNITY -> draft.has("name") ? draft
                    .withDefault("kind", kindOf(draft.get("name")))
                    .withDefault("description",
                            answers.say(language, "suggest.community", "name", draft.get("name"))) : draft;
            case EDIT_COMMUNITY -> {
                CommunityResponse community = communityService.get(draft.target().id(), jwt);
                yield draft.withDefault("description", community.description())
                        .withDefault("rules", community.rules());
            }
            case WRITE_POST -> draft.has("body") ? draft.withDefault("title", titleOf(draft.get("body"))) : draft;
            case EDIT_POST -> {
                PostResponse post = postService.get(UUID.fromString(draft.target().id()), jwt);
                yield draft.withDefault("title", post.title()).withDefault("body", post.body());
            }
            case CONTACT_OWNER -> draft.withDefault("message",
                    answers.say(language, "contactDraft", "title", draft.target().title()));
            case PUBLISH_LISTING -> newListing(draft, language);
            case EDIT_LISTING -> {
                ListingResponse listing = listingService.get(UUID.fromString(draft.target().id()), jwt);
                yield draft.withDefault("title", listing.title())
                        .withDefault("description", listing.description())
                        .withDefault("price", ActionFields.plain(listing.price()))
                        .withDefault("bedrooms", Integer.toString(listing.bedrooms()))
                        .withDefault("bathrooms", Integer.toString(listing.bathrooms()))
                        .withDefault("area", Integer.toString(listing.area()))
                        .withDefault("furnished", listing.furnished() ? "YES" : "NO")
                        .withDefault("availableFrom",
                                listing.availableFrom() == null ? null : listing.availableFrom().toString());
            }
            case ACCEPT_OFFER, REFUSE_OFFER -> offer(draft, false, true, jwt);
            case COUNTER_OFFER -> offer(draft, false, false, jwt);
            case CANCEL_OFFER -> offer(draft, true, true, jwt);
            case CONFIRM_VISIT, CANCEL_VISIT -> visit(draft, jwt);
            case EDIT_PROFILE -> {
                User user = userService.requireActiveUser(jwt);
                yield draft.withDefault("fullName", user.getFullName())
                        .withDefault("phone", user.getPhone()).withDefault("city", user.getCity());
            }
            case EDIT_PROSPECT -> {
                ProspectResponse prospect = prospectService.get(UUID.fromString(draft.target().id()), jwt);
                yield draft.withDefault("name", prospect.name())
                        .withDefault("phone", prospect.phone()).withDefault("notes", prospect.notes());
            }
            default -> draft;
        };
    }

    private String kindOf(String name) {
        String wanted = SearchText.normalize(name);
        return places.all().stream()
                .filter(place -> place.kind() != Place.Kind.LANDMARK && place.names().contains(wanted)).findFirst()
                .map(place -> place.kind().name()).orElse("THEME");
    }

    private static String titleOf(String body) {
        String title = ActionFields.shortened(body.lines().findFirst().orElse(body), MAX_TITLE);
        return title.length() < 5 ? title + " …".repeat(3) : title;
    }

    private ActionDraft newListing(ActionDraft draft, ReplyLanguage language) {
        String type = draft.get("propertyType");
        ActionDraft filled = "STUDIO".equals(type) || "ROOM".equals(type) ? draft.withDefault("bedrooms", "1") : draft;
        if (!Stream.of("propertyType", "place", "price", "bedrooms", "area").allMatch(filled::has)) {
            return filled;
        }
        ActionFields.Spot place = ActionFields.Spot.read(filled.get("place"));
        // The visitors read these two, so they are never in Darija written with Latin letters.
        ReplyLanguage written = language == ReplyLanguage.DARIJA ? ReplyLanguage.FRENCH : language;
        String[] facts = {"type", answers.say(written, "choice." + type), "district", place.district(),
                "city", place.city(), "area", filled.get("area")};
        return filled.withDefault("bathrooms", "1").withDefault("furnished", "NO")
                .withDefault("rentalType", "LONG_TERM")
                .withDefault("title", answers.say(written, "suggest.listingTitle", facts))
                .withDefault("description", answers.say(written, "suggest.listingText", facts));
    }

    private ActionDraft offer(ActionDraft draft, boolean isMine, boolean showsAmount, Jwt jwt) {
        OfferResponse offer = thread(draft, jwt).offers().stream()
                .filter(found -> found.status() == OfferStatus.PENDING && found.mine() == isMine)
                .findFirst().orElseThrow(() -> new NothingToAnswer("say.noOffer"));
        ActionDraft chosen = draft.with(ENTRY, offer.id().toString());
        return !showsAmount ? chosen : chosen.with("amount", ActionFields.plain(offer.amount()))
                .with("moveInDate", offer.moveInDate() == null ? null : offer.moveInDate().toString());
    }

    private ActionDraft visit(ActionDraft draft, Jwt jwt) {
        boolean confirms = draft.type() == ActionType.CONFIRM_VISIT;
        VisitResponse visit = thread(draft, jwt).visits().reversed().stream()
                .filter(found -> confirms ? found.status() == VisitStatus.PROPOSED && !found.mine()
                        : found.status() != VisitStatus.CANCELLED)
                .findFirst().orElseThrow(() -> new NothingToAnswer("say.noVisit"));
        return draft.with(ENTRY, visit.id().toString())
                .with("scheduledAt", ActionFields.dateTime(visit.scheduledAt()));
    }

    private ThreadResponse thread(ActionDraft draft, Jwt jwt) {
        return conversationService.thread(UUID.fromString(draft.target().id()), null, jwt);
    }

    // --- The member answers a question ---

    static boolean isStop(String text) {
        return STOP.matcher(SearchText.normalize(text).replaceAll("[.!،,]", "").trim()).matches();
    }

    Reply answer(Pending pending, String text, ChatConversation conversation, Jwt jwt) {
        ReplyLanguage language = conversation.language();
        if (isStop(text)) {
            conversation.await(null);
            return new Reply(answers.say(language, "say.cancelled"));
        }
        ActionDraft draft = pending.draft();
        if (pending.field().equals(TARGET)) {
            return chosen(text, pending.options())
                    .map(target -> prepare(draft.about(target), conversation, jwt))
                    .orElseGet(() -> which(draft, pending.options(), conversation));
        }
        ActionField field = ActionSpec.of(draft.type()).field(pending.field()).orElseThrow();
        return fields.fill(draft, field, text, jwt)
                .map(filled -> prepare(filled, conversation, jwt, filled.type() == ActionType.PUBLISH_LISTING))
                .orElseGet(() -> ask(draft, field, conversation, answers.say(language, "say.invalid") + " "
                        + fields.problem(field, language) + "\n"));
    }

    /** "2", "la deuxième" is left to the numbers, or a part of the name that only one of them has. */
    private static Optional<ActionTarget> chosen(String text, List<ActionTarget> options) {
        String wanted = SearchText.normalize(text);
        String digits = wanted.replaceAll("\\D", "");
        if (!digits.isEmpty() && digits.length() < 3 && wanted.length() < 12) {
            int number = Integer.parseInt(digits);
            return number >= 1 && number <= options.size() ? Optional.of(options.get(number - 1)) : Optional.empty();
        }
        List<ActionTarget> named = options.stream().filter(option -> {
            String title = SearchText.normalize(option.title());
            return title.contains(wanted) || wanted.contains(title);
        }).toList();
        return named.size() == 1 ? Optional.of(named.getFirst()) : Optional.empty();
    }

    /** What an action gave, so that the member can go on with it: "comment on it". */
    Optional<ActionTarget> result(ActionDraft draft, ActionRunner.Done done) {
        ActionTarget.Kind kind = "post".equals(done.open()) ? ActionTarget.Kind.POST
                : "conversation".equals(done.open()) ? ActionTarget.Kind.CONVERSATION : null;
        if (kind == null) {
            return Optional.empty();
        }
        String title = draft.find("title").orElseGet(() -> draft.target() == null ? "" : draft.target().title());
        return Optional.of(new ActionTarget(kind, done.route().substring(done.route().lastIndexOf('/') + 1), title,
                null, done.route(), null));
    }

    // --- The member decides ---

    /** The same action with other details, on a new card: the old one can no longer be confirmed. */
    ChatEditResponse edit(Prepared prepared, Map<String, String> values, ChatConversation conversation, Jwt jwt) {
        ReplyLanguage language = conversation.language();
        ActionDraft draft = prepared.draft();
        Map<String, String> problems = new LinkedHashMap<>();
        for (ActionField field : ActionSpec.of(draft.type()).fields()) {
            String text = values.get(field.name());
            if (text == null || field.isFixed() || text.equals(draft.get(field.name()))) {
                continue;
            }
            if (text.isBlank()) {
                if (field.isRequired()) {
                    problems.put(field.name(), answers.say(language, "wrong.required"));
                } else {
                    draft = draft.with(field.name(), null);
                }
                continue;
            }
            ActionDraft before = draft;
            draft = fields.fill(draft, field, text, jwt)
                    // The name of a whole city does not say where the home is.
                    .filter(filled -> field.kind() != Kind.PLACE || filled.has(field.name())
                            && !filled.get(field.name()).equals(before.get(field.name())))
                    .orElseGet(() -> {
                        problems.put(field.name(), fields.problem(field, language));
                        return before;
                    });
        }
        return problems.isEmpty()
                ? new ChatEditResponse(card(draft, conversation), Map.of()) : new ChatEditResponse(null, problems);
    }

    /** The only place where DarAI changes something. */
    ActionRunner.Done run(ActionDraft draft, Jwt jwt) {
        ActionSpec spec = ActionSpec.of(draft.type());
        if (spec.role() != null && !hasRole(spec.role()) && !hasRole(AppRole.SEMSAR)) {
            throw new ForbiddenOperationException("This action needs the role " + spec.role());
        }
        return runner.run(draft, jwt);
    }

    /** What waited for the action that just ran. */
    Optional<Reply> following(ActionDraft done, ChatConversation conversation, Jwt jwt) {
        return Optional.ofNullable(done.next()).map(next -> prepare(next, conversation, jwt, true));
    }

    /**
     * The same failure with a reason that the member understands; anything unexpected stays as it is.
     *
     * @param type null when the action was only being prepared
     */
    RuntimeException explained(RuntimeException failure, ActionType type, ReplyLanguage language) {
        return switch (failure) {
            case ConflictException ex -> new ConflictException(say(language,
                    type == ActionType.CREATE_COMMUNITY ? "fail.sameName"
                            : type == ActionType.MAKE_OFFER ? "fail.pendingOffer" : "fail.conflict"));
            case OptimisticLockingFailureException ex -> new ConflictException(say(language, "fail.conflict"));
            case DataIntegrityViolationException ex -> new ConflictException(say(language, "fail.conflict"));
            case ResourceNotFoundException ex -> new ResourceNotFoundException(say(language, "fail.missing"));
            case ForbiddenOperationException ex -> new ForbiddenOperationException(say(language, "fail.forbidden"));
            case TooManyRequestsException ex -> new TooManyRequestsException(say(language, "fail.tooMany"));
            case BadRequestException ex -> new BadRequestException(say(language, "fail.invalid"));
            case BusinessRuleException ex -> new BusinessRuleException(say(language,
                    type == ActionType.PUBLISH_DRAFT && ex.getMessage().contains("photo") ? "fail.photo"
                            : ex.getMessage().contains("no longer available") ? "fail.unavailableListing"
                            : "fail.rule"));
            default -> failure;
        };
    }

    private String say(ReplyLanguage language, String key) {
        return answers.say(language, key, "edit", answers.say(language, "card.edit"));
    }

    private static boolean hasRole(AppRole role) {
        return SecurityUtils.hasRole(SecurityContextHolder.getContext().getAuthentication(), role);
    }
}
