package com.darbikhir.community.controller;

import com.darbikhir.community.dto.CommentRequest;
import com.darbikhir.community.dto.CommentResponse;
import com.darbikhir.community.dto.VoteRequest;
import com.darbikhir.community.dto.VoteResponse;
import com.darbikhir.community.service.CommentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/comments")
@Tag(name = "Comments", description = "Edit, delete and vote on comments")
public class CommentController {

    private final CommentService commentService;

    public CommentController(CommentService commentService) {
        this.commentService = commentService;
    }

    @PutMapping("/{id}")
    @Operation(summary = "Edit one's own comment")
    public CommentResponse update(
            @PathVariable UUID id, @Valid @RequestBody CommentRequest request, @AuthenticationPrincipal Jwt jwt) {
        return commentService.update(id, request, jwt);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Delete one's own comment; the replies of other members are kept")
    public void delete(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        commentService.delete(id, jwt);
    }

    @PutMapping("/{id}/vote")
    @Operation(summary = "Vote for or against a comment; replaces the previous vote")
    public VoteResponse vote(
            @PathVariable UUID id, @Valid @RequestBody VoteRequest request, @AuthenticationPrincipal Jwt jwt) {
        return commentService.vote(id, request.direction(), jwt);
    }

    @DeleteMapping("/{id}/vote")
    @Operation(summary = "Cancel one's own vote (idempotent)")
    public VoteResponse cancelVote(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return commentService.vote(id, null, jwt);
    }
}
