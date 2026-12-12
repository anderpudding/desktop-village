#!/usr/bin/env python3
"""Woodland revision: working spaces with asymmetric silhouettes, at native 1px.
Concept art is mood reference only; no resampling or extraction of its pixels.
"""
import json, sys
from pathlib import Path
sys.dont_write_bytecode = True
from make_woodland_starter import Canvas, RGB, ROOT
from make_woodland_growth import HALL_SIZES, CATEGORIES
SIZES = {
    "art": [(18,15),(24,21),(30,25),(36,31),(40,35),(44,38),(46,41),(48,44)],
    "history": [(18,14),(24,20),(30,25),(36,30),(40,34),(44,38),(46,42),(48,46)],
    "music": [(16,14),(22,20),(28,25),(34,30),(38,33),(42,36),(46,38),(48,40)],
    "tech": [(20,16),(26,22),(32,27),(38,32),(42,35),(44,38),(46,41),(48,44)],
    "trade": [(20,14),(26,18),(32,22),(38,26),(42,29),(44,32),(46,34),(48,36)],
    "mystic": [(18,18),(24,25),(30,32),(36,38),(40,43),(44,48),(46,52),(48,56)],
}

OUT = ROOT / 'Resources/Art/meadow/woodland-v2'
REVIEW = ROOT / 'docs/design-concepts/2026-12-10/woodland-v2'


def ellipse(c, x, y, rx, ry, color):
    for yy in range(max(0,y-ry), min(c.h,y+ry+1)):
        for xx in range(max(0,x-rx), min(c.w,x+rx+1)):
            if ((xx-x)/max(1,rx))**2+((yy-y)/max(1,ry))**2 <= 1:
                c.set(xx,yy,color)


def roof(c,x,y,w,rise,color='moss1'):
    # Unequal roof planes, slightly sagging eaves, warm light on the left ridge.
    pts=[(x,y+rise),(x+w//3,y),(x+w-4,y+3),(x+w-1,y+rise+3),
         (x+w-5,y+rise+2),(x+w//3,y+4),(x+1,y+rise+2)]
    c.poly(pts,color,'wood0')
    c.line(x+1,y+rise,x+w//3,y+1,'moss3' if color=='moss1' else 'plum2')
    for xx in range(x+3,x+w-4,5):
        c.line(xx,y+rise,xx+2,y+rise-2,'moss2' if color=='moss1' else 'plum0')


def glass(c,x,y,w,h):
    c.rect(x,y,w,h,'wood0')
    c.rect(x+1,y+1,w-2,h-2,'glass1')
    c.line(x+1,y+h-3,x+w-3,y+1,'glass2')
    for xx in range(x+4,x+w-1,5): c.rect(xx,y+1,1,h-2,'wood2')
    c.rect(x+1,y+h-2,w-2,1,'lamp')


def lodge(c,x,y,w,h):
    c.rect(x,y,w,h,'wood0')
    c.rect(x+1,y+1,w-4,h-2,'wall1')
    c.rect(x+1,y+1,max(1,w//3),h-2,'wall2')
    c.rect(x+w-3,y+1,2,h-2,'wood1')
    c.rect(x+1,y+h-3,w-2,1,'wood2')
    for xx in (x+2,x+w-5): c.rect(xx,y+1,1,h-2,'wood1')


def entry(c,cx,bottom):
    c.rect(cx-2,bottom-7,5,7,'wood0')
    c.rect(cx-1,bottom-6,3,5,'wood1')
    c.set(cx+1,bottom-4,'brass1')
    c.rect(cx-3,bottom,7,1,'stone2')


def pot(c,x,y):
    c.rect(x,y,3,3,'plum1'); c.rect(x-1,y,5,1,'plum2')
    c.line(x+1,y-3,x+1,y-1,'moss2'); c.set(x,y-2,'moss3')


def crate(c,x,y,w=5,h=5):
    c.rect(x,y,w,h,'wood1'); c.rect(x,y,w,1,'wood3')
    c.line(x,y+1,x+w-1,y+h-1,'wood2')


def draw(kind,level,w,h):
    c=Canvas(w,h); b=h-3; large=level>=4
    # A low terrace ties building and props together without a black rectangular outline.
    c.poly([(0,h-2),(w//3,h-4),(w-2,h-3),(w-1,h-1),(2,h-1)],'stone1')
    c.line(2,h-2,w-3,h-2,'stone2')
    if kind=='art':
        if level==1:
            c.line(3,1,1,b,'wood1'); c.line(3,1,8,b,'wood1')
            c.rect(1,3,7,7,'wall2'); c.line(2,8,6,5,'moss2'); pot(c,w-5,b-3)
        else:
            x=2; bw=w-7; y=max(7,h//3); bh=b-y
            lodge(c,x,y,bw,bh); roof(c,0,1,w-4,y-1)
            glass(c,4,y+2,bw-5,max(5,bh-5))
            entry(c,w//2,b)
            if level>=3:
                c.rect(5,b-8,7,5,"wall2"); c.line(6,b-5,10,b-7,"plum2")
                c.line(5,b-3,3,b,"wood2")
            if level>=6:
                c.rect(5,y+4,bw-7,1,"wood2")
                for xx in range(6,w-12,4): c.rect(xx,y+2,2,2,"plum2")
            if level>=3:
                # Continuous sloped north-light roof rather than a stained-glass badge.
                c.poly([(4,y-1),(w//3,3),(w-9,5),(w-5,y+1)],'glass1','wood2')
                for xx in range(w//3,w-8,6): c.line(xx,5,xx+4,y,'glass2')
            # Outdoor ceramic kiln and an easel keep the function readable in silhouette.
            ellipse(c,w-5,b-4,4,6,'plum1'); c.rect(w-6,b-6,3,4,'wood0')
            c.set(w-5,b-4,'fire'); c.rect(w-6,b-12,2,4,'stone1')
            if level>=5:
                c.rect(4,0,2,5,'wood2'); c.rect(5,0,8,3,'glass2')
            pot(c,3,b-2)
    elif kind=='history':
        # Archive integrated into old masonry: the ruin remains visible at every level.
        if level==1:
            c.rect(1,2,4,b-2,'stone1'); c.rect(1,0,5,3,'stone2')
            c.rect(7,b-5,w-8,4,'wall2'); c.line(8,b-3,w-3,b-3,'wood2')
        else:
            y=max(9,h//3); lodge(c,4,y,w-8,b-y); roof(c,2,y-7,w-5,7)
            # Broken leaning arch at the left, with staggered stone edges.
            c.poly([(0,b),(1,7),(4,7),(4,3),(8,0),(15,1),(21,5),(20,7),(14,4),(8,4),(6,8),(5,b)],'stone1','stone0')
            for yy in range(7,b,5): c.line(1,yy,4,yy,'stone2')
            c.line(7,1,10,2,'stone2')
            c.rect(8,y+2,w-15,max(4,b-y-5),'wood0')
            for yy in range(y+3,b-3,5):
                c.rect(9,yy,w-17,1,'wood2')
                for xx in range(9,w-9,3): c.rect(xx,yy+1,1,3,'wall2' if xx%2 else 'plum2')
            entry(c,w//2,b)
            if level>=5:
                glass(c,w//2-3,y-7,7,5)
                c.rect(w-5,b-10,3,9,'stone2')
            pot(c,w-5,b-1)
    elif kind=='music':
        # Open acoustic shell: no church tower, organ facade, or billboard instrument.
        rise=max(6,h//2); top=0
        c.poly([(1,b),(1,rise),(w//4,2),(w//2,0),(w-3,5),(w-1,12),(w-5,10),(w//2,5),(w//4,8),(5,rise+3),(5,b)],'wood2','wood0')
        c.poly([(6,b-3),(6,rise),(w//3,9),(w-5,13),(w-5,b-3)],'plum0')
        for xx in range(8,w-6,4): c.line(xx,max(12,rise-3),xx,b-5,'wood1')
        c.rect(1,b-3,w-2,3,'wood1'); c.rect(2,b-3,w-4,1,'wood3')
        if level>=2:
            c.line(4,rise+2,w-4,13,'brass1')
            for xx in range(7,w-4,6): c.rect(xx,max(14,rise),1,2,'lamp')
            c.line(w//2,b-8,w//2,b-3,'wood3')
            c.line(w//2-2,b-8,w//2+2,b-8,'wood2')
        if level>=4:
            for yy in range(b-1,h-1,2): c.rect(0,yy,w,1,'stone2')
        if level>=6:
            c.poly([(w-9,5),(w-3,7),(w-3,b-5),(w-7,b-9)],'plum2')
        pot(c,2,b-1)
    elif kind=='tech':
        if level==1:
            c.rect(3,b-7,w-6,2,'wood2'); c.rect(5,b-5,1,5,'wood1')
            c.rect(w-6,3,3,b-9,'stone1'); c.rect(w-9,1,6,3,'glass1')
        else:
            y=max(10,h//3); lodge(c,9,y,w-12,b-y); roof(c,7,3,w-8,y-3)
            c.rect(w-8,0,3,y+2,'stone1'); c.rect(w-9,0,5,2,'stone2')
            glass(c,12,y+3,w-18,max(5,b-y-7))
            if level>=3:
                c.rect(12,b-10,w-18,7,'wood0')
                c.rect(13,b-6,w-20,1,'wood3')
                c.rect(14,b-9,3,3,'tech')
                c.line(w-10,b-10,w-13,b-7,'brass1')
            if level>=6:
                c.rect(w-7,b-13,5,12,'wood1')
                roof(c,w-12,b-18,12,5)
            entry(c,w//2+2,b)
            if level>=5:
                c.rect(13,1,w-25,5,'glass0')
                c.rect(14,2,w-27,2,'glass2')
        # Functional waterwheel occupies a side bay and breaks the rectangle.
        r=max(4,min(9,w//5)); cx=r; cy=b-r
        ellipse(c,cx,cy,r,r,'wood0'); ellipse(c,cx,cy,r-1,r-1,'wood2')
        ellipse(c,cx,cy,max(1,r-3),max(1,r-3),'glass0')
        for dx,dy in [(0,r),(r,0),(r-2,r-2),(r-2,-r+2)]:
            c.line(cx-dx,cy-dy,cx+dx,cy+dy,'wood3')
        c.rect(cx-1,cy-1,3,3,'brass0')
        if level>=6: crate(c,w-7,b-4)
    elif kind=='trade':
        if level==1:
            crate(c,1,b-6,6,6); crate(c,8,b-4,6,4)
            c.line(2,0,2,b-7,'wood2'); c.poly([(2,1),(w-2,3),(w-4,7),(2,5)],'wall2')
        else:
            y=max(7,h//3); lodge(c,4,y,w-9,b-y); roof(c,2,0,w-4,y)
            # Long loading veranda with cloth overhang, a shaded usable space.
            ay=b-max(7,h//4)
            c.poly([(1,ay),(w-6,ay-3),(w-1,ay+3),(0,ay+5)],'wall2','wood2')
            for xx in range(4,w-3,6): c.line(xx,ay,xx+2,ay+4,'plum2')
            for xx in (1,w-3): c.rect(xx,ay+5,1,b-ay-4,'wood1')
            c.rect(1,b,w-2,1,'wood3'); crate(c,3,b-5); crate(c,w-9,b-6,6,6)
            entry(c,w//2,b)
            if level>=3:
                c.window(6,y+1,6,5)
                c.line(5,y+1,w-7,ay-1,'wood1')
            if level>=5: glass(c,w//2-4,y+1,8,6)
            if level>=7:
                c.line(w-6,1,w-6,ay-4,'wood2'); c.line(w-13,2,w-4,2,'wood3')
    else:
        # An old tree and a herbarium grow together; the glass side is asymmetrical.
        trunk=max(4,w//4); tx=w//3
        c.poly([(tx-3,b),(tx,b//2),(tx-1,2),(tx+3,0),(tx+6,3),(tx+5,b//2),(tx+8,b),(tx+4,b-3)],'wood1','wood0')
        c.line(tx+2,b//3,2,7,'wood1')
        c.line(tx+3,b//3,w-5,7,'wood1')
        for x,y,r in [(tx-2,5,max(3,w//6)),(tx+5,9,max(3,w//5)),(tx,2,max(2,w//7)),(4,8,max(2,w//7)),(w-7,7,max(2,w//6))]:
            ellipse(c,x,y,r,max(2,r-2),'moss1'); ellipse(c,x-1,y-1,max(1,r-2),max(1,r-3),'moss2')
        y=max(8,h//2); x=max(1,tx-5); bw=w-x-2
        c.poly([(x,b),(x,y+3),(x+bw//2,y-6),(w-2,y+3),(w-1,b)],'glass1','wood0')
        for xx in range(x+3,w-2,5): c.line(xx,y+3,xx,b-1,'wood2')
        c.line(x+1,y+4,w-3,y+4,'glass2'); entry(c,w//2,b)
        for xx in range(x+2,w-3,5):
            c.rect(xx,b-6,2,3,'plum2'); c.set(xx,b-7,'magic' if xx%2 else 'lamp')
        if level>=4: pot(c,1,b-2)
        if level>=6:
            c.line(0,y+2,tx,y-3,'wood2'); c.line(1,y+3,1,b,'wood1')
            c.rect(2,y+5,2,3,'lamp')
    return crop(c)


def crop(c):
    occupied=[(i%c.w,i//c.w) for i,p in enumerate(c.p) if p[3]]
    x0=min(x for x,y in occupied); x1=max(x for x,y in occupied)
    y0=min(y for x,y in occupied); y1=max(y for x,y in occupied)
    out=Canvas(x1-x0+1,y1-y0+1)
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): out.set(x-x0,y-y0,c.p[y*c.w+x])
    return out


def hall(level,w,h):
    c=Canvas(w,h); b=h-3
    # Oak rises behind an offset communal roof: the civic heart is a house, not a turret.
    tx=w*2//3; cy=h//5; rr=max(9,w//4)
    c.poly([(tx-4,b-18),(tx-2,cy),(tx+4,cy),(tx+3,b-18)],'wood1','wood0')
    for dx,dy,r in [(-rr//2,3,rr),(rr//2,5,rr-2),(0,-cy//2,rr-3)]:
        ellipse(c,tx+dx,cy+dy,r,max(5,r//2),'moss1')
        ellipse(c,tx+dx-2,cy+dy-2,r-3,max(3,r//2-2),'moss2')
        for i in range(6):
            px=tx+dx-r//2+(i*7)%(max(1,r))
            py=cy+dy+(i%3-1)*2
            ellipse(c,px,py,3,2,'moss3')
    y=max(h//2,b-25); lodge(c,5,y,w-11,b-y)
    roof(c,1,y-h//5,w-4,h//5)
    # Lower attached reading porch and glass lantern room interrupt the long facade.
    glass(c,w//2+8,y+5,max(7,w//3-13),max(6,b-y-12))
    for xx in range(8,w-9,12):
        c.rect(xx,y+1,1,b-y-1,'wood1')
        c.line(xx,y+2,min(w-7,xx+9),y+11,'wood2')
    c.rect(6,b-6,w-14,1,'wood2')
    entry(c,w//2,b)
    for xx in range(10,w//2-6,10): c.window(xx,y+5,6,7)
    if level>=4:
        roof(c,3,b-17,w//3,7)
        c.rect(5,b-8,1,7,'wood2'); c.rect(w//3,b-8,1,7,'wood2')
    for xx in range(7,w-9,13): pot(c,xx,b-2)
    if level>=3:
        c.poly([(7,y-2),(w//3,y-13),(w//2,y-4),(w//2,y+1)],'moss1','wood0')
        c.line(8,y-2,w//3,y-12,'moss3')
        glass(c,w//3-3,y-7,7,7)
    if level>=5:
        c.line(w-13,y+3,w-13,b-2,'wood2'); pot(c,3,b-2)
        pot(c,w-5,b-2)
    c.rect(w//2-8,b+1,17,2,'stone2')
    return crop(c)


def main():
    REVIEW.mkdir(parents=True,exist_ok=True); records=[]; drawings={}
    for kind in CATEGORIES:
        drawings[kind]=[]
        for level,(w,h) in enumerate(SIZES[kind],1):
            c=draw(kind,level,w,h)
            path=OUT/f'buildings/building_{kind}_{level}.png'; c.save(path)
            colors=len({p for p in c.p if p[3]}); assert colors<=32
            assert c.w<=48 and c.h<=64 and {p[3] for p in c.p}<={0,255}
            drawings[kind].append(c)
            records.append(dict(category=kind,level=level,width=c.w,height=c.h,colors=colors,opaque=sum(p[3]>0 for p in c.p)))
    for level,(w,h) in enumerate(HALL_SIZES,1):
        c=hall(level,w,h)
        for name in ['neutral']+CATEGORIES:
            c.save(OUT/f'landmarks/landmark_base_{name}_{level}.png')
    for variant in range(3):
        for tall in [False,True]:
            c=Canvas(14,23 if tall else 19); b=c.h-2
            lodge(c,2,8,10,b-8)
            roof(c,0,2,14,7,'plum1' if variant==1 else 'moss1')
            c.window(3,10,5,5); entry(c,10,b)
            if variant==2: c.rect(2,0,2,5,'stone1')
            crop(c).save(OUT/f'houses/house_{variant}_{"tall" if tall else "low"}.png')
    sheet=Canvas(568,482,'moss0')
    for row,kind in enumerate(CATEGORIES):
        for n,c in enumerate(drawings[kind]):
            sheet.blit(c,n*70+4,row*80+72-c.h)
    sheet.save(REVIEW/'sprites-1x.png')
    big=Canvas(sheet.w*3,sheet.h*3); big.blit(sheet,0,0,3); big.save(REVIEW/'sprites-3x.png')
    (REVIEW/'validation.json').write_text(json.dumps(records,indent=2)+'\n')
    print(f'Authored {len(records)} research sprites and 8 civic silhouettes; binary alpha, <=32 colors, native pixels.')

if __name__=='__main__': main()
