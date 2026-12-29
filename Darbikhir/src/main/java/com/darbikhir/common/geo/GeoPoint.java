package com.darbikhir.common.geo;

import java.util.random.RandomGenerator;

/** A position in degrees. Distances use the haversine formula on a sphere. */
public record GeoPoint(double latitude, double longitude) {

    public static final double EARTH_RADIUS_METERS = 6_371_000;
    private static final double METERS_PER_DEGREE = Math.toRadians(1) * EARTH_RADIUS_METERS;

    public double distanceTo(GeoPoint other) {
        double latitudes = Math.sin(Math.toRadians(other.latitude - latitude) / 2);
        double longitudes = Math.sin(Math.toRadians(other.longitude - longitude) / 2);
        double a = latitudes * latitudes + Math.cos(Math.toRadians(latitude))
                * Math.cos(Math.toRadians(other.latitude)) * longitudes * longitudes;
        return 2 * EARTH_RADIUS_METERS * Math.asin(Math.min(1, Math.sqrt(a)));
    }

    /** The smallest box that contains the circle around this point. */
    public GeoBox boxAround(double radiusMeters) {
        double latitudes = radiusMeters / METERS_PER_DEGREE;
        double longitudes = latitudes / Math.max(0.01, Math.cos(Math.toRadians(latitude)));
        return new GeoBox(
                Math.max(-90, latitude - latitudes), Math.min(90, latitude + latitudes),
                Math.max(-180, longitude - longitudes), Math.min(180, longitude + longitudes));
    }

    /** Keeps three decimals, about 100 m: enough to go there, without showing the exact building. */
    public GeoPoint blurred() {
        return new GeoPoint(Math.round(latitude * 1_000) / 1_000.0, Math.round(longitude * 1_000) / 1_000.0);
    }

    /** A random point of the circle around this one, spread evenly. */
    public GeoPoint scattered(double radiusMeters, RandomGenerator random) {
        double distance = radiusMeters * Math.sqrt(random.nextDouble());
        double angle = 2 * Math.PI * random.nextDouble();
        return new GeoPoint(
                latitude + distance * Math.cos(angle) / METERS_PER_DEGREE,
                longitude + distance * Math.sin(angle) / METERS_PER_DEGREE / Math.cos(Math.toRadians(latitude)));
    }
}
