package com.darbikhir.ai.service;

import com.darbikhir.ai.dto.AiCriteria;
import com.darbikhir.ai.dto.AiSearchRequest;
import com.darbikhir.ai.dto.AiSearchResponse;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.service.ListingService;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import jakarta.validation.ConstraintViolationException;
import jakarta.validation.Validator;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

import java.util.Optional;

/**
 * Turns a member's natural-language query into validated search filters and runs the existing J2
 * listing search. Intentionally non-transactional so any external LLM HTTP call never holds a database
 * connection from the pool. Never logs the query sentence, never generates SQL, and never exposes hidden listings.
 */
@Service
public class AiSearchService {

    private static final Logger log = LoggerFactory.getLogger(AiSearchService.class);

    private final LlmQueryParser llmParser;
    private final RuleBasedQueryParser ruleParser;
    private final ListingService listingService;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;
    private final Validator validator;

    public AiSearchService(
            LlmQueryParser llmParser,
            RuleBasedQueryParser ruleParser,
            ListingService listingService,
            UserService userService,
            MemberRateLimiter rateLimiter,
            Validator validator) {
        this.llmParser = llmParser;
        this.ruleParser = ruleParser;
        this.listingService = listingService;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
        this.validator = validator;
    }

    public AiSearchResponse search(AiSearchRequest request, Jwt jwt) {
        User member = userService.requireActiveUser(jwt);
        rateLimiter.acquire(member.getId(), MemberAction.AI_SEARCH);

        boolean llmConfigured = llmParser.isConfigured();
        Optional<ListingSearchRequest> llmCriteria = llmConfigured
                ? llmParser.tryParse(request.query(), request.page(), request.size())
                : Optional.empty();

        boolean fallbackUsed = llmConfigured && llmCriteria.isEmpty();
        String engine = llmCriteria.isPresent() ? "LLM" : "RULE_BASED";
        ListingSearchRequest criteria = llmCriteria
                .orElseGet(() -> ruleParser.parse(request.query(), request.page(), request.size()));

        var violations = validator.validate(criteria);
        if (!violations.isEmpty()) {
            throw new ConstraintViolationException(violations);
        }

        PageResponse<ListingResponse> results = listingService.search(criteria, jwt);
        log.info("SECURITY_AUDIT event=AI_SEARCH userId={} engine={} fallback={}",
                member.getId(), engine, fallbackUsed);
        return new AiSearchResponse(AiCriteria.from(criteria), engine, fallbackUsed, results);
    }
}
