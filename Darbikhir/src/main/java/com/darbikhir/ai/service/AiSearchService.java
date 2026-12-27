package com.darbikhir.ai.service;

import com.darbikhir.ai.dto.AiCriteria;
import com.darbikhir.ai.dto.AiSearchRequest;
import com.darbikhir.ai.dto.AiSearchResponse;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.common.text.SearchText;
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
import org.springframework.util.CollectionUtils;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Optional;

/**
 * Turns a member's natural-language query into validated search filters and runs the existing J2
 * listing search. Intentionally non-transactional so any external LLM HTTP call never holds a database
 * connection from the pool. Never logs the query sentence, never generates SQL, and never exposes hidden listings.
 */
@Service
public class AiSearchService {

    private static final Logger log = LoggerFactory.getLogger(AiSearchService.class);
    /** Each word tried costs one query. */
    private static final int MAX_WORDS_TRIED = 8;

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
        ListingSearchRequest understood = llmCriteria
                .orElseGet(() -> ruleParser.parse(request.query(), request.page(), request.size()));

        var violations = validator.validate(understood);
        if (!violations.isEmpty()) {
            throw new ConstraintViolationException(violations);
        }

        List<String> ignoredWords = new ArrayList<>();
        ListingSearchRequest criteria = withoutUselessWords(understood, ignoredWords);
        PageResponse<ListingResponse> results = listingService.search(criteria, jwt);
        log.info("SECURITY_AUDIT event=AI_SEARCH userId={} engine={} fallback={}",
                member.getId(), engine, fallbackUsed);
        return new AiSearchResponse(AiCriteria.from(criteria), engine, fallbackUsed, ignoredWords, results);
    }

    /**
     * The J2 search needs every word in the title, the city or the district, so one ordinary word would
     * hide all the listings. When nothing matches, only the words that still give a listing are kept.
     */
    private ListingSearchRequest withoutUselessWords(ListingSearchRequest search, List<String> ignoredWords) {
        ListingSearchRequest withoutText = search.withText(null);
        // With no other criterion, ignoring the words would answer a question that was not asked.
        if (!StringUtils.hasText(search.q()) || isEmpty(withoutText)
                || listingService.hasResults(search) || !listingService.hasResults(withoutText)) {
            return search;
        }
        String kept = null;
        int tried = 0;
        for (String word : new LinkedHashSet<>(List.of(SearchText.normalize(search.q()).split(" ")))) {
            String candidate = kept == null ? word : kept + " " + word;
            if (tried++ < MAX_WORDS_TRIED && listingService.hasResults(search.withText(candidate))) {
                kept = candidate;
            } else {
                ignoredWords.add(word);
            }
        }
        return search.withText(kept);
    }

    private static boolean isEmpty(ListingSearchRequest search) {
        return search.city() == null && search.minPrice() == null && search.maxPrice() == null
                && search.propertyType() == null && search.rentalType() == null && search.minBedrooms() == null
                && search.furnished() == null && search.availableOn() == null
                && CollectionUtils.isEmpty(search.features());
    }
}
