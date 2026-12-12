"""Material courses and shallow reveals on the authored masks, never silhouette edits."""
import hashlib
from make_woodland_starter import RGB


def mask_hash(c):
    return hashlib.sha256(bytes(p[3] for p in c.p)).hexdigest()


def finish(c, kind):
    before = list(c.p)
    def original(x, y):
        return before[y*c.w+x] if 0 <= x < c.w and 0 <= y < c.h else None
    protected = {RGB[k] for k in ['lamp', 'fire', 'tech', 'magic', 'glassRed', 'glassGold', 'glassGreen', 'glassBlue', 'glassPurple']}
    def paint(x, y, color):
        p = original(x, y)
        if p and p[3] and p not in protected:
            c.set(x, y, color)

    greens = {RGB[k] for k in ['moss0', 'moss1', 'moss2', 'moss3']}
    plums = {RGB[k] for k in ['plum0', 'plum1', 'plum2']}
    plaster = {RGB[k] for k in ['wall0', 'wall1', 'wall2']}
    wood = {RGB[k] for k in ['wood0', 'wood1', 'wood2', 'wood3']}
    stone = {RGB[k] for k in ['stone0', 'stone1', 'stone2']}
    glazing = {RGB['lamp'], RGB['amber']}
    roof = greens | plums | {RGB['glass0']}
    # Local surface coordinates follow the roof profile, not a screen-wide texture grid.
    tops = [next((y for y in range(c.h*2//3) if original(x, y) in roof), c.h) for x in range(c.w)]
    for y in range(1, c.h-1):
        for x in range(1, c.w-1):
            p = original(x, y)
            roof_face = kind != 'mystic' and y < c.h*2//3 and y >= tops[x]
            if roof_face and p in greens and original(x-1, y) in greens and original(x+1, y) in greens:
                v = y-tops[x]
                u = (x + (v//4)*3) % 8
                if v % 4 == 3 and u in (2, 3, 4): paint(x, y, 'moss0')
                elif v % 4 == 1 and u in (0, 1): paint(x, y, 'moss3')
                elif v % 4 in (1, 2) and u == 6: paint(x, y, 'moss0')
            elif roof_face and p in plums and original(x-1, y) in plums and original(x+1, y) in plums:
                v = y-tops[x]
                u = (x + (v//3)*2) % 7
                if v % 3 == 2 and u in (2, 3, 4): paint(x, y, 'plum0')
                elif v % 3 == 0 and u in (0, 1): paint(x, y, 'plum2')
            elif kind == 'house' and roof_face and p == RGB['glass0'] and original(x-1, y) == p and original(x+1, y) == p:
                if (y-tops[x]) % 3 == 1 and (x+y//3*2) % 7 in (1, 2): paint(x, y, 'glass1')
            elif p in plaster:
                # A few joined repairs, plus a shallow contact shadow under a beam/eave.
                if y % 8 == 4 and (x+(y//8)*5) % 17 in (2, 3, 4) and original(x+1, y) in plaster:
                    paint(x, y, 'wall0')
                elif y % 8 == 5 and (x+(y//8)*5) % 17 in (2, 3): paint(x, y, 'wall2')
                if original(x-1, y) in wood or original(x, y-1) in greens | plums | {RGB['wood0']}:
                    paint(x, y, 'wall0')
                if original(x, y-1) in wood and original(x, y-2) in glazing:
                    paint(x, y, 'wall0')
            elif p in {RGB['wood1'], RGB['wood2']}:
                # Long grain marks read as timber rather than isolated flecks.
                horizontal = all(original(xx, y) in wood for xx in (x-1, x+1))
                vertical = all(original(x, yy) in wood for yy in (y-1, y+1))
                if horizontal and y % 5 == 2 and (x+y//5*3) % 11 in (2, 3, 4): paint(x, y, 'wood3')
                elif vertical and x % 6 == 2 and y % 11 in (4, 5, 6): paint(x, y, 'wood0')
            elif p in stone:
                # Staggered joints, with a short lit shoulder on the next stone.
                if y % 4 in (1, 2) and (x+(y//4)*3) % 8 == 5 and original(x, y+1) in stone:
                    paint(x, y, 'stone0')
                elif y % 4 == 0 and (x+(y//4)*3) % 8 in (0, 1) and original(x+1, y) in stone:
                    paint(x, y, 'stone2')
            elif p == RGB['glass1'] and original(x, y+1) == p:
                if y > c.h//2 and y % 9 == 6: paint(x, y, 'wood2')
                elif (x+y) % 13 in (1, 2) and y % 7 < 3: paint(x, y, 'glass2')
            # One warm jamb/sill edge; the opening and its emissive pixels are immutable.
            if p == RGB['wood0'] and original(x+1, y) in glazing:
                paint(x, y, 'wood2')
            if p in wood and original(x, y-1) in glazing:
                paint(x, y, 'wood3')

    if kind in ['house', 'hall']:
        for y in range(c.h//2, c.h-4):
            for x in [2+(y-c.h//2)//2, c.w-4-(y-c.h//2)//2]:
                if original(x, y) in plaster: paint(x, y, 'wood2')
    assert bytes(p[3] for p in before) == bytes(p[3] for p in c.p)
    assert all(c.p[i] == p for i, p in enumerate(before) if p in protected)
    assert len({p for p in c.p if p[3]}) <= 32
    return c
