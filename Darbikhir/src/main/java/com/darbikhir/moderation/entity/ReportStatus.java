package com.darbikhir.moderation.entity;

public enum ReportStatus {
    OPEN,
    /** The content is acceptable and stays online. */
    DISMISSED,
    /** The content was hidden. */
    UPHELD
}
