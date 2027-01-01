package com.darbikhir.chat.service;

import com.darbikhir.explore.dto.ExploreListingPinDto;

/**
 * Something the member can act on, found with their own rights.
 *
 * @param id       identifier, or short name of a community
 * @param subtitle second line of the list, or null
 * @param listing  preview of the listing, or null
 */
record ActionTarget(Kind kind, String id, String title, String subtitle, String route, ExploreListingPinDto listing) {

    enum Kind {
        NONE,
        /** A listing of the current search. */
        LISTING,
        FAVORITE,
        MY_LISTING,
        COMMUNITY,
        JOINED_COMMUNITY,
        MODERATED_COMMUNITY,
        POST,
        MY_POST,
        SAVED_POST,
        CONVERSATION,
        PROSPECT;

        boolean isPost() {
            return this == POST || this == MY_POST || this == SAVED_POST;
        }

        boolean isCommunity() {
            return this == COMMUNITY || this == JOINED_COMMUNITY || this == MODERATED_COMMUNITY;
        }
    }
}
