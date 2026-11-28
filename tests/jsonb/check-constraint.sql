\pset pager off
SELECT id FROM travel_plans ORDER BY location_count DESC, id LIMIT 1 \gset

\echo '=== duplicate visit_order ==='
UPDATE travel_plans
SET locations = '[{"id": "a", "name": "A", "visit_order": 1, "version": 1},
                  {"id": "b", "name": "B", "visit_order": 1, "version": 1}]'
WHERE id = :'id';

\echo '=== blank name and latitude out of range ==='
UPDATE travel_plans
SET locations = '[{"id": "a", "name": "  ", "visit_order": 1, "version": 1, "latitude": 95}]'
WHERE id = :'id';

\echo '=== not an array ==='
UPDATE travel_plans SET locations = '{"id": "a"}' WHERE id = :'id';

\echo '=== valid document is accepted (transaction is rolled back) ==='
BEGIN;
UPDATE travel_plans
SET locations = '[{"id": "a", "name": "A", "visit_order": 1, "version": 1}]'
WHERE id = :'id';
ROLLBACK;
