package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ActionType;
import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.notification.dto.NotificationResponse;
import com.darbikhir.notification.service.NotificationService;
import com.darbikhir.security.AppRole;
import com.darbikhir.security.SecurityUtils;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/** The tools of the model that read the member's own things at once, or prepare an action for them. */
@Component
class ActionTools {

    /** A small model chooses badly among many tools: each message only gets those of its subject. */
    enum Topic {
        COMMUNITIES("communaute|community|communities|groupe|group|post|poste|publication|commentaire|comment|vote|voter"
                + "|jama3a|majmou3a|bost|lpost|commenter|signaler|report|تجمع|مجموعة|بوست|منشور|تعليق|مجتمع|كروب|بلغ|نبلغ",
                "community_action", "write_post", "create_community", "search_posts", "post_action"),
        LISTINGS("mes annonces|mon annonce|my listings?|my ad|publier|publish|archiver|archive|brouillon|draft|modifier|edit"
                + "|nnecher|annonces dyali|annonce dyali|signaler|report|اعلاناتي|اعلان ديالي|الاعلانات ديالي|ننشر|نشر|نبلغ|بلغ",
                "publish_listing", "my_listings", "my_listing_action", "report_listing"),
        DEALS("messages?|conversations?|repondre|reponds?|reply|answer|offre|offres|offer|contre offre|accepter|accept|refuser"
                + "|refuse|visite|visites|visit|visiter|bloquer|block|negocier|jaweb|jawb|njaweb|lmessage|n9bel|nrfed|rendez vous"
                + "|رسالة|رسائل|ميساج|ميساجات|جاوب|نجاوب|عرض|العرض|زيارة|الزيارة|نقبل|نرفض|بلوكي|موعد",
                "my_conversations", "conversation_action"),
        ACCOUNT("profil|profile|telephone|phone|numero|nom|name|ville|proprietaire|owner|notifications?|nouveautes|news"
                + "|moul dar|smiyti|nemra|nemrti|tilifoun|بروفيل|سميتي|نمرتي|نمرة|تيليفون|هاتفي|مول دار|اشعارات|الاشعارات|جديد",
                "edit_profile", "become_owner", "my_notifications"),
        PROSPECTS("prospects?|clients?|crm|zboun|زبون|زبناء|الزبون|كليان",
                "my_prospects", "add_prospect", "prospect_action"),
        FAVORITES("favoris?|favorites?|favourites?|lfavoris|المفضلة|مفضلة", "my_favorites", "remove_favorite");

        private final Pattern words;
        private final Set<String> tools;

        Topic(String words, String... tools) {
            this.words = Pattern.compile("(?<![\\p{L}\\p{N}])(?:[وفلب]?ال|[وفلب])?(?:" + words + ")(?![\\p{L}\\p{N}])");
            this.tools = Set.of(tools);
        }
    }

    private static final int MAX_ITEMS = 8;

    private final ActionDesk desk;
    private final ActionTargets targets;
    private final ActionFields fields;
    private final NotificationService notificationService;
    private final ReadyAnswers answers;

    ActionTools(
            ActionDesk desk,
            ActionTargets targets,
            ActionFields fields,
            NotificationService notificationService,
            ReadyAnswers answers) {
        this.desk = desk;
        this.targets = targets;
        this.fields = fields;
        this.notificationService = notificationService;
        this.answers = answers;
    }

    /** True when the model may see this tool now: it is always there, or its subject is in the message. */
    static boolean isOffered(String tool, Set<Topic> topics) {
        return Arrays.stream(Topic.values()).noneMatch(topic -> topic.tools.contains(tool))
                || topics.stream().anyMatch(topic -> topic.tools.contains(tool));
    }

    static Set<Topic> topicsOf(String message) {
        String text = SearchText.normalize(message);
        return Arrays.stream(Topic.values()).filter(topic -> topic.words.matcher(text).find())
                .collect(Collectors.toCollection(() -> EnumSet.noneOf(Topic.class)));
    }

    /** @return empty when the tool is not one of these */
    Optional<ActionDesk.Reply> run(String tool, ToolArguments arguments, ChatConversation conversation, Jwt jwt) {
        return Optional.ofNullable(switch (tool) {
            case "create_community" -> act(ActionType.CREATE_COMMUNITY, arguments, null, conversation, jwt);
            case "community_action" -> act(arguments, "_COMMUNITY", conversation, jwt);
            case "write_post" -> act(ActionType.WRITE_POST, arguments, null, conversation, jwt);
            case "post_action" -> act(arguments, "_POST", conversation, jwt);
            case "publish_listing" -> act(ActionType.PUBLISH_LISTING, arguments, null, conversation, jwt);
            case "my_listing_action" -> act(
                    arguments.text("action").filter("PUBLISH"::equalsIgnoreCase).isPresent()
                            ? ActionType.PUBLISH_DRAFT
                            : arguments.text("action").filter("ARCHIVE"::equalsIgnoreCase).isPresent()
                            ? ActionType.ARCHIVE_LISTING : ActionType.EDIT_LISTING, arguments, null, conversation, jwt);
            case "remove_favorite" -> act(ActionType.REMOVE_FAVORITE, arguments, null, conversation, jwt);
            case "conversation_action" -> act(arguments, "", conversation, jwt);
            case "edit_profile" -> act(ActionType.EDIT_PROFILE, arguments, null, conversation, jwt);
            case "become_owner" -> act(ActionType.BECOME_OWNER, arguments, null, conversation, jwt);
            case "add_prospect" -> act(ActionType.ADD_PROSPECT, arguments, null, conversation, jwt);
            case "prospect_action" -> act(arguments, "_PROSPECT", conversation, jwt);
            case "my_listings" -> list(ActionTarget.Kind.MY_LISTING, "", conversation, jwt);
            case "my_favorites" -> list(ActionTarget.Kind.FAVORITE, "", conversation, jwt);
            case "my_conversations" -> list(ActionTarget.Kind.CONVERSATION,
                    arguments.text("person").orElse(""), conversation, jwt);
            case "my_prospects" -> list(ActionTarget.Kind.PROSPECT, "", conversation, jwt);
            case "search_posts" -> list(switch (arguments.text("which").orElse("").toUpperCase(Locale.ROOT)) {
                case "MINE" -> ActionTarget.Kind.MY_POST;
                case "SAVED" -> ActionTarget.Kind.SAVED_POST;
                default -> ActionTarget.Kind.POST;
            }, arguments.text("text").orElse(""), conversation, jwt);
            case "my_notifications" -> notifications(conversation.language(), jwt);
            default -> null;
        });
    }

    /** "JOIN" and "_COMMUNITY" make JOIN_COMMUNITY. An action that does not exist gives nothing. */
    private ActionDesk.Reply act(
            ToolArguments arguments, String suffix, ChatConversation conversation, Jwt jwt) {
        String name = arguments.text("action").orElse("").trim().toUpperCase(Locale.ROOT) + suffix;
        return Arrays.stream(ActionType.values()).filter(type -> type.name().equals(name)).findFirst()
                .map(type -> act(type, arguments, null, conversation, jwt)).orElse(null);
    }

    /** @param target what the member means, or null to look for it */
    ActionDesk.Reply act(
            ActionType type, ToolArguments arguments, ActionTarget target, ChatConversation conversation, Jwt jwt) {
        ActionDraft draft = ActionDraft.of(type).about(target);
        for (ActionField field : ActionSpec.of(type).fields()) {
            if (!field.isFixed()) {
                ActionDraft before = draft;
                // A wrong value of the model is left out: the member is asked for it.
                draft = arguments.written(field.name())
                        .flatMap(text -> fields.fill(before, field, text, jwt)).orElse(before);
            }
        }
        ActionTarget.Kind kind = ActionSpec.of(type).target();
        if (target != null || kind == ActionTarget.Kind.NONE) {
            return desk.prepare(draft, conversation, jwt);
        }
        ActionDraft ready = draft;
        return listed(kind, arguments, conversation)
                .map(chosen -> desk.prepare(ready.about(chosen), conversation, jwt))
                .orElseGet(() -> arguments.text("target")
                        .map(name -> desk.prepareFor(ready, new ActionReader.Order(ready, name), conversation, jwt))
                        .orElseGet(() -> desk.prepare(ready, conversation, jwt)));
    }

    /** "The second one" of the last list. */
    private static Optional<ActionTarget> listed(
            ActionTarget.Kind kind, ToolArguments arguments, ChatConversation conversation) {
        List<ActionTarget> items = conversation.items();
        boolean isSameKind = !items.isEmpty() && (items.getFirst().kind() == kind
                || kind == ActionTarget.Kind.POST && items.getFirst().kind().isPost());
        if (!isSameKind) {
            return Optional.empty();
        }
        // "Comment on it", when only one is on the screen.
        return items.size() == 1 && arguments.text("target").isEmpty() ? Optional.of(items.getFirst())
                : arguments.count("number", 1, items.size()).map(number -> items.get(number - 1));
    }

    private ActionDesk.Reply list(ActionTarget.Kind kind, String name, ChatConversation conversation, Jwt jwt) {
        ReplyLanguage language = conversation.language();
        if (kind == ActionTarget.Kind.PROSPECT
                && !SecurityUtils.hasRole(SecurityContextHolder.getContext().getAuthentication(), AppRole.SEMSAR)) {
            return new ActionDesk.Reply(answers.say(language, "say.needSemsar"), List.of());
        }
        List<ActionTarget> found = targets.find(kind, name, conversation, jwt);
        conversation.list(found);
        return found.isEmpty() ? new ActionDesk.Reply(answers.say(language, "say.noItems"), List.of())
                : new ActionDesk.Reply(answers.say(language, "say.items"), List.of(ActionDesk.items(found, false)));
    }

    private ActionDesk.Reply notifications(ReplyLanguage language, Jwt jwt) {
        List<ChatEvent.Item> items = notificationService.list(0, MAX_ITEMS, jwt).content().stream()
                .map(news -> new ChatEvent.Item(answers.say(language, "news." + news.type()),
                        Stream.of(news.actorName(), news.listingTitle()).filter(Objects::nonNull)
                                .collect(Collectors.joining(" · ")), routeOf(news))).toList();
        return items.isEmpty() ? new ActionDesk.Reply(answers.say(language, "say.noItems"), List.of())
                : new ActionDesk.Reply(answers.say(language, "say.items"), List.of(new ChatEvent.Items(items, false)));
    }

    private static String routeOf(NotificationResponse news) {
        return news.conversationId() != null ? "/messages/" + news.conversationId()
                : news.postId() != null ? "/posts/" + news.postId()
                : news.listingId() != null ? "/listings/" + news.listingId() : "/notifications";
    }
}
