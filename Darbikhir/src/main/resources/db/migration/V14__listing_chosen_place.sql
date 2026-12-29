-- True when the owner chose the place on the map; false for a position guessed from the city and district.
ALTER TABLE listings ADD COLUMN place_chosen BOOLEAN DEFAULT FALSE NOT NULL;
