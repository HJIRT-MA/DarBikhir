package com.darbikhir.chat.service;

import com.darbikhir.chat.service.ActionFields.Spot;
import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.community.dto.CommentRequest;
import com.darbikhir.community.dto.CommunityRequest;
import com.darbikhir.community.dto.CommunityUpdateRequest;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.VoteDirection;
import com.darbikhir.community.entity.CommunityKind;
import com.darbikhir.community.entity.PostTag;
import com.darbikhir.community.service.CommentService;
import com.darbikhir.community.service.CommunityService;
import com.darbikhir.community.service.PostService;
import com.darbikhir.crm.dto.ProspectRequest;
import com.darbikhir.crm.dto.ProspectResponse;
import com.darbikhir.crm.entity.ProspectStage;
import com.darbikhir.crm.service.ProspectService;
import com.darbikhir.deal.dto.ConversationRequest;
import com.darbikhir.deal.dto.MessageRequest;
import com.darbikhir.deal.dto.OfferRequest;
import com.darbikhir.deal.dto.VisitRequest;
import com.darbikhir.deal.service.ConversationService;
import com.darbikhir.deal.service.OfferService;
import com.darbikhir.deal.service.VisitService;
import com.darbikhir.listing.dto.ListingRequest;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.listing.service.ListingService;
import com.darbikhir.moderation.dto.ReportRequest;
import com.darbikhir.moderation.entity.ReportReason;
import com.darbikhir.moderation.entity.ReportTargetType;
import com.darbikhir.moderation.service.ReportService;
import com.darbikhir.user.dto.UpdateUserProfileRequest;
import com.darbikhir.user.service.UserService;
import jakarta.validation.Validator;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Runs a confirmed action through the services of the application, with their checks and their limits.
 * The controllers validate the requests, so they are validated here as well.
 */
@Component
class ActionRunner {

    private final CommunityService communityService;
    private final PostService postService;
    private final CommentService commentService;
    private final ListingService listingService;
    private final ConversationService conversationService;
    private final OfferService offerService;
    private final VisitService visitService;
    private final ReportService reportService;
    private final ProspectService prospectService;
    private final UserService userService;
    private final Validator validator;

    ActionRunner(
            CommunityService communityService,
            PostService postService,
            CommentService commentService,
            ListingService listingService,
            ConversationService conversationService,
            OfferService offerService,
            VisitService visitService,
            ReportService reportService,
            ProspectService prospectService,
            UserService userService,
            Validator validator) {
        this.communityService = communityService;
        this.postService = postService;
        this.commentService = commentService;
        this.listingService = listingService;
        this.conversationService = conversationService;
        this.offerService = offerService;
        this.visitService = visitService;
        this.reportService = reportService;
        this.prospectService = prospectService;
        this.userService = userService;
        this.validator = validator;
    }

    /**
     * @param open           text of the button, see {@code open.*} in actions.json, or null
     * @param draftListingId a listing that waits for its photos, or null
     */
    record Done(String open, String route, UUID draftListingId) {

        private Done(String open, String route) {
            this(open, route, null);
        }
    }

    Done run(ActionDraft draft, Jwt jwt) {
        return switch (draft.type()) {
            case CREATE_COMMUNITY -> community(communityService.create(valid(new CommunityRequest(
                    CommunityKind.valueOf(draft.get("kind")), draft.get("name"), draft.get("description"),
                    draft.get("rules"))), jwt).slug());
            case EDIT_COMMUNITY -> community(communityService.update(slug(draft), valid(new CommunityUpdateRequest(
                    draft.get("description"), draft.get("rules"))), jwt).slug());
            case JOIN_COMMUNITY -> community(communityService.join(slug(draft), jwt).slug());
            case LEAVE_COMMUNITY -> community(communityService.leave(slug(draft), jwt).slug());
            case WRITE_POST -> post(postService.create(slug(draft), valid(new PostRequest(draft.get("title"),
                    draft.get("body"), draft.find("tag").map(PostTag::valueOf).orElse(null), null, null)), jwt).id());
            case EDIT_POST -> {
                PostResponse post = postService.get(id(draft), jwt);
                yield post(postService.update(post.id(), valid(new PostRequest(draft.get("title"),
                        draft.get("body"), post.tag(), post.linkUrl(),
                        post.listing() == null ? null : post.listing().id())), jwt).id());
            }
            case DELETE_POST -> {
                postService.delete(id(draft), jwt);
                yield new Done(null, null);
            }
            case COMMENT_POST -> {
                commentService.create(id(draft), valid(new CommentRequest(draft.get("body"), null)), jwt);
                yield post(id(draft));
            }
            case SAVE_POST -> {
                postService.save(id(draft), jwt);
                yield new Done("saved", "/saved-posts");
            }
            case UNSAVE_POST -> {
                postService.unsave(id(draft), jwt);
                yield new Done("saved", "/saved-posts");
            }
            case UPVOTE_POST, DOWNVOTE_POST -> {
                postService.vote(id(draft), VoteDirection.valueOf(
                        draft.type().name().startsWith("UP") ? "UP" : "DOWN"), jwt);
                yield post(id(draft));
            }
            case REPORT_POST -> report(ReportTargetType.POST, draft, jwt);
            case REPORT_LISTING -> report(ReportTargetType.LISTING, draft, jwt);
            case SAVE_FAVORITE -> {
                listingService.addFavorite(id(draft), jwt);
                yield new Done("favorites", "/favorites");
            }
            case REMOVE_FAVORITE -> {
                listingService.removeFavorite(id(draft), jwt);
                yield new Done("favorites", "/favorites");
            }
            case CONTACT_OWNER -> conversation(conversationService.contact(valid(
                    new ConversationRequest(id(draft), draft.get("message"))), jwt).id());
            case PUBLISH_LISTING -> {
                UUID listingId = listingService.create(newListing(draft), jwt).id();
                yield new Done("listing", "/listings/" + listingId, listingId);
            }
            case EDIT_LISTING -> listing(listingService.update(
                    id(draft), changed(listingService.get(id(draft), jwt), draft), jwt).id());
            case PUBLISH_DRAFT -> listing(listingService.publish(id(draft), jwt).id());
            case ARCHIVE_LISTING -> {
                listingService.archive(id(draft), jwt);
                yield new Done("myListings", "/my-listings");
            }
            case REPLY -> {
                conversationService.send(id(draft), valid(new MessageRequest(draft.get("message"))), jwt);
                yield conversation(id(draft));
            }
            case MAKE_OFFER -> {
                offerService.propose(id(draft), offer(draft), jwt);
                yield conversation(id(draft));
            }
            case COUNTER_OFFER -> {
                offerService.counter(id(draft), entry(draft), offer(draft), jwt);
                yield conversation(id(draft));
            }
            case ACCEPT_OFFER -> {
                offerService.accept(id(draft), entry(draft), jwt);
                yield conversation(id(draft));
            }
            case REFUSE_OFFER -> {
                offerService.refuse(id(draft), entry(draft), jwt);
                yield conversation(id(draft));
            }
            case CANCEL_OFFER -> {
                offerService.cancel(id(draft), entry(draft), jwt);
                yield conversation(id(draft));
            }
            case PROPOSE_VISIT -> {
                visitService.propose(id(draft), valid(
                        new VisitRequest(ActionFields.instant(draft.get("scheduledAt")))), jwt);
                yield conversation(id(draft));
            }
            case CONFIRM_VISIT -> {
                visitService.confirm(id(draft), entry(draft), jwt);
                yield conversation(id(draft));
            }
            case CANCEL_VISIT -> {
                visitService.cancel(id(draft), entry(draft), jwt);
                yield conversation(id(draft));
            }
            case BLOCK_CONTACT -> {
                conversationService.block(id(draft), jwt);
                yield conversation(id(draft));
            }
            case EDIT_PROFILE -> {
                userService.updateCurrentUser(jwt, valid(new UpdateUserProfileRequest(
                        draft.get("fullName"), draft.get("phone"), draft.get("city"))), List.of());
                yield new Done("profile", "/profile");
            }
            case BECOME_OWNER -> {
                userService.becomeOwner(jwt, List.of());
                yield new Done("profile", "/profile");
            }
            case ADD_PROSPECT -> {
                prospectService.create(valid(new ProspectRequest(
                        draft.get("name"), draft.get("phone"), draft.get("notes"), null, null)), jwt);
                yield prospects();
            }
            case EDIT_PROSPECT -> {
                ProspectResponse prospect = prospectService.get(id(draft), jwt);
                prospectService.update(prospect.id(), valid(new ProspectRequest(draft.get("name"),
                        draft.get("phone"), draft.get("notes"), prospect.listingId(),
                        prospect.conversationId())), jwt);
                yield prospects();
            }
            case MOVE_PROSPECT -> {
                prospectService.moveTo(id(draft), ProspectStage.valueOf(draft.get("stage")), jwt);
                yield prospects();
            }
        };
    }

    private Done report(ReportTargetType type, ActionDraft draft, Jwt jwt) {
        reportService.create(valid(new ReportRequest(
                type, id(draft), ReportReason.valueOf(draft.get("reason")), draft.get("details"))), jwt);
        return new Done(null, null);
    }

    private ListingRequest newListing(ActionDraft draft) {
        Spot place = Spot.read(draft.get("place"));
        return valid(new ListingRequest(
                draft.get("title"), draft.get("description"), place.city(), place.district(), null,
                place.lat(), place.lng(), new BigDecimal(draft.get("price")),
                PropertyType.valueOf(draft.get("propertyType")), RentalType.valueOf(draft.get("rentalType")),
                Integer.valueOf(draft.get("bedrooms")), Integer.valueOf(draft.get("bathrooms")),
                Integer.valueOf(draft.get("area")), draft.get("furnished").equals("YES"),
                draft.find("availableFrom").map(LocalDate::parse).orElse(null), Set.of()));
    }

    /** What the card does not show stays as it is. */
    private ListingRequest changed(ListingResponse listing, ActionDraft draft) {
        return valid(new ListingRequest(
                draft.get("title"), draft.get("description"), listing.city(), listing.district(), listing.address(),
                listing.latitude(), listing.longitude(), new BigDecimal(draft.get("price")),
                listing.propertyType(), listing.rentalType(), Integer.valueOf(draft.get("bedrooms")),
                Integer.valueOf(draft.get("bathrooms")), Integer.valueOf(draft.get("area")),
                draft.get("furnished").equals("YES"),
                draft.find("availableFrom").map(LocalDate::parse).orElse(null), Set.copyOf(listing.features())));
    }

    private OfferRequest offer(ActionDraft draft) {
        return valid(new OfferRequest(new BigDecimal(draft.get("amount")),
                draft.find("moveInDate").map(LocalDate::parse).orElse(null)));
    }

    private <T> T valid(T request) {
        if (!validator.validate(request).isEmpty()) {
            throw new BadRequestException("Invalid request");
        }
        return request;
    }

    private static UUID id(ActionDraft draft) {
        return UUID.fromString(draft.target().id());
    }

    private static String slug(ActionDraft draft) {
        return draft.target().id();
    }

    /** The offer or the visit that the card showed, never the latest one. */
    private static UUID entry(ActionDraft draft) {
        return UUID.fromString(draft.get(ActionDesk.ENTRY));
    }

    private static Done community(String slug) {
        return new Done("community", "/community/" + slug);
    }

    private static Done post(UUID id) {
        return new Done("post", "/posts/" + id);
    }

    private static Done listing(UUID id) {
        return new Done("listing", "/listings/" + id);
    }

    private static Done conversation(UUID id) {
        return new Done("conversation", "/messages/" + id);
    }

    private static Done prospects() {
        return new Done("prospects", "/pro");
    }
}
