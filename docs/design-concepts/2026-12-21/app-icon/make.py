import sys, os
from PIL import Image, ImageDraw
ART = sys.argv[1] + '/Resources/Art/meadow/cottage'
OUT = sys.argv[2]
N, S = 46, 18                     # native grid and pixel size: 828 px, cut to the 824 px icon shape
def hexc(h, a=255): h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)
def sprite(name): return Image.open(os.path.join(ART, name)).convert('RGBA')

def bands(img, colors, start, rows):
    """Flat sky bands, each joined to the next by one checkered row."""
    y = 0
    for i, c in enumerate(colors):
        h = rows[i]
        for yy in range(y, min(y + h, N)):
            for x in range(N): img.putpixel((x, yy), hexc(c))
        if i + 1 < len(colors) and y + h < N:
            for x in range(N):
                if (x + y + h) % 2 == 0: img.putpixel((x, y + h), hexc(c))
        y += h

def ground(img, top):
    for y in range(top, N):
        for x in range(N):
            img.putpixel((x, y), hexc('#4f7a35' if y > top + 1 else '#6a9b43'))
    for x in range(0, N, 3): img.putpixel((x, top), hexc('#86b552'))
    for x in (5, 17, 31, 40):                   # a few flowers
        img.putpixel((x, top - 1), hexc('#f1d27a')); img.putpixel((x, top), hexc('#6a9b43'))

def place(img, sp, cx, base):
    img.alpha_composite(sp, (cx - sp.width // 2, base - sp.height))

def stars(img, pts, c='#f4e7c3'):
    for x, y in pts: img.putpixel((x, y), hexc(c))

def moon(img, cx, cy):
    for y in range(-3, 4):
        for x in range(-3, 4):
            if x * x + y * y <= 10: img.putpixel((cx + x, cy + y), hexc('#f2dfa8'))
    for y in range(-3, 4):
        for x in range(-3, 4):
            if (x + 2) ** 2 + (y - 1) ** 2 <= 6 and x * x + y * y <= 10: img.putpixel((cx + x, cy + y), hexc('#2a3a63'))

def cloud(img, x, y, w):
    for i in range(w): img.putpixel((x + i, y + 2), hexc('#dcebf5'))
    for i in range(1, w - 1): img.putpixel((x + i, y + 1), hexc('#f7fbff'))
    for i in range(3, w - 3): img.putpixel((x + i, y), hexc('#f7fbff'))
    for i in range(2, w - 1): img.putpixel((x + i, y + 3), hexc('#c4d9e8'))

def paper(img, x, y):
    """A 5x7 sheet with a folded corner: the file the villagers pick up."""
    for yy in range(7):
        for xx in range(5): img.putpixel((x + xx, y + yy), hexc('#fbf6ea'))
    for yy in range(7): img.putpixel((x + 4, y + yy), hexc('#d9cdb4'))
    for xx in range(5): img.putpixel((x + xx, y + 6), hexc('#d9cdb4'))
    img.putpixel((x + 4, y), (0, 0, 0, 0)); img.putpixel((x + 3, y + 1), hexc('#d9cdb4')); img.putpixel((x + 3, y), hexc('#e8dcc2'))
    for yy in (2, 4): 
        for xx in range(1, 3): img.putpixel((x + xx, y + yy), hexc('#b9a98a'))

def night():
    img = Image.new('RGBA', (N, N))
    bands(img, ['#1b2645', '#22305a', '#2a3a63'], 0, [12, 14, 20])
    stars(img, [(4, 5), (11, 2), (19, 8), (8, 14), (35, 15), (41, 4), (27, 3)])
    moon(img, 36, 8)
    ground(img, 40)
    place(img, sprite('houses/house_5_tall.png'), 23, 41)
    return img

def day():
    img = Image.new('RGBA', (N, N))
    bands(img, ['#7fbde3', '#97cbea', '#b4dcf1'], 0, [10, 12, 24])
    cloud(img, 4, 4, 11); cloud(img, 30, 8, 9)
    ground(img, 40)
    place(img, sprite('landmarks/landmark_base_neutral_1.png'), 23, 41)
    return img

def dusk():
    img = Image.new('RGBA', (N, N))
    bands(img, ['#3e3b69', '#6c5180', '#b8707a', '#e7a173'], 0, [8, 9, 10, 19])
    stars(img, [(6, 3), (15, 6), (38, 2)])
    ground(img, 40)
    place(img, sprite('houses/house_4_tall.png'), 29, 41)
    paper(img, 6, 17)
    for x, y in ((8, 12), (8, 14), (7, 10)): img.putpixel((x, y), hexc('#f3d9b0', 150))   # it is falling
    return img

def finish(native, name):
    big = native.resize((N * S, N * S), Image.NEAREST)
    canvas = Image.new('RGBA', (1024, 1024))
    off = (1024 - N * S) // 2
    canvas.alpha_composite(big, (off, off))
    mask = Image.new('L', (1024, 1024)); d = ImageDraw.Draw(mask)
    d.rounded_rectangle((100, 100, 923, 923), radius=185, fill=255)   # macOS icon grid: 824 px, radius about 185
    icon = Image.new('RGBA', (1024, 1024)); icon.paste(canvas, (0, 0), mask)
    icon.save(os.path.join(OUT, name + '.png'))
    native.save(os.path.join(OUT, name + '-native.png'))
    return icon

icons = [('A-night-cottage', finish(night(), 'A-night-cottage')),
         ('B-day-hall', finish(day(), 'B-day-hall')),
         ('C-dusk-file', finish(dusk(), 'C-dusk-file'))]

# One sheet: each draft large, then at the sizes macOS shows (128, 64, 32, 16), on light and dark.
sizes = [128, 64, 32, 16]
row_h = 300
sheet = Image.new('RGBA', (3 * 640, 2 * row_h + 20 - 0), hexc('#ffffff'))
d = ImageDraw.Draw(sheet)
for i, (name, icon) in enumerate(icons):
    x0 = i * 640
    sheet.alpha_composite(icon.resize((256, 256), Image.LANCZOS), (x0 + 20, 22))
    for r, bg in enumerate(['#f2f2f2', '#262626']):
        d.rectangle((x0 + 296, 22 + r * 150, x0 + 620, 22 + r * 150 + 140), fill=bg)
        x = x0 + 306
        for s in sizes:
            sm = icon.resize((s, s), Image.LANCZOS)
            sheet.alpha_composite(sm, (x, 22 + r * 150 + (140 - s) // 2)); x += s + 14
    d.text((x0 + 20, 290), name, fill=(40, 40, 40, 255))
sheet.save(os.path.join(OUT, 'sheet.png'))
print('ok')
