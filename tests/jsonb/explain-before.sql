\pset pager off
VACUUM (FULL, ANALYZE) travel_plans, locations;
SELECT p.id AS plan_id, l.id AS location_id
FROM travel_plans p
JOIN locations l ON l.travel_plan_id = p.id
ORDER BY (SELECT count(*) FROM locations c WHERE c.travel_plan_id = p.id) DESC, p.id, l.visit_order
LIMIT 1 \gset

\echo '=== GET /api/travel-plans/{id}: query 1 of 2 (plan) ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, title, description, start_date, end_date, budget, currency, is_public, version,
       created_at, updated_at
FROM travel_plans WHERE id = :'plan_id';

\echo '=== GET /api/travel-plans/{id}: query 2 of 2 (locations) ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, travel_plan_id, name, address, latitude, longitude, visit_order,
       arrival_date, departure_date, budget, notes, version, created_at, updated_at
FROM locations WHERE travel_plan_id = :'plan_id' ORDER BY visit_order;

\echo '=== PUT/DELETE /api/locations/{id}: location lookup ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, travel_plan_id FROM locations WHERE id = :'location_id';

\echo '=== GET /api/travel-plans: one shard ==='
EXPLAIN (ANALYZE, BUFFERS, COSTS OFF)
SELECT id, title, description, start_date, end_date, budget, currency, is_public, version,
       created_at, updated_at,
       (SELECT COUNT(*) FROM locations l WHERE l.travel_plan_id = p.id) AS location_count
FROM travel_plans p;

\echo '=== table and index sizes ==='
SELECT relname AS relation,
       pg_size_pretty(pg_relation_size(oid)) AS data_size,
       pg_size_pretty(pg_indexes_size(oid)) AS indexes_size,
       pg_size_pretty(pg_total_relation_size(oid)) AS total_size
FROM pg_class
WHERE relname IN ('travel_plans', 'locations')
ORDER BY relname;

SELECT pg_size_pretty(pg_total_relation_size('travel_plans') + pg_total_relation_size('locations')) AS total;
