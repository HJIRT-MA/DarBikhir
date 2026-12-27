package com.darbikhir.community.repository;

import com.darbikhir.community.entity.Community;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

public interface CommunityRepository extends Repository<Community, String> {

    List<Community> findAllByOrderByDisplayOrder();

    Optional<Community> findBySlug(String slug);
}
