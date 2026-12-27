package com.darbikhir.pro.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

/** What a semsar writes about their activity. Rows are inserted by the repository. */
@Entity
@Table(name = "professional_profiles")
public class ProfessionalProfile {

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @Column(name = "agency_name", length = 120)
    private String agencyName;

    @Column(name = "activity_zone", length = 200)
    private String activityZone;

    @Column(name = "presentation", length = 1000)
    private String presentation;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected ProfessionalProfile() {
    }

    public void update(String agencyName, String activityZone, String presentation) {
        this.agencyName = agencyName;
        this.activityZone = activityZone;
        this.presentation = presentation;
        this.updatedAt = Instant.now();
    }

    public String getAgencyName() {
        return agencyName;
    }

    public String getActivityZone() {
        return activityZone;
    }

    public String getPresentation() {
        return presentation;
    }
}
