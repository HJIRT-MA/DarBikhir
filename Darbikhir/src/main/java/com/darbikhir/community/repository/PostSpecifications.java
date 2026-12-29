package com.darbikhir.community.repository;

import com.darbikhir.common.text.SearchText;
import com.darbikhir.community.entity.CommunityMember;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.entity.PostTag;
import com.darbikhir.community.entity.UserBlock;
import com.darbikhir.user.entity.UserStatus;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.springframework.data.jpa.domain.Specification;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** Filters of the lists of posts. Every list starts with {@link #visibleTo}. */
public final class PostSpecifications {

    private static final char ESCAPE = '\\';

    private PostSpecifications() {
    }

    /**
     * Posts that are not hidden and whose author is neither suspended nor blocked by the viewer.
     * Members always see their own posts.
     */
    public static Specification<Post> visibleTo(UUID viewerId) {
        return (root, query, cb) -> {
            Subquery<UUID> blocks = query.subquery(UUID.class);
            Root<UserBlock> block = blocks.from(UserBlock.class);
            blocks.select(block.get("blockedId")).where(
                    cb.equal(block.get("blockerId"), viewerId),
                    cb.equal(block.get("blockedId"), root.get("author").get("id")));
            return cb.or(
                    cb.equal(root.get("author").get("id"), viewerId),
                    cb.and(
                            cb.isNull(root.get("hiddenAt")),
                            cb.equal(root.get("author").get("status"), UserStatus.ACTIVE),
                            cb.not(cb.exists(blocks))));
        };
    }

    public static Specification<Post> inCommunity(String slug) {
        return (root, query, cb) -> cb.equal(root.get("community").get("slug"), slug);
    }

    public static Specification<Post> inCommunitiesOf(UUID memberId) {
        return (root, query, cb) -> {
            Subquery<String> joined = query.subquery(String.class);
            Root<CommunityMember> member = joined.from(CommunityMember.class);
            joined.select(member.get("communitySlug")).where(cb.equal(member.get("userId"), memberId));
            return root.get("community").get("slug").in(joined);
        };
    }

    public static Specification<Post> writtenBy(UUID authorId) {
        return (root, query, cb) -> cb.equal(root.get("author").get("id"), authorId);
    }

    /** @param start null for all posts */
    public static Specification<Post> since(Instant start) {
        return (root, query, cb) ->
                start == null ? cb.conjunction() : cb.greaterThanOrEqualTo(root.get("createdAt"), start);
    }

    /** @param tag null for all posts */
    public static Specification<Post> tagged(PostTag tag) {
        return (root, query, cb) -> tag == null ? cb.conjunction() : cb.equal(root.get("tag"), tag);
    }

    /** Posts that contain every word, whatever the accents and the case. */
    public static Specification<Post> matching(String text) {
        return (root, query, cb) -> {
            List<Predicate> words = new ArrayList<>();
            for (String word : SearchText.normalize(text).split(" ")) {
                if (!word.isEmpty()) {
                    words.add(cb.like(root.get("searchText"), "%" + escapeLike(word) + "%", ESCAPE));
                }
            }
            return cb.and(words.toArray(Predicate[]::new));
        };
    }

    private static String escapeLike(String word) {
        return word.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
    }
}
