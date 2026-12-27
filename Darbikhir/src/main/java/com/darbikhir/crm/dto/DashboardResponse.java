package com.darbikhir.crm.dto;

import com.darbikhir.crm.entity.ProspectStage;

import java.util.Map;

/** @param prospects number of prospects at every stage, zero included */
public record DashboardResponse(Map<ProspectStage, Long> prospects, long publishedListings) {
}
