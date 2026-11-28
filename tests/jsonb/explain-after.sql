\pset pager off
VACUUM (FULL, ANALYZE) travel_plans;
SELECT id AS plan_id,
       jsonb_build_array(locations -> 0 -> 'id')::text AS location_ids
FROM travel_plans
ORDER BY location_count DESC, id
LIMIT 1 \gset

\echo '=== GET /api/travel-plans/{id}: one query ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, title, description, start_date, end_date, budget, currency, is_public, version,
       created_at, updated_at, locations
FROM travel_plans WHERE id = :'plan_id';

\echo '=== PUT/DELETE /api/locations/{id}: plan lookup by location id ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, locations FROM travel_plans
WHERE jsonb_path_query_array(locations, '$[*].id') @> :'location_ids'::jsonb;

\echo '=== the same lookup when the planner is forced to use the GIN index ==='
SET enable_seqscan = off;
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, locations FROM travel_plans
WHERE jsonb_path_query_array(locations, '$[*].id') @> :'location_ids'::jsonb;
RESET enable_seqscan;

\echo '=== GET /api/travel-plans: one shard ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, title, description, start_date, end_date, budget, currency, is_public, version,
       created_at, updated_at, location_count
FROM travel_plans;

\echo '=== table and index sizes ==='
SELECT relname AS relation,
       pg_size_pretty(pg_relation_size(oid)) AS data_size,
       pg_size_pretty(pg_indexes_size(oid)) AS indexes_size,
       pg_size_pretty(pg_total_relation_size(oid)) AS total_size
FROM pg_class
WHERE relname = 'travel_plans';

SELECT pg_size_pretty(pg_relation_size('idx_travel_plans_location_ids')) AS gin_index;
