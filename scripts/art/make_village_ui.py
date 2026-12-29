#!/usr/bin/env python3
"""The pixel art of the app's windows: paper, wood, book cover, field signs and state marks.

Writes Resources/Art/ui/*.png with the standard library only; running it again gives the same bytes.
One picture pixel is 2 pt on screen. See docs/art-format.md.
"""
from pathlib import Path
import struct
import sys
import zlib

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Resources/Art/ui"
sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_cozy_cottages import FIELDS, Sprite, sign  # noqa: E402

CLEAR = (0, 0, 0, 0)
THEMES = {
    #         paper     edge      cover     light     dark      mark
    "light": ("ece5d6", "b8a17c", "8f4e3d", "d79a67", "553c32", "744124"),
    "dark": ("302c28", "6e5945", "563a35", "a97c54", "171b22", "f2c14e"),
}
FOLD = {
    "light": "b8a17c c5b99f d8cbb2 ece5d6 d8cbb2 b8a17c 8d7053 7a4b2a".split(),
    "dark": "6e5945 554737 413a31 302c28 302c28 29231e 201e1c 171b22".split(),
}
WOOD = "7a4b2a"
# o: the mark's colour, w: paper
MARKS = {
    "ready": ".......... ......oo.. .....ooo.. ..o.ooo... .ooooo.... ..ooo..... ...o...... .......... .......... ..........",
    "pause": ".......... ..oo..oo.. ..oo..oo.. ..oo..oo.. ..oo..oo.. ..oo..oo.. ..oo..oo.. .......... .......... ..........",
    "warning": "....oo.... ...oooo... ...owwo... ..oowwoo.. ..oowwoo.. .oooooooo. .ooowwooo. oooooooooo .......... ..........",
}


def rgba(color):
    return tuple(bytes.fromhex(color)) + (255,)


def write(name, width, height, pixels):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    raw = b"".join(b"\0" + bytes(sum(pixels[y * width:(y + 1) * width], ())) for y in range(height))
    (OUT / f"{name}.png").write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"sRGB", b"\0") + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def frame_color(kind, x, y, paper, edge, cover, light, dark):
    """32x32: corners of 12 px that stay as they are, around 8 px that repeat."""
    if kind == "page":
        if y == 31:
            return dark
        if y >= 28:
            return edge if y % 2 == 0 else paper
        if x == 31:
            return edge
        return light if x == 0 or y == 0 else paper
    if kind == "cover":
        if min(x, y, 31 - x, 31 - y) < 1:
            return dark
        if x < 2 or y < 2:
            return light
        return dark if x > 29 or y > 29 else cover
    # wood, with a stitched line along the rows
    if y in (5, 8, 24) and x % 8 in (4, 5, 6) and x < 28:   # not across the right edge
        return light
    d = min(x, y, 31 - x, 31 - y)
    if d < 2:
        return dark
    if d < 4:
        return light if x < 4 or y < 4 else dark
    if d < 6:
        return cover
    return light if d == 6 else WOOD


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for theme, (paper, edge, cover, light, dark, mark) in THEMES.items():
        for kind in ("page", "wood", "cover"):
            write(f"{kind}-{theme}", 32, 32, [
                CLEAR if (x < 2 or x > 29) and (y < 2 or y > 29)
                else rgba(frame_color(kind, x, y, paper, edge, cover, light, dark))
                for y in range(32) for x in range(32)])
        write(f"fold-{theme}", 16, 8, [rgba(FOLD[theme][min(x, 15 - x)]) for _ in range(8) for x in range(16)])
        write(f"edge-{theme}", 8, 4, [rgba(paper if y == 0 else edge if y < 3 else dark) for y in range(4) for _ in range(8)])
        colors = {"o": rgba(mark), "w": rgba(paper), ".": CLEAR}
        for name, rows in MARKS.items():
            write(f"state-{name}-{theme}", 10, 10, [colors[c] for c in rows.replace(" ", "")])
    for field in FIELDS:
        sprite = Sprite(9, 10)
        sign(sprite, 1, 0, field)   # the very sign on the field's research building
        (OUT / f"sign-{field}.png").write_bytes(sprite.c.png())
    print(f"{len(list(OUT.glob('*.png')))} pictures in {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
