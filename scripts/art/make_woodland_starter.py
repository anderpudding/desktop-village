#!/usr/bin/env python3
"""Author the C-style starter sprites on an integer pixel grid, using only stdlib.

No generated concept image is resized or filtered. Every exported pixel comes from
the shapes/pixel rows below. PNGs carry sRGB, binary alpha and exact Pal.lights keys.
Run from any directory: python3 scripts/art/make_woodland_starter.py
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "Resources/Art/meadow"
REVIEW = ROOT / "docs/design-concepts/2026-12-10/woodland-starter"
# Daytime albedo. Reserved emissive colors occur only in windows or magic glass.
PALETTE = {
    "ink": "302c38", "wood0": "4c3740", "wood1": "725040",
    "wood2": "a07350", "wood3": "c59965",
    "wall0": "aa8975", "wall1": "d4b38c", "wall2": "ead0a4",
    "stone0": "50555d", "stone1": "7b7d7d", "stone2": "aaa89b",
    "moss0": "344c40", "moss1": "536a46", "moss2": "809452",
    "moss3": "adb96b", "plum0": "504355", "plum1": "78586e",
    "plum2": "a3798a", "glass0": "436873", "glass1": "72999e",
    "glass2": "aec3b9", "brass0": "ae8254", "brass1": "d8b77b",
    "amber": "d99f52", "lamp": "ffd76a", "magic": "ff78f0",
    "skin0": "c68e68", "skin1": "efd0a0", "cloth0": "38564e",
    "cloth1": "5f8070", "pants": "695169",
    "glassRed": "ff6b6b", "glassGold": "ffd166", "glassGreen": "3fc79a",
    "glassBlue": "4cb4e8", "glassPurple": "b06fe0", "tech": "5ef2d6",
    "fire": "f29b38",
}
RGB = {k: tuple(bytes.fromhex(v)) + (255,) for k, v in PALETTE.items()}
assert len(set(RGB.values())) <= 40  # shared palette; each sprite still stays within 32


class Canvas:
    def __init__(self, w: int, h: int, color=None):
        self.w, self.h = w, h
        self.p = [RGB.get(color, (0, 0, 0, 0))] * (w * h)

    def set(self, x, y, color):
        if not (0 <= x < self.w and 0 <= y < self.h):
            raise ValueError(f"Out of bounds: {(x, y)} in {self.w}x{self.h}")
        self.p[y * self.w + x] = RGB[color] if isinstance(color, str) else color

    def rect(self, x, y, w, h, color):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, color)

    def line(self, x0, y0, x1, y1, color):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.set(x0, y0, color)
            if x0 == x1 and y0 == y1:
                break
            e = 2 * err
            if e >= dy:
                err += dy
                x0 += sx
            if e <= dx:
                err += dx
                y0 += sy

    def poly(self, pts, fill, edge=None):
        for y in range(min(p[1] for p in pts), max(p[1] for p in pts) + 1):
            for x in range(min(p[0] for p in pts), max(p[0] for p in pts) + 1):
                inside = False
                j = len(pts) - 1
                for i, (xi, yi) in enumerate(pts):
                    xj, yj = pts[j]
                    if (yi > y + .5) != (yj > y + .5):
                        if x + .5 < (xj - xi) * (y + .5 - yi) / (yj - yi) + xi:
                            inside = not inside
                    j = i
                if inside:
                    self.set(x, y, fill)
        if edge:
            for a, b in zip(pts, pts[1:] + pts[:1]):
                self.line(*a, *b, edge)

    def roof(self, pts, light_edge):
        self.poly(pts, "moss1", "ink")
        # Small intentional shingle/moss clusters, never random speckle.
        for y in range(3, self.h - 2):
            for x in range(2, self.w - 3):
                if self.p[y * self.w + x] != RGB["moss1"]:
                    continue
                if (y % 5 == 0 and (x + (y // 5) * 3) % 11 in (0, 1, 2)):
                    self.set(x, y, "moss2")
                elif (y % 5 == 4 and (x + (y // 5) * 3) % 11 in (3, 4)):
                    self.set(x, y, "moss0")
        for a, b in zip(light_edge, light_edge[1:]):
            self.line(*a, *b, "moss3")

    def window(self, x, y, w, h, cross=True, magic=False):
        self.rect(x, y, w, h, "wood0")
        self.rect(x + 1, y + 1, w - 2, h - 2, "amber")
        self.rect(x + 1, y + 1, max(1, w - 3), max(1, h - 3), "lamp")
        if cross and w >= 6:
            self.rect(x + w // 2, y + 1, 1, h - 2, "wood1")
            self.rect(x + 1, y + h // 2, w - 2, 1, "wood1")
        if magic:
            self.rect(x + 1, y + 1, w - 2, 1, "magic")
        self.rect(x - 1, y + h, w + 2, 1, "wood2")

    def stone_base(self, x, y, w, h):
        self.rect(x, y, w, h, "stone0")
        for yy in range(y, y + h - 1):
            for xx in range(x + 1, x + w - 1):
                if (yy - y) % 3 == 0:
                    self.set(xx, yy, "stone2")
                elif (xx + (yy - y) // 3 * 3) % 8:
                    self.set(xx, yy, "stone1")

    def blit(self, sprite, x, y, scale=1, tint=None):
        for yy in range(sprite.h):
            for xx in range(sprite.w):
                p = sprite.p[yy * sprite.w + xx]
                if p[3] == 0:
                    continue
                if tint:
                    p = tint(p)
                self.rect(x + xx * scale, y + yy * scale, scale, scale, p)

    def png(self):
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
        raw = b"".join(b"\0" + b"".join(bytes(p) for p in self.p[y * self.w:(y + 1) * self.w]) for y in range(self.h))
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0))
                + chunk(b"sRGB", b"\0") + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(self.png())


def landmark():
    c = Canvas(102, 104)
    # Lantern tower behind the main roof: dark supports and faceted blue glass.
    c.rect(40, 27, 22, 26, "ink")
    c.rect(42, 28, 18, 24, "wood1")
    c.rect(43, 31, 4, 20, "wall1")
    c.rect(55, 31, 3, 20, "wall0")
    c.line(43, 36, 58, 48, "wood0")
    c.rect(37, 15, 28, 16, "ink")
    c.rect(39, 16, 24, 12, "glass0")
    c.rect(40, 17, 7, 10, "glass1")
    c.rect(49, 17, 9, 10, "amber")
    c.rect(50, 19, 7, 8, "lamp")
    c.rect(58, 17, 3, 10, "glass1")
    for x in (38, 47, 58, 63):
        c.rect(x, 15, 1, 15, "wood2")
    c.rect(35, 28, 32, 4, "wood0")
    c.rect(36, 28, 30, 1, "wood3")
    for x in (37, 43, 59, 65):
        c.line(x, 32, x + (2 if x < 50 else -2), 35, "wood1")
    c.poly([(34, 14), (40, 7), (50, 3), (60, 7), (67, 14)], "glass0", "ink")
    c.poly([(37, 13), (42, 8), (49, 5), (47, 13)], "glass2")
    c.poly([(50, 5), (58, 8), (63, 13), (51, 13)], "glass1")
    c.line(50, 4, 49, 13, "wood2")
    c.line(41, 8, 38, 13, "brass0")
    c.rect(34, 14, 34, 2, "wood0")
    c.rect(35, 14, 32, 1, "brass1")
    c.rect(50, 0, 1, 4, "wood0")
    c.set(50, 0, "brass1")
    # Foundation and broad civic hall body.
    c.stone_base(9, 95, 84, 7)
    c.poly([(10, 69), (50, 40), (91, 69), (91, 96), (10, 96)], "wall1", "wood0")
    c.rect(12, 74, 17, 20, "wall2")
    c.rect(74, 74, 15, 20, "wall0")
    c.poly([(21, 70), (50, 46), (79, 70)], "wall2", "wood1")
    for x in (11, 29, 71, 89):
        c.rect(x, 71, 2, 25, "wood1")
        c.rect(x, 73, 1, 20, "wood2")
    c.rect(12, 92, 78, 2, "wood1")
    c.line(13, 76, 26, 88, "wood1")
    c.line(76, 88, 88, 77, "wood1")
    # Roof overhang: gently curved gables, moss-lit upper edge.
    c.roof([(0, 70), (13, 68), (25, 61), (38, 47), (50, 38),
            (64, 49), (77, 62), (90, 68), (101, 70), (100, 75),
            (88, 75), (75, 70), (62, 57), (50, 47), (38, 57),
            (25, 70), (12, 75), (1, 75)],
           [(1, 70), (13, 69), (25, 62), (38, 48), (50, 39)])
    c.line(2, 74, 13, 74, "wood2")
    c.line(90, 74, 100, 74, "wood0")
    # Broad amber tree-window, a civic motif rather than an observatory dome.
    c.poly([(36, 74), (36, 62), (41, 57), (50, 51), (59, 57), (64, 62), (64, 74)], "wood0", "ink")
    c.poly([(38, 73), (38, 63), (43, 58), (50, 54), (57, 58), (62, 63), (62, 73)], "amber")
    c.poly([(39, 71), (39, 63), (44, 59), (49, 56), (49, 71)], "lamp")
    c.rect(51, 61, 10, 11, "lamp")
    c.rect(49, 56, 2, 18, "wood1")
    c.line(50, 66, 42, 59, "wood1")
    c.line(50, 69, 59, 61, "wood1")
    c.line(50, 72, 43, 66, "wood1")
    # Small side windows and deep central doorway under a timber porch.
    c.window(17, 78, 9, 11)
    c.window(76, 78, 9, 11)
    c.rect(39, 85, 24, 16, "wood0")
    c.poly([(43, 99), (43, 87), (47, 83), (54, 83), (58, 87), (58, 99)], "wood2", "ink")
    c.rect(45, 88, 12, 11, "wood1")
    c.rect(46, 87, 10, 5, "lamp")
    c.rect(50, 86, 1, 14, "wood0")
    c.rect(45, 93, 12, 1, "wood0")
    c.set(49, 96, "brass1")
    c.set(52, 96, "brass1")
    c.roof([(29, 85), (40, 80), (50, 73), (61, 80), (72, 85),
            (71, 88), (61, 85), (50, 78), (40, 85), (30, 88)],
           [(30, 85), (40, 81), (50, 74)])
    for x in (34, 66):
        c.rect(x, 87, 2, 14, "wood0")
        c.rect(x, 88, 1, 11, "wood2")
    c.stone_base(35, 100, 32, 2)
    c.stone_base(32, 102, 38, 2)
    # Two lamps are semantic emissive pixels; no baked halos.
    for x in (30, 69):
        c.rect(x, 88, 3, 6, "wood0")
        c.rect(x + 1, 90, 1, 3, "lamp")
        c.set(x + 1, 87, "brass0")
    return c


def observatory():
    c = Canvas(48, 56)
    # Short octagonal observatory, contrasting the broad civic hall silhouette.
    c.stone_base(5, 50, 36, 6)
    c.poly([(7, 26), (15, 23), (32, 23), (39, 27), (39, 50), (7, 50)], "wood1", "ink")
    c.rect(9, 29, 8, 20, "wall1")
    c.rect(18, 28, 14, 21, "wall2")
    c.rect(33, 29, 4, 20, "wall0")
    for x in (8, 17, 32, 38):
        c.rect(x, 27, 1, 23, "wood0")
    c.rect(8, 47, 30, 2, "wood1")
    # Plum/copper dome, a few clean bands instead of a scaled painting.
    c.poly([(0, 24), (3, 16), (8, 10), (15, 6), (23, 5),
            (31, 8), (37, 14), (42, 23), (41, 26), (1, 26)], "plum1", "ink")
    c.poly([(3, 23), (6, 16), (11, 11), (17, 8), (22, 7), (19, 14), (17, 23)], "plum2")
    c.poly([(29, 10), (35, 15), (39, 23), (31, 23)], "plum0")
    c.line(22, 6, 18, 24, "brass0")
    c.line(29, 10, 30, 23, "brass0")
    c.rect(0, 24, 43, 3, "wood0")
    c.rect(1, 24, 41, 1, "brass1")
    c.rect(20, 0, 1, 5, "wood0")
    c.set(20, 0, "brass1")
    # Diagonal telescope protrudes from dome to the right.
    c.poly([(26, 12), (43, 3), (47, 6), (47, 9), (30, 18)], "brass0", "ink")
    c.line(28, 12, 43, 5, "brass1")
    c.line(43, 4, 46, 7, "wood0")
    c.line(44, 5, 47, 8, "glass0")
    c.line(45, 5, 47, 7, "glass2")
    # A single star pane indicates mystic research, not a second civic clock.
    c.window(10, 31, 6, 10, magic=True)
    c.window(33, 32, 4, 9, cross=False)
    c.rect(22, 32, 7, 11, "wood0")
    c.poly([(23, 36), (25, 34), (27, 36), (27, 40), (23, 40)], "lamp")
    c.set(25, 33, "magic")
    c.rect(21, 43, 10, 9, "wood0")
    c.rect(23, 44, 6, 8, "wood1")
    c.rect(24, 45, 4, 3, "glass1")
    c.set(27, 49, "brass1")
    # Modest moss eave and one climbing sprig ground the dome in the forest style.
    c.line(4, 28, 13, 28, "moss2")
    c.rect(4, 29, 6, 2, "moss1")
    c.rect(35, 46, 2, 4, "moss0")
    c.rect(33, 45, 3, 2, "moss1")
    c.set(34, 44, "moss2")
    c.stone_base(19, 53, 14, 3)
    return c


def house():
    c = Canvas(14, 22)
    c.rect(10, 0, 2, 7, "stone0")
    c.rect(9, 0, 4, 2, "stone1")
    c.rect(10, 0, 2, 1, "stone2")
    c.rect(1, 10, 12, 11, "wood0")
    c.rect(2, 11, 10, 9, "wall1")
    c.rect(2, 11, 4, 8, "wall2")
    c.rect(11, 12, 1, 8, "wall0")
    c.roof([(0, 10), (2, 9), (6, 3), (8, 4), (11, 8), (13, 10),
            (13, 12), (10, 11), (6, 6), (3, 11), (0, 12)],
           [(0, 10), (2, 9), (6, 3)])
    c.rect(1, 12, 1, 8, "wood1")
    c.rect(7, 12, 1, 8, "wood1")
    c.window(3, 13, 3, 4, cross=False)
    c.rect(9, 15, 3, 6, "wood0")
    c.rect(10, 16, 1, 4, "wood2")
    c.set(11, 18, "brass1")
    c.stone_base(1, 20, 12, 2)
    return c


def villager(frame):
    # Every row is exactly 5 pixels; both frames retain the same feet baseline.
    rows = [".HHH.", "HHSS.", ".HSeS", "..sP.", ".GGP.",
            "KgGS.", "Kgg..", ".p.p.", ".b.b."]
    if frame:
        rows[5:] = ["KgG.S", "Kgg..", ".p.p.", "b...b"]
    colors = {"H": "moss1", "S": "skin1", "s": "skin0", "e": "ink",
              "P": "plum2", "G": "cloth1", "g": "cloth0", "K": "wood2",
              "p": "pants", "b": "ink"}
    c = Canvas(5, 9)
    for y, row in enumerate(rows):
        assert len(row) == 5
        for x, char in enumerate(row):
            if char != ".":
                c.set(x, y, colors[char])
    return c


def preview(assets):
    """New review compositions from the authored pixel data; nearest integer copies."""
    hall, lab, home, person0, person1 = [a[1] for a in assets]
    board = Canvas(1000, 560)
    board.rect(0, 0, board.w, board.h, (24, 33, 37, 255))
    for x, y, w, h in [(20, 20, 444, 468), (480, 20, 220, 468), (716, 20, 124, 468), (856, 20, 124, 468)]:
        board.rect(x, y, w, h, (31, 43, 45, 255))
        for yy in range(y + 4, y + h - 4):
            for xx in range(x + 4, x + w - 4):
                if ((xx // 12) + (yy // 12)) % 2:
                    board.set(xx, yy, (36, 49, 50, 255))
    board.blit(hall, 38, 52, 4)
    board.blit(lab, 494, 244, 4)
    board.blit(home, 750, 380, 4)
    board.blit(person0, 878, 396, 8)
    board.blit(person1, 930, 396, 8)
    # A swatch rail uses the exact palette, separate from the transparent assets.
    step = min(30, (board.w - 48) // len(PALETTE))
    for i, color in enumerate(PALETTE):
        board.rect(24 + i * step, 516, step - 6, 16, color)
    board.save(REVIEW / "contact-sheet.png")
    # A deliberately small baseline layout shows true relative sizes at 1x/3x/4x.
    for scale in (1, 3, 4):
        scene = Canvas(268 * scale, 132 * scale)
        scene.rect(0, 0, scene.w, scene.h, (195, 173, 168, 255))
        scene.rect(0, 105 * scale, scene.w, 27 * scale, (86, 107, 76, 255))
        scene.rect(0, 123 * scale, scene.w, 9 * scale, (69, 68, 58, 255))
        for s, x in [(home, 8), (lab, 36), (hall, 96), (home, 224), (person0, 28), (person1, 207)]:
            scene.blit(s, x * scale, (123 - s.h) * scale, scale)
        scene.save(REVIEW / f"baseline-{scale}x.png")
    # GIF review only: source PNG frames remain 5x9, right-facing and unscaled.
    # Clear-before-pixel LZW keeps the code width fixed and the encoder auditable.
    gif_palette = [(0, 0, 0, 0)] + list(dict.fromkeys(RGB.values()))
    table_size = 1 << (len(gif_palette) - 1).bit_length()
    minimum = max(2, (table_size - 1).bit_length())
    packed = 0x80 | 0x70 | (minimum - 1)
    gif = bytearray(b"GIF89a" + struct.pack("<HHBBB", 40, 72, packed, 0, 0))
    gif.extend(b"".join(bytes(p[:3]) for p in gif_palette))
    gif.extend(b"\0\0\0" * (table_size - len(gif_palette)))
    gif.extend(b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00")
    for person in (person0, person1):
        frame = Canvas(40, 72)
        frame.blit(person, 0, 0, 8)
        gif.extend(b"\x21\xf9\x04" + struct.pack("<BHB", 9, 20, 0) + b"\0")
        gif.extend(b"\x2c" + struct.pack("<HHHHB", 0, 0, 40, 72, 0))
        clear, end = 1 << minimum, (1 << minimum) + 1
        codes = [v for pixel in frame.p for v in (clear, gif_palette.index(pixel))] + [end]
        acc, bits, encoded = 0, 0, bytearray()
        for code in codes:
            acc |= code << bits
            bits += minimum + 1
            while bits >= 8:
                encoded.append(acc & 255)
                acc >>= 8
                bits -= 8
        if bits:
            encoded.append(acc & 255)
        gif.append(minimum)
        for offset in range(0, len(encoded), 255):
            block = encoded[offset:offset + 255]
            gif.append(len(block))
            gif.extend(block)
        gif.append(0)
    gif.append(0x3b)
    (REVIEW / "villager-walk-8x.gif").write_bytes(gif)


def validate_and_write(assets, review=REVIEW):
    report = []
    reserved = {"ffd76a", "f29b38", "5ef2d6", "ff78f0", "fff1c8",
                "ff6b6b", "ffd166", "3fc79a", "4cb4e8", "b06fe0"}
    for name, c, maximum in assets:
        opaque = [(i % c.w, i // c.w) for i, p in enumerate(c.p) if p[3] == 255]
        bounds = [min(x for x, _ in opaque), min(y for _, y in opaque),
                  max(x for x, _ in opaque) + 1, max(y for _, y in opaque) + 1]
        assert c.w <= maximum[0] and c.h <= maximum[1], name
        assert bounds == [0, 0, c.w, c.h], (name, bounds)
        assert {p[3] for p in c.p} == {0, 255}, name
        colors = {p[:3] for p in c.p if p[3]}
        assert len(colors) <= 32, name
        assert all(p in RGB.values() for p in c.p if p[3]), name
        lights = {key: sum(p[:3] == tuple(bytes.fromhex(key)) and p[3] == 255 for p in c.p)
                  for key in reserved}
        path = ART / name
        c.save(path)
        # Independently decode the emitted PNG IDAT using stdlib and compare pixels.
        png = path.read_bytes()
        offset, idat, is_srgb, chunks = 8, b"", False, []
        while offset < len(png):
            length = struct.unpack(">I", png[offset:offset + 4])[0]
            kind = png[offset + 4:offset + 8]
            data = png[offset + 8:offset + 8 + length]
            crc = struct.unpack(">I", png[offset + 8 + length:offset + 12 + length])[0]
            assert zlib.crc32(kind + data) & 0xffffffff == crc
            if kind == b"IDAT":
                idat += data
            if kind == b"sRGB":
                is_srgb = True
            chunks.append(kind.decode())
            offset += length + 12
        raw = zlib.decompress(idat)
        assert is_srgb and len(raw) == (c.w * 4 + 1) * c.h
        for y in range(c.h):
            row = raw[y * (c.w * 4 + 1):(y + 1) * (c.w * 4 + 1)]
            assert row[0] == 0 and row[1:] == b"".join(bytes(p) for p in c.p[y * c.w:(y + 1) * c.w])
        report.append({"file": str(path.relative_to(ROOT)), "size": [c.w, c.h],
                       "maximum": maximum, "opaque_bounds": bounds, "alpha": [0, 255],
                       "colors": len(colors), "emissive_pixels": {k: v for k, v in lights.items() if v},
                       "origin": "bottom-center", "sRGB": is_srgb,
                       "png_round_trip": "pass", "sha256": hashlib.sha256(png).hexdigest()})
    review.mkdir(parents=True, exist_ok=True)
    (review / "validation.json").write_text(json.dumps(report, indent=2) + "\n")
    (review / "palette.json").write_text(json.dumps({k: "#" + v for k, v in PALETTE.items()}, indent=2) + "\n")
    return report


def main():
    assets = [
        ("landmarks/landmark_base_mystic_4.png", landmark(), (110, 112)),
        ("buildings/building_mystic_4.png", observatory(), (48, 64)),
        ("houses/house_0_tall.png", house(), (14, 24)),
        ("actors/villager_0_0.png", villager(0), (5, 9)),
        ("actors/villager_0_1.png", villager(1), (5, 9)),
    ]
    assert assets[0][1].w > 48 and assets[0][1].h > 64
    assert assets[3][1].p != assets[4][1].p
    report = validate_and_write(assets)
    preview(assets)
    for item in report:
        print(f"PASS {item['file']} {item['size']} {item['colors']} colors")


if __name__ == "__main__":
    main()
