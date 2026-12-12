#!/usr/bin/env python3
"""Author all six stage-4 woodland labs, extending the original integer-grid art.

The original landmark, house, villager and mystic PNGs are left untouched.
Python stdlib only; no filtering or image-model resizing is involved.
"""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
from make_woodland_starter import Canvas, RGB, ROOT, ART, observatory, validate_and_write

REVIEW = ROOT / "docs/design-concepts/2026-12-10/woodland-research"


def door(c, cx, y, height=10):
    c.rect(cx - 4, y, 9, height, "wood0")
    c.rect(cx - 3, y + 1, 7, height - 1, "wood1")
    c.rect(cx - 2, y + 2, 5, 3, "glass1")
    c.rect(cx, y + 1, 1, height - 1, "wood0")
    c.set(cx + 2, y + height - 3, "brass1")


def studio():
    c = Canvas(44, 46)
    c.stone_base(3, 41, 38, 5)
    c.poly([(4, 22), (21, 3), (39, 22), (39, 41), (4, 41)], "wall1", "wood0")
    c.rect(6, 24, 12, 16, "wall2")
    c.rect(34, 25, 4, 16, "wall0")
    for x in (5, 18, 32, 38):
        c.rect(x, 24, 1, 17, "wood1")
    c.roof([(0, 23), (8, 19), (21, 0), (25, 3), (35, 18), (43, 22),
            (43, 26), (34, 23), (21, 6), (10, 23), (0, 27)],
           [(1, 23), (8, 20), (21, 1)])
    # Five real stained-glass panes, confined to the framed studio window.
    c.poly([(12, 30), (12, 20), (21, 10), (31, 20), (31, 30)], "wood0", "ink")
    c.poly([(14, 21), (20, 14), (20, 22), (14, 27)], "glassBlue")
    c.poly([(22, 14), (29, 21), (22, 24)], "glassGold")
    c.poly([(14, 29), (14, 27), (20, 23), (20, 29)], "glassGreen")
    c.poly([(22, 25), (29, 22), (29, 29), (25, 29)], "glassPurple")
    c.rect(22, 27, 3, 3, "glassRed")
    c.line(21, 12, 21, 29, "wood1")
    c.line(14, 23, 29, 23, "wood1")
    c.rect(11, 31, 22, 1, "wood2")
    door(c, 23, 34, 10)
    c.window(34, 31, 4, 6, cross=False)
    # An easel reads as a tool, with non-emissive paint and no lettering.
    c.line(7, 31, 3, 43, "wood0")
    c.line(7, 31, 12, 43, "wood0")
    c.rect(3, 33, 10, 8, "wood2")
    c.rect(4, 34, 8, 6, "wall2")
    c.poly([(5, 38), (7, 35), (10, 38)], "moss2")
    c.rect(5, 38, 6, 1, "glass1")
    c.set(10, 35, "plum2")
    c.rect(2, 41, 12, 1, "wood3")
    return c


def archive():
    c = Canvas(46, 42)
    c.stone_base(3, 37, 40, 5)
    c.rect(5, 20, 36, 17, "wood0")
    c.rect(7, 21, 32, 16, "wall1")
    c.rect(15, 22, 16, 12, "wood0")
    c.rect(16, 23, 14, 10, "wood1")
    # Recessed rolls on shelves, no tiny text or decorative glyphs.
    for y in (24, 28):
        for x in (17, 21, 25):
            c.rect(x, y, 3, 2, "wall2")
            c.set(x + 2, y, "wood3")
        c.rect(16, y + 2, 14, 1, "wood2")
    for x in (7, 34):
        c.rect(x, 22, 5, 14, "stone1")
        c.rect(x, 23, 2, 12, "stone2")
        c.rect(x - 1, 21, 7, 2, "wall2")
        c.rect(x - 1, 35, 7, 2, "stone2")
    c.poly([(4, 18), (22, 4), (41, 18)], "wall1", "wood1")
    c.roof([(0, 18), (9, 14), (22, 3), (36, 14), (45, 18),
            (45, 22), (36, 20), (22, 9), (10, 20), (0, 22)],
           [(1, 18), (9, 15), (22, 4)])
    # A carved scroll crowns the low pediment; it is stone, not a sign.
    c.poly([(15, 0), (29, 0), (32, 3), (30, 6), (15, 6), (13, 3)], "wall2", "wood1")
    c.rect(17, 1, 11, 3, "wall1")
    c.rect(15, 2, 2, 2, "wood3")
    c.rect(28, 2, 2, 2, "wood3")
    c.set(15, 2, "wall2")
    c.set(29, 3, "wall2")
    door(c, 23, 31, 9)
    c.window(12, 26, 3, 7, cross=False)
    c.window(31, 26, 3, 7, cross=False)
    return c


def music_hall():
    c = Canvas(38, 60)
    c.stone_base(3, 55, 32, 5)
    c.rect(5, 31, 28, 24, "wood0")
    c.rect(7, 32, 24, 22, "wall1")
    c.rect(8, 33, 7, 20, "wall2")
    c.rect(29, 34, 2, 20, "wall0")
    # Open, narrow timber belfry: no clock or astronomical tower.
    c.rect(12, 10, 14, 17, "wood0")
    c.rect(14, 12, 10, 12, "glass0")
    c.rect(14, 12, 2, 12, "wood2")
    c.rect(23, 12, 1, 12, "wood2")
    c.roof([(8, 10), (18, 0), (20, 1), (29, 10), (29, 13),
            (19, 5), (8, 13)], [(9, 10), (18, 1)])
    c.rect(18, 13, 2, 3, "brass0")
    c.poly([(17, 16), (20, 16), (22, 21), (15, 21)], "brass1", "brass0")
    c.rect(14, 21, 10, 2, "brass1")
    c.set(19, 23, "wood2")
    c.roof([(0, 33), (8, 28), (18, 21), (29, 29), (37, 33),
            (37, 36), (29, 34), (18, 27), (8, 34), (0, 37)],
           [(1, 33), (8, 29), (18, 22)])
    # Five graduated organ pipes share a timber cabinet above the doorway.
    c.rect(8, 36, 22, 17, "wood0")
    for x, height in ((10, 8), (14, 12), (18, 15), (22, 12), (26, 8)):
        c.rect(x, 51 - height, 2, height, "brass0")
        c.rect(x, 51 - height, 1, height, "brass1")
        c.set(x + 1, 52 - height, "wood0")
    c.rect(8, 51, 22, 2, "wood2")
    door(c, 19, 50, 8)
    for x in (6, 30):
        c.rect(x, 44, 2, 5, "lamp")
    return c


def workshop():
    c = Canvas(48, 49)
    c.stone_base(3, 44, 42, 5)
    # A banded chimney gives the maker workshop its asymmetric silhouette.
    c.rect(37, 0, 5, 22, "stone0")
    c.rect(38, 1, 3, 19, "stone1")
    c.rect(36, 0, 7, 2, "stone2")
    for y in (7, 14):
        c.rect(37, y, 5, 1, "brass0")
    c.poly([(4, 23), (20, 9), (43, 23), (43, 44), (4, 44)], "wall1", "wood0")
    c.rect(6, 25, 12, 18, "wall2")
    c.rect(39, 25, 3, 18, "wall0")
    c.roof([(0, 22), (8, 19), (19, 6), (23, 8), (37, 19), (47, 22),
            (47, 26), (36, 24), (19, 12), (9, 24), (0, 26)],
           [(1, 22), (8, 20), (19, 7)])
    for x in (5, 19, 29, 42):
        c.rect(x, 26, 1, 18, "wood1")
    # Eight-tooth gear in the gable, kept unlit and separate from cyan glass.
    c.rect(21, 22, 7, 9, "brass0")
    c.rect(20, 24, 9, 5, "brass0")
    for x, y in ((23, 20), (23, 30), (18, 25), (28, 25),
                 (20, 22), (27, 22), (20, 29), (27, 29)):
        c.rect(x, y, 2, 2, "brass1")
    c.rect(22, 23, 5, 5, "brass1")
    c.rect(23, 24, 3, 3, "wood0")
    for x, w in ((8, 10), (31, 9)):
        c.rect(x, 33, w, 10, "wood0")
        c.rect(x + 1, 34, w - 2, 7, "glass0")
        c.rect(x + 1, 34, w - 3, 6, "tech")
        c.rect(x + w // 2, 34, 1, 7, "wood1")
        c.rect(x + 1, 38, w - 2, 1, "wood1")
        c.rect(x - 1, 43, w + 2, 1, "wood2")
    door(c, 24, 36, 11)
    c.rect(22, 38, 2, 2, "tech")
    return c


def crate(c, x, y, w=8, h=7):
    c.rect(x, y, w, h, "wood0")
    c.rect(x + 1, y + 1, w - 2, h - 2, "wood2")
    c.line(x + 1, y + h - 2, x + w - 2, y + 1, "wood3")
    c.rect(x, y, w, 1, "wood3")


def guildhall():
    c = Canvas(48, 40)
    c.stone_base(3, 35, 42, 5)
    c.rect(4, 15, 40, 20, "wood0")
    c.rect(6, 17, 36, 18, "wall1")
    c.rect(7, 18, 14, 15, "wall2")
    c.rect(38, 18, 4, 16, "wall0")
    c.roof([(0, 14), (11, 3), (19, 0), (31, 0), (37, 5), (47, 14),
            (46, 18), (35, 15), (12, 15), (1, 18)],
           [(1, 14), (11, 4), (19, 1), (30, 1)])
    c.rect(11, 17, 6, 5, "wood0")
    c.rect(12, 18, 4, 3, "lamp")
    c.rect(32, 17, 6, 5, "wood0")
    c.rect(33, 18, 4, 3, "lamp")
    door(c, 24, 26, 12)
    # A physical shop awning, never a flag, banner or written sign.
    c.poly([(2, 24), (6, 21), (42, 21), (46, 24), (46, 28), (2, 28)], "wall2", "wood0")
    for x in (8, 20, 32):
        c.poly([(x + 2, 22), (x + 6, 22), (x + 5, 27), (x, 27)], "plum1")
    c.rect(2, 28, 44, 1, "wood2")
    for x in (4, 42):
        c.rect(x, 29, 1, 8, "wood0")
        c.set(x, 29, "wood3")
    crate(c, 6, 30, 9, 7)
    crate(c, 34, 31, 8, 6)
    c.rect(9, 26, 5, 4, "wood0")
    c.rect(10, 26, 4, 3, "wall2")
    c.rect(11, 26, 1, 3, "wood2")
    c.rect(34, 27, 5, 4, "wood0")
    c.rect(35, 27, 4, 3, "wall1")
    c.rect(36, 27, 1, 3, "wood1")
    return c


# Review labels only. The source sprites contain no text.
FONT = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
}


def review_sheet(assets):
    board = Canvas(1360, 334)
    board.rect(0, 0, board.w, board.h, (24, 33, 37, 255))
    for index, (path, sprite, _) in enumerate(assets):
        x0 = 16 + index * 224
        for y in range(16, 296):
            for x in range(x0, x0 + 208):
                board.set(x, y, (36, 49, 50, 255) if (x // 12 + y // 12) % 2 else (31, 43, 45, 255))
        board.blit(sprite, x0 + (208 - sprite.w * 4) // 2, 280 - sprite.h * 4, 4)
        label = Path(path).stem.split("_")[1].upper()
        start = x0 + (208 - (len(label) * 12 - 2)) // 2
        for i, char in enumerate(label):
            for y, row in enumerate(FONT[char]):
                for x, bit in enumerate(row):
                    if bit == "1":
                        board.rect(start + i * 12 + x * 2, 308 + y * 2, 2, 2, "wall2")
    board.save(REVIEW / "research-4x.png")


def main():
    drawings = [("art", studio()), ("history", archive()), ("music", music_hall()),
                ("tech", workshop()), ("trade", guildhall()), ("mystic", observatory())]
    assets = [(f"buildings/building_{category}_4.png", image, (48, 64)) for category, image in drawings]
    # Re-render the existing observatory only if its pixel source still matches exactly.
    existing = ART / "buildings/building_mystic_4.png"
    if existing.exists():
        assert existing.read_bytes() == drawings[-1][1].png(), "Do not overwrite a revised observatory"
    report = validate_and_write(assets, review=REVIEW)
    review_sheet(assets)
    for item in report:
        print(f"PASS {item['file']} {item['size']} {item['colors']} colors")


if __name__ == "__main__":
    main()
