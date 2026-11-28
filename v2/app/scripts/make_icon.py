#!/usr/bin/env python3
"""Generates the ZoomX launcher mark (assets/zoomx_mark.png).

The mark is drawn in pure Python (no Pillow) so the build works on a bare
runner: a dark rounded square with a white "Z" and a red accent band.
Usage: python3 scripts/make_icon.py [output.png]
"""
import math
import struct
import sys
import zlib

SIZE = 1024
SS = 2  # supersampling factor per axis

BG_INNER = (24, 26, 33)
BG_OUTER = (8, 9, 13)
WHITE = (246, 246, 248)
RED = (237, 32, 55)

TOP_BAR = [(300, 245), (830, 245), (830, 350), (200, 350)]
DIAGONAL = [(700, 350), (830, 350), (330, 665), (200, 665)]
BOTTOM_BAR = [(300, 665), (830, 665), (830, 770), (195, 770)]
ACCENT = [(830, 350), (830, 480), (575, 665), (445, 665)]


def inside_polygon(x, y, polygon):
    inside = False
    count = len(polygon)
    for i in range(count):
        x1, y1 = polygon[i]
        x2, y2 = polygon[(i + 1) % count]
        if (y1 > y) != (y2 > y):
            crossing = (x2 - x1) * (y - y1) / (y2 - y1) + x1
            if x < crossing:
                inside = not inside
    return inside


def inside_rounded_square(x, y, margin, radius):
    lo = margin
    hi = SIZE - margin
    if not (lo <= x <= hi and lo <= y <= hi):
        return False
    cx = min(max(x, lo + radius), hi - radius)
    cy = min(max(y, lo + radius), hi - radius)
    return math.hypot(x - cx, y - cy) <= radius


def background(x, y):
    dx = x - SIZE / 2
    dy = y - SIZE / 2
    t = min(1.0, math.hypot(dx, dy) / (SIZE * 0.62))
    return tuple(
        int(round(a + (b - a) * t)) for a, b in zip(BG_INNER, BG_OUTER)
    )


def shade(x, y):
    """Returns (r, g, b, a) for one sample point."""
    if inside_polygon(x, y, ACCENT):
        return RED + (255,)
    for polygon in (TOP_BAR, DIAGONAL, BOTTOM_BAR):
        if inside_polygon(x, y, polygon):
            return WHITE + (255,)
    if inside_rounded_square(x, y, 40, 210):
        return background(x, y) + (255,)
    return (0, 0, 0, 0)


def render():
    rows = []
    step = 1.0 / SS
    samples = SS * SS
    for py in range(SIZE):
        row = bytearray()
        for px in range(SIZE):
            r = g = b = a = 0
            for sy in range(SS):
                y = py + (sy + 0.5) * step
                for sx in range(SS):
                    x = px + (sx + 0.5) * step
                    sr, sg, sb, sa = shade(x, y)
                    r += sr * sa
                    g += sg * sa
                    b += sb * sa
                    a += sa
            if a == 0:
                row.extend((0, 0, 0, 0))
                continue
            row.extend(
                (
                    int(round(r / a)),
                    int(round(g / a)),
                    int(round(b / a)),
                    int(round(a / samples)),
                )
            )
        rows.append(bytes(row))
    return rows


def chunk(tag, payload):
    return (
        struct.pack(">I", len(payload))
        + tag
        + payload
        + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
    )


def write_png(path, rows):
    raw = b"".join(b"\x00" + row for row in rows)
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as handle:
        handle.write(data)


def main() -> int:
    path = sys.argv[1] if len(sys.argv) > 1 else "assets/zoomx_mark.png"
    write_png(path, render())
    print("wrote " + path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
