-- Approximate position of a listing, taken from its city and district and never from its private address.
-- The three columns are empty when the city is not in geo/places.txt.
ALTER TABLE listings ADD COLUMN latitude DOUBLE PRECISION;
ALTER TABLE listings ADD COLUMN longitude DOUBLE PRECISION;
-- Place of geo/places.txt, for example "casablanca/maarif", or "casablanca" when the district is unknown.
ALTER TABLE listings ADD COLUMN zone_key VARCHAR(160);

ALTER TABLE listings ADD CONSTRAINT chk_listings_position CHECK (
    (latitude IS NULL AND longitude IS NULL AND zone_key IS NULL)
    OR (latitude IS NOT NULL AND longitude IS NOT NULL AND zone_key IS NOT NULL
        AND latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180));

-- The image postgres:16-alpine has no PostGIS: a box on this index first, then the exact distance.
CREATE INDEX idx_listings_position ON listings (status, latitude, longitude);
