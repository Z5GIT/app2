#!/usr/bin/env python3
"""Builds `assets/world/world.json` from Natural Earth 1:110m data.

The UI needs two things from the map data:

* a coarse land mask, used to paint the dotted world map background;
* the outline of every country, used to highlight the country that the
  current public IP belongs to.

Both are produced here once so the app never parses GeoJSON at runtime.
Source files are downloaded on demand and are not committed.
"""

from __future__ import annotations

import base64
import hashlib
import json
import math
import os
import subprocess
import sys

GRID_W = 360
GRID_H = 180
SCALE = 10  # 0.1 degree resolution is roughly 11 km at the equator

# Pinned to one commit so the generated map is identical in every release.
NE_COMMIT = "ca96624a56bd078437bca8184e78163e5039ad19"
LAND_URL = f"https://raw.githubusercontent.com/nvkelso/natural-earth-vector/{NE_COMMIT}/geojson/ne_110m_land.geojson"
COUNTRIES_URL = f"https://raw.githubusercontent.com/nvkelso/natural-earth-vector/{NE_COMMIT}/geojson/ne_110m_admin_0_countries.geojson"
SOURCE_HASHES = {
    "ne_110m_land.geojson": "9e0729ee253ca7d7a5c4ae9395fb1902264c5377c52e224d13dd85010e2835d9",
    "ne_110m_admin_0_countries.geojson": "6866c877d39cba9c357620878839b336d569f8c662d3cfab4cb1dbe2d39c977f",
}

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.join(ROOT, ".cache")
OUT = os.path.join(ROOT, "assets", "world", "world.json")


def fetch(url: str, name: str) -> dict:
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, name)
    want = SOURCE_HASHES.get(name)
    if (
        not os.path.exists(path)
        or os.path.getsize(path) < 1024
        or (want and sha256(path) != want)
    ):
        subprocess.run(["curl", "-fsSL", "--retry", "3", "-o", path, url], check=True)
        if want and sha256(path) != want:
            raise SystemExit(f"checksum mismatch for {name}")
    with open(path, "r", encoding="utf-8") as handle:
        return json.load(handle)


def sha256(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def rings_of(geometry: dict) -> list[list[list[float]]]:
    if not geometry:
        return []
    kind = geometry.get("type")
    coords = geometry.get("coordinates") or []
    if kind == "Polygon":
        return [coords[0]] if coords else []
    if kind == "MultiPolygon":
        return [polygon[0] for polygon in coords if polygon]
    return []


def build_mask(land: dict) -> bytes:
    """Even-odd scanline fill of every land ring on a GRID_W x GRID_H grid."""
    mask = [bytearray((GRID_W + 7) // 8) for _ in range(GRID_H)]

    edges: list[tuple[float, float, float, float]] = []
    for feature in land["features"]:
        for ring in rings_of(feature["geometry"]):
            for index in range(len(ring) - 1):
                x1, y1 = ring[index][0], ring[index][1]
                x2, y2 = ring[index + 1][0], ring[index + 1][1]
                if y1 == y2:
                    continue
                edges.append((x1, y1, x2, y2))

    cell = 180.0 / GRID_H
    for row in range(GRID_H):
        lat = 90.0 - (row + 0.5) * cell
        crossings: list[float] = []
        for x1, y1, x2, y2 in edges:
            if (y1 > lat) != (y2 > lat):
                t = (lat - y1) / (y2 - y1)
                crossings.append(x1 + t * (x2 - x1))
        if not crossings:
            continue
        crossings.sort()
        line = mask[row]
        for index in range(0, len(crossings) - 1, 2):
            lon_start = crossings[index]
            lon_end = crossings[index + 1]
            col_start = max(0, int(math.floor((lon_start + 180.0) / 360.0 * GRID_W)))
            col_end = min(GRID_W - 1, int(math.ceil((lon_end + 180.0) / 360.0 * GRID_W)))
            for col in range(col_start, col_end + 1):
                line[col >> 3] |= 1 << (col & 7)

    return b"".join(bytes(row) for row in mask)


def quantize(ring: list[list[float]]) -> list[int]:
    flat: list[int] = []
    last: tuple[int, int] | None = None
    for point in ring:
        qx = int(round(point[0] * SCALE))
        qy = int(round(point[1] * SCALE))
        if last == (qx, qy):
            continue
        last = (qx, qy)
        flat.extend((qx, qy))
    if len(flat) >= 6 and (flat[0], flat[1]) != (flat[-2], flat[-1]):
        flat.extend((flat[0], flat[1]))
    return flat


def ring_area(ring: list[int]) -> float:
    total = 0.0
    for index in range(0, len(ring) - 3, 2):
        total += ring[index] * ring[index + 3] - ring[index + 2] * ring[index + 1]
    return abs(total) / 2.0


def centroid(ring: list[int]) -> tuple[float, float]:
    area = 0.0
    cx = 0.0
    cy = 0.0
    for index in range(0, len(ring) - 3, 2):
        x1, y1 = ring[index], ring[index + 1]
        x2, y2 = ring[index + 2], ring[index + 3]
        cross = x1 * y2 - x2 * y1
        area += cross
        cx += (x1 + x2) * cross
        cy += (y1 + y2) * cross
    if abs(area) < 1e-6:
        xs = ring[0::2]
        ys = ring[1::2]
        return sum(xs) / len(xs), sum(ys) / len(ys)
    area *= 0.5
    return cx / (6 * area), cy / (6 * area)


def build_countries(countries: dict) -> dict:
    result: dict[str, dict] = {}
    for feature in countries["features"]:
        props = feature["properties"]
        code = (props.get("ISO_A2_EH") or props.get("ISO_A2") or "").upper()
        if not code or code == "-99":
            continue
        rings = [quantize(ring) for ring in rings_of(feature["geometry"])]
        rings = [ring for ring in rings if len(ring) >= 8]
        if not rings:
            continue
        main = max(rings, key=ring_area)
        cx, cy = centroid(main)
        xs = [value for ring in rings for value in ring[0::2]]
        ys = [value for ring in rings for value in ring[1::2]]
        entry = {
            "r": rings,
            "c": [round(cx), round(cy)],
            "b": [min(xs), min(ys), max(xs), max(ys)],
        }
        existing = result.get(code)
        if existing:
            existing["r"].extend(rings)
            existing["b"] = [
                min(existing["b"][0], entry["b"][0]),
                min(existing["b"][1], entry["b"][1]),
                max(existing["b"][2], entry["b"][2]),
                max(existing["b"][3], entry["b"][3]),
            ]
        else:
            result[code] = entry
    return result


def main() -> int:
    land = fetch(LAND_URL, "ne_110m_land.geojson")
    countries = fetch(COUNTRIES_URL, "ne_110m_admin_0_countries.geojson")
    mask = build_mask(land)
    payload = {
        "grid": [GRID_W, GRID_H],
        "scale": SCALE,
        "mask": base64.b64encode(mask).decode("ascii"),
        "countries": build_countries(countries),
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, separators=(",", ":"), sort_keys=True)
    size = os.path.getsize(OUT)
    print(f"wrote {OUT} ({size / 1024:.1f} KiB, {len(payload['countries'])} countries)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
