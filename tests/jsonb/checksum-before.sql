SELECT count(DISTINCT p.id) AS plans,
       count(l.id) AS locations,
       md5(coalesce(string_agg(concat_ws('|',
           p.id, l.id, l.name, l.address, l.latitude::float8, l.longitude::float8, l.visit_order,
           extract(epoch FROM l.arrival_date), extract(epoch FROM l.departure_date),
           l.budget::float8, l.notes, l.version,
           extract(epoch FROM l.created_at), extract(epoch FROM l.updated_at)
       ), ',' ORDER BY p.id, l.id), '')) AS locations_md5
FROM travel_plans p
LEFT JOIN locations l ON l.travel_plan_id = p.id
