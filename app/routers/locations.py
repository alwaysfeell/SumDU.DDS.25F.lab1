from datetime import datetime, timezone
from decimal import Decimal
from uuid import UUID

from fastapi import APIRouter, Response
from psycopg.types.json import Jsonb

from app.errors import not_found, version_conflict
from app.schemas import LocationCreate, LocationUpdate
from app.shards import new_location_id, shard_key, shards

router = APIRouter(tags=["Locations"])

LOCATION_FIELDS = (
    "name", "address", "latitude", "longitude", "visit_order",
    "arrival_date", "departure_date", "budget", "notes", "version", "created_at", "updated_at",
)
COORDINATES = ("latitude", "longitude")


def location_view(plan_id, location: dict) -> dict:
    return {
        "id": location["id"],
        "travel_plan_id": str(plan_id),
        **{field: location.get(field) for field in LOCATION_FIELDS},
    }


def _to_document(data: dict) -> dict:
    doc = {}
    for key, value in data.items():
        if value is None:
            doc[key] = None
        elif key in COORDINATES:
            doc[key] = round(value, 6)
        elif isinstance(value, Decimal):
            doc[key] = float(value)
        elif isinstance(value, datetime):
            if value.tzinfo is None:
                value = value.replace(tzinfo=timezone.utc)
            doc[key] = value.astimezone(timezone.utc).isoformat()
        else:
            doc[key] = value
    return doc


def _lock_plan(conn, plan_id: UUID):
    return conn.execute(
        "SELECT id, locations, now() AS ts FROM travel_plans WHERE id = %s FOR UPDATE",
        (plan_id,),
    ).fetchone()


def _lock_plan_by_location(conn, location_id: UUID):
    return conn.execute(
        "SELECT id, locations, now() AS ts FROM travel_plans "
        "WHERE jsonb_path_query_array(locations, '$[*].id') @> %s FOR UPDATE",
        (Jsonb([str(location_id)]),),
    ).fetchone()


def _timestamp(plan: dict) -> str:
    return plan["ts"].astimezone(timezone.utc).isoformat()


def _save(conn, plan_id, locations: list[dict]) -> None:
    locations.sort(key=lambda loc: loc["visit_order"])
    conn.execute(
        "UPDATE travel_plans SET locations = %s WHERE id = %s",
        (Jsonb(locations), plan_id),
    )


@router.post("/api/travel-plans/{plan_id}/locations", status_code=201)
def add_location(plan_id: UUID, body: LocationCreate):
    fields = _to_document(body.model_dump())

    def work(conn):
        plan = _lock_plan(conn, plan_id)
        if plan is None:
            raise not_found("Travel plan")

        locations = plan["locations"]
        now = _timestamp(plan)
        location = {
            "id": str(new_location_id(plan_id)),
            **fields,
            "visit_order": max((loc["visit_order"] for loc in locations), default=0) + 1,
            "version": 1,
            "created_at": now,
            "updated_at": now,
        }
        locations.append(location)
        _save(conn, plan_id, locations)
        return location

    return location_view(plan_id, shards.run(shard_key(plan_id), work))


@router.put("/api/locations/{location_id}")
def update_location(location_id: UUID, body: LocationUpdate):
    changes = _to_document(body.model_dump(exclude_unset=True, exclude={"version"}))

    def work(conn):
        plan = _lock_plan_by_location(conn, location_id)
        if plan is None:
            raise not_found("Location")

        locations = plan["locations"]
        location = next(loc for loc in locations if loc["id"] == str(location_id))
        if location["version"] != body.version:
            raise version_conflict("location", location["version"])

        now = _timestamp(plan)
        old_order = location["visit_order"]
        new_order = changes.get("visit_order", old_order)
        if new_order != old_order:
            occupant = next((loc for loc in locations if loc["visit_order"] == new_order), None)
            if occupant is not None:
                occupant.update(visit_order=old_order, version=occupant["version"] + 1, updated_at=now)

        location.update(changes, version=location["version"] + 1, updated_at=now)
        _save(conn, plan["id"], locations)
        return plan["id"], location

    plan_id, location = shards.run(shard_key(location_id), work)
    return location_view(plan_id, location)


@router.delete("/api/locations/{location_id}", status_code=204)
def delete_location(location_id: UUID):
    def work(conn):
        plan = _lock_plan_by_location(conn, location_id)
        if plan is None:
            return False
        remaining = [loc for loc in plan["locations"] if loc["id"] != str(location_id)]
        _save(conn, plan["id"], remaining)
        return True

    if not shards.run(shard_key(location_id), work):
        raise not_found("Location")
    return Response(status_code=204)
