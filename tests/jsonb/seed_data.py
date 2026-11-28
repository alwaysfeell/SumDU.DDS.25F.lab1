import json
import random
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

BASE = "http://127.0.0.1:4567"
CITIES = [
    ("Kyiv", 50.4501, 30.5234), ("Lviv", 49.8397, 24.0297), ("Odesa", 46.4825, 30.7233),
    ("Paris", 48.8566, 2.3522), ("Rome", 41.9028, 12.4964), ("Vienna", 48.2082, 16.3738),
    ("Prague", 50.0755, 14.4378), ("Krakow", 50.0647, 19.9450), ("Berlin", 52.5200, 13.4050),
    ("Barcelona", 41.3874, 2.1686), ("Lisbon", 38.7223, -9.1393), ("Budapest", 47.4979, 19.0402),
]


def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(BASE + path, data=data, method=method,
                                     headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            text = response.read()
            return response.status, json.loads(text) if text else None
    except urllib.error.HTTPError as exc:
        return exc.code, None


def seed_plan(index):
    rnd = random.Random(index)
    city = rnd.choice(CITIES)
    status, plan = call("POST", "/api/travel-plans", {
        "title": f"Seed trip {index}: {city[0]}",
        "description": rnd.choice([None, "Weekend trip", "Business trip", "Vacation"]),
        "start_date": "2026-06-01",
        "end_date": "2026-06-10",
        "budget": round(rnd.uniform(100, 5000), 2),
        "currency": rnd.choice(["USD", "EUR", "UAH"]),
        "is_public": rnd.random() < 0.3,
    })
    if status != 201:
        return 0, 1

    locations = []
    for number in range(rnd.randint(0, 6)):
        status, location = call("POST", f"/api/travel-plans/{plan['id']}/locations", {
            "name": f"{city[0]} place {number + 1}",
            "address": rnd.choice([None, f"Street {rnd.randint(1, 99)}"]),
            "latitude": round(city[1] + rnd.uniform(-0.05, 0.05), 6),
            "longitude": round(city[2] + rnd.uniform(-0.05, 0.05), 6),
            "arrival_date": f"2026-06-0{number + 1}T{rnd.randint(8, 12):02d}:00:00+03:00",
            "departure_date": f"2026-06-0{number + 1}T{rnd.randint(14, 20):02d}:00:00+03:00",
            "budget": round(rnd.uniform(0, 300), 2),
            "notes": rnd.choice([None, "Book tickets", "Try local food"]),
        })
        if status == 201:
            locations.append(location)

    if len(locations) >= 3 and rnd.random() < 0.5:
        last = locations[-1]
        call("PUT", f"/api/locations/{last['id']}", {"visit_order": 1, "version": last["version"]})
    if len(locations) >= 2 and rnd.random() < 0.3:
        call("DELETE", f"/api/locations/{locations[1]['id']}")
    if rnd.random() < 0.3:
        call("PUT", f"/api/travel-plans/{plan['id']}", {"title": plan["title"] + " (updated)", "version": 1})
    return len(locations), 0


def main():
    plans = int(sys.argv[1]) if len(sys.argv) > 1 else 3200
    started = time.perf_counter()
    with ThreadPoolExecutor(16) as pool:
        results = list(pool.map(seed_plan, range(plans)))
    locations = sum(r[0] for r in results)
    failed = sum(r[1] for r in results)
    print(f"Created {plans - failed} plans and {locations} locations, "
          f"failed {failed}, {time.perf_counter() - started:.1f} s")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
