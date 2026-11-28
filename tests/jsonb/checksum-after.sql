SELECT count(DISTINCT p.id) AS plans,
       count(l.id) AS locations,
       md5(coalesce(string_agg(concat_ws('|',
           p.id, l.id, l.name, l.address, l.latitude, l.longitude, l.visit_order,
           extract(epoch FROM l.arrival_date), extract(epoch FROM l.departure_date),
           l.budget, l.notes, l.version,
           extract(epoch FROM l.created_at), extract(epoch FROM l.updated_at)
       ), ',' ORDER BY p.id, l.id), '')) AS locations_md5
FROM travel_plans p
LEFT JOIN LATERAL jsonb_to_recordset(p.locations) AS l(
    id UUID, name TEXT, address TEXT, latitude FLOAT8, longitude FLOAT8, visit_order INTEGER,
    arrival_date TIMESTAMPTZ, departure_date TIMESTAMPTZ, budget FLOAT8, notes TEXT,
    version INTEGER, created_at TIMESTAMPTZ, updated_at TIMESTAMPTZ
) ON TRUE
