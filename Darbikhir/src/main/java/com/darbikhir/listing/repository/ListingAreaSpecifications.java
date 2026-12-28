package com.darbikhir.listing.repository;

import com.darbikhir.common.geo.GeoBox;
import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.listing.entity.Listing;
import jakarta.persistence.criteria.CriteriaBuilder;
import jakarta.persistence.criteria.Expression;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import org.springframework.data.jpa.domain.Specification;

/** Geographic criteria, combined with {@link ListingSpecifications#visibleMatching}. Values are always bound. */
public final class ListingAreaSpecifications {

    private ListingAreaSpecifications() {
    }

    /** The box uses the index; the exact distance then removes its corners. */
    public static Specification<Listing> within(GeoPoint center, double radiusMeters) {
        return inside(center.boxAround(radiusMeters)).and((root, query, cb) ->
                cb.lessThanOrEqualTo(haversine(root, cb, center), haversineOf(radiusMeters)));
    }

    public static Specification<Listing> beyond(GeoPoint center, double radiusMeters) {
        return (root, query, cb) -> cb.greaterThan(haversine(root, cb, center), haversineOf(radiusMeters));
    }

    public static Specification<Listing> inside(GeoBox box) {
        return (root, query, cb) -> inBox(root, cb, box);
    }

    public static Specification<Listing> outside(GeoBox box) {
        return (root, query, cb) -> cb.not(inBox(root, cb, box));
    }

    /** Adds no condition: it only sorts, and the id breaks ties so that pages never repeat a listing. */
    public static Specification<Listing> closestFirst(GeoPoint anchor) {
        return (root, query, cb) -> {
            boolean counting = query.getResultType() == Long.class || query.getResultType() == long.class;
            if (!counting) {
                query.orderBy(cb.asc(haversine(root, cb, anchor)), cb.asc(root.get("id")));
            }
            return cb.conjunction();
        };
    }

    private static Predicate inBox(Root<Listing> root, CriteriaBuilder cb, GeoBox box) {
        return cb.and(
                cb.between(root.<Double>get("latitude"), box.minLatitude(), box.maxLatitude()),
                cb.between(root.<Double>get("longitude"), box.minLongitude(), box.maxLongitude()));
    }

    /**
     * The "a" of the haversine formula, which grows with the distance. Comparing it directly avoids asin,
     * which fails in PostgreSQL when a rounding error puts its argument just above 1.
     */
    private static Expression<Double> haversine(Root<Listing> root, CriteriaBuilder cb, GeoPoint point) {
        Expression<Double> latitude = radians(cb, root.get("latitude"));
        Expression<Double> longitude = radians(cb, root.get("longitude"));
        double pointLatitude = Math.toRadians(point.latitude());
        Expression<Double> latitudes = halfSine(cb, cb.diff(latitude, pointLatitude));
        Expression<Double> longitudes = halfSine(cb, cb.diff(longitude, Math.toRadians(point.longitude())));
        return cb.sum(
                cb.prod(latitudes, latitudes),
                cb.prod(
                        cb.prod(cb.function("cos", Double.class, latitude), Math.cos(pointLatitude)),
                        cb.prod(longitudes, longitudes)));
    }

    private static double haversineOf(double meters) {
        double sine = Math.sin(meters / (2 * GeoPoint.EARTH_RADIUS_METERS));
        return sine * sine;
    }

    private static Expression<Double> radians(CriteriaBuilder cb, Expression<Double> degrees) {
        return cb.prod(degrees, Math.PI / 180);
    }

    private static Expression<Double> halfSine(CriteriaBuilder cb, Expression<Double> angle) {
        return cb.function("sin", Double.class, cb.prod(angle, 0.5));
    }
}
