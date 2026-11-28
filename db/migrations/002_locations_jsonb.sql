SET TIME ZONE 'UTC';

CREATE OR REPLACE FUNCTION locations_valid(doc JSONB)
RETURNS BOOLEAN AS $$
    SELECT CASE
        WHEN jsonb_typeof(doc) <> 'array' THEN FALSE
        WHEN jsonb_path_exists(doc, '$[*] ? (
                 @.type() != "object"
              || !exists(@.id) || @.id.type() != "string"
              || !exists(@.name) || @.name.type() != "string" || @.name like_regex "^\\s*$"
              || !exists(@.visit_order) || @.visit_order.type() != "number" || @.visit_order < 1
              || !exists(@.version) || @.version.type() != "number" || @.version < 1
              || @.latitude < -90 || @.latitude > 90
              || @.longitude < -180 || @.longitude > 180
              || @.budget < 0
             )') THEN FALSE
        ELSE (
            SELECT count(*) = count(DISTINCT e -> 'id')
               AND count(*) = count(DISTINCT e -> 'visit_order')
            FROM jsonb_array_elements(doc) AS e
        )
    END
$$ LANGUAGE sql IMMUTABLE;

DROP TRIGGER update_travel_plans_updated_at ON travel_plans;

ALTER TABLE travel_plans
    ADD COLUMN locations JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN location_count INTEGER GENERATED ALWAYS AS (jsonb_array_length(locations)) STORED;

UPDATE travel_plans p
SET locations = l.doc
FROM (
    SELECT travel_plan_id,
           jsonb_agg(
               jsonb_build_object(
                   'id', id,
                   'name', name,
                   'address', address,
                   'latitude', latitude,
                   'longitude', longitude,
                   'visit_order', visit_order,
                   'arrival_date', arrival_date,
                   'departure_date', departure_date,
                   'budget', budget,
                   'notes', notes,
                   'version', version,
                   'created_at', created_at,
                   'updated_at', updated_at
               )
               ORDER BY visit_order
           ) AS doc
    FROM locations
    GROUP BY travel_plan_id
) l
WHERE l.travel_plan_id = p.id;

ALTER TABLE travel_plans
    ADD CONSTRAINT check_locations CHECK (locations_valid(locations));

CREATE INDEX idx_travel_plans_location_ids
    ON travel_plans USING GIN (jsonb_path_query_array(locations, '$[*].id') jsonb_path_ops);

CREATE TRIGGER update_travel_plans_updated_at
    BEFORE UPDATE ON travel_plans
    FOR EACH ROW
    WHEN (OLD.version IS DISTINCT FROM NEW.version)
    EXECUTE FUNCTION update_updated_at_column();

DROP TABLE locations;
DROP FUNCTION assign_location_order();
