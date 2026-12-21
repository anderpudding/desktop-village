#!/usr/bin/env python3
"""Author the app icon: the first-stage village hall under a day sky (draft B of 2026-12-21).

Every pixel comes from a 46x46 grid: flat sky bands, two clouds, grass, and the shipped
landmark_base_neutral_1.png. The grid is enlarged 18 times without filtering and cut to the
824 px rounded square of the macOS icon grid. macOS tools then make the smaller sizes and
Resources/AppIcon.icns, which scripts/bundle.sh copies into the app.
Run from any directory: python3 scripts/art/make_app_icon.py
"""
from __future__ import annotations

from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validate_cozy_cottages import read  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
HALL = ROOT / "Resources/Art/meadow/cottage/landmarks/landmark_base_neutral_1.png"
ICNS = ROOT / "Resources/AppIcon.icns"
REVIEW = ROOT / "docs/design-concepts/2026-12-21/app-icon"

GRID, SCALE, SIZE = 46, 18, 1024
SHAPE = (100, 100, 923, 923)   # the 824 px icon on a 1024 px canvas
RADIUS = 185
GROUND = 40

SKY = [("7fbde3", 10), ("97cbea", 12), ("b4dcf1", 24)]
CLOUD = {"top": "f7fbff", "under": "dcebf5", "shade": "c4d9e8"}
GRASS = {"lit": "86b552", "top": "6a9b43", "body": "4f7a35", "flower": "f1d27a"}


def rgba(hex_: str, a: int = 255) -> tuple[int, int, int, int]:
    return (int(hex_[0:2], 16), int(hex_[2:4], 16), int(hex_[4:6], 16), a)


def native() -> list[list[tuple[int, int, int, int]]]:
    px = [[(0, 0, 0, 0)] * GRID for _ in range(GRID)]

    # Sky: flat bands, each joined to the next by one checkered row.
    y = 0
    for i, (color, rows) in enumerate(SKY):
        for yy in range(y, min(y + rows, GRID)):
            px[yy] = [rgba(color)] * GRID
        if i + 1 < len(SKY):
            for x in range(GRID):
                if (x + y + rows) % 2 == 0:
                    px[y + rows][x] = rgba(color)
        y += rows

    def cloud(x0: int, y0: int, w: int) -> None:
        for i in range(3, w - 3):
            px[y0][x0 + i] = rgba(CLOUD["top"])
        for i in range(1, w - 1):
            px[y0 + 1][x0 + i] = rgba(CLOUD["top"])
        for i in range(w):
            px[y0 + 2][x0 + i] = rgba(CLOUD["under"])
        for i in range(2, w - 1):
            px[y0 + 3][x0 + i] = rgba(CLOUD["shade"])

    cloud(4, 4, 11)
    cloud(30, 8, 9)

    for yy in range(GROUND, GRID):
        px[yy] = [rgba(GRASS["body"] if yy > GROUND + 1 else GRASS["top"])] * GRID
    for x in range(0, GRID, 3):
        px[GROUND][x] = rgba(GRASS["lit"])
    for x in (5, 17, 31, 40):
        px[GROUND - 1][x] = rgba(GRASS["flower"])

    # The hall stands on the grass, its bottom row on the first grass row.
    _, w, h, pixels = read(HALL)
    left, top = GRID // 2 - w // 2, GROUND + 1 - h
    for yy in range(h):
        for xx in range(w):
            p = pixels[yy * w + xx]
            if p[3]:
                px[top + yy][left + xx] = p
    return px


def inside(x: int, y: int) -> bool:
    x0, y0, x1, y1 = SHAPE
    if not (x0 <= x <= x1 and y0 <= y <= y1):
        return False
    cx = min(max(x, x0 + RADIUS), x1 - RADIUS)
    cy = min(max(y, y0 + RADIUS), y1 - RADIUS)
    return (x - cx) ** 2 + (y - cy) ** 2 <= RADIUS ** 2


def enlarge(px) -> list[bytes]:
    off = (SIZE - GRID * SCALE) // 2
    rows = []
    for y in range(SIZE):
        row = bytearray()
        gy = (y - off) // SCALE
        for x in range(SIZE):
            gx = (x - off) // SCALE
            if 0 <= gx < GRID and 0 <= gy < GRID and inside(x, y):
                row += bytes(px[gy][gx])
            else:
                row += b"\0\0\0\0"
        rows.append(bytes(row))
    return rows


def png(rows: list[bytes], w: int, h: int) -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    raw = b"".join(b"\0" + r for r in rows)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"sRGB", b"\0") + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main() -> None:
    px = native()
    REVIEW.mkdir(parents=True, exist_ok=True)
    (REVIEW / "app-icon-native.png").write_bytes(png([b"".join(bytes(p) for p in r) for r in px], GRID, GRID))
    big = REVIEW / "app-icon-1024.png"
    big.write_bytes(png(enlarge(px), SIZE, SIZE))

    with tempfile.TemporaryDirectory() as tmp:
        iconset = Path(tmp) / "AppIcon.iconset"
        iconset.mkdir()
        for points in (16, 32, 128, 256, 512):
            for factor in (1, 2):
                pixels = points * factor
                name = f"icon_{points}x{points}{'@2x' if factor == 2 else ''}.png"
                if pixels == SIZE:
                    shutil.copy(big, iconset / name)
                else:
                    subprocess.run(["sips", "-z", str(pixels), str(pixels), str(big), "--out", str(iconset / name)],
                                   check=True, stdout=subprocess.DEVNULL)
        subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(ICNS)], check=True)
    print(f"wrote {ICNS.relative_to(ROOT)} and {big.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
