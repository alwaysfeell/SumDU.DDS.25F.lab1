\pset pager off
SELECT id, title, version, location_count
FROM travel_plans
ORDER BY location_count DESC, id
LIMIT 1 \gset

\echo '=== plan' :id ', locations:' :location_count
SELECT jsonb_pretty(locations) AS locations FROM travel_plans WHERE id = :'id';
