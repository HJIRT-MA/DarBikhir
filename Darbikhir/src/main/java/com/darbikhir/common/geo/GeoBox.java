package com.darbikhir.common.geo;

public record GeoBox(double minLatitude, double maxLatitude, double minLongitude, double maxLongitude) {

    public GeoPoint center() {
        return new GeoPoint((minLatitude + maxLatitude) / 2, (minLongitude + maxLongitude) / 2);
    }

    /** Adds the given share of the width and of the height on each side. */
    public GeoBox grown(double share) {
        double latitudes = (maxLatitude - minLatitude) * share;
        double longitudes = (maxLongitude - minLongitude) * share;
        return new GeoBox(
                Math.max(-90, minLatitude - latitudes), Math.min(90, maxLatitude + latitudes),
                Math.max(-180, minLongitude - longitudes), Math.min(180, maxLongitude + longitudes));
    }
}
