package com.darbikhir.community.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.BlockedMemberResponse;
import com.darbikhir.community.dto.MemberCommentResponse;
import com.darbikhir.community.dto.MemberProfileResponse;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.PostSort;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.community.repository.UserBlockRepository;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

/** Public activity of the members, and the members that one does not want to read. */
@Service
public class MemberService {

    private static final Logger log = LoggerFactory.getLogger(MemberService.class);

    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final UserBlockRepository blockRepository;
    private final PostService postService;
    private final UserService userService;

    public MemberService(
            PostRepository postRepository,
            CommentRepository commentRepository,
            UserBlockRepository blockRepository,
            PostService postService,
            UserService userService) {
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.blockRepository = blockRepository;
        this.postService = postService;
        this.userService = userService;
    }

    @Transactional(readOnly = true)
    public MemberProfileResponse getProfile(UUID memberId, Jwt jwt) {
        User member = requireActiveMember(memberId);
        return MemberProfileResponse.from(
                member,
                postRepository.totals(memberId),
                commentRepository.totals(memberId),
                blockRepository.existsByBlockerIdAndBlockedId(userService.viewerId(jwt), memberId));
    }

    @Transactional(readOnly = true)
    public PageResponse<PostResponse> listPosts(UUID memberId, PostSort sort, int page, int size, Jwt jwt) {
        requireActiveMember(memberId);
        return postService.listWrittenBy(memberId, sort, page, size, jwt);
    }

    @Transactional(readOnly = true)
    public PageResponse<MemberCommentResponse> listComments(UUID memberId, int page, int size) {
        requireActiveMember(memberId);
        return PageResponse.from(
                commentRepository.findVisibleBy(memberId, PageRequest.of(page, size)), MemberCommentResponse::from);
    }

    @Transactional
    public PageResponse<BlockedMemberResponse> listBlocked(int page, int size, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return PageResponse.from(
                blockRepository.findBlocked(userId, PageRequest.of(page, size)), BlockedMemberResponse::from);
    }

    @Transactional
    public void block(UUID memberId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        if (userId.equals(memberId)) {
            throw new BusinessRuleException("Members cannot block themselves");
        }
        requireActiveMember(memberId);
        blockRepository.insertIfAbsent(userId, memberId, Instant.now());
        log.info("SECURITY_AUDIT event=MEMBER_BLOCKED userId={} memberId={}", userId, memberId);
    }

    @Transactional
    public void unblock(UUID memberId, Jwt jwt) {
        blockRepository.remove(userService.requireActiveUser(jwt).getId(), memberId);
    }

    private User requireActiveMember(UUID memberId) {
        User member = userService.getByIdOrThrow(memberId);
        if (member.getStatus() != UserStatus.ACTIVE) {
            throw new ResourceNotFoundException("User not found");
        }
        return member;
    }
}
