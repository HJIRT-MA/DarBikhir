package com.darbikhir.deal.repository;

import com.darbikhir.deal.entity.Visit;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface VisitRepository extends JpaRepository<Visit, UUID> {

    List<Visit> findByConversationIdOrderByEntryNumber(UUID conversationId);

    Optional<Visit> findByIdAndConversationId(UUID id, UUID conversationId);
}
