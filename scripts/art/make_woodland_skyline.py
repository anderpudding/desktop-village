#!/usr/bin/env python3
"""Flat side-view village, diverse house silhouettes and compact research buildings."""
import json,sys,hashlib,argparse
from pathlib import Path
sys.dont_write_bytecode=True
from make_woodland_starter import ROOT, Canvas
from make_woodland_v2 import draw, crop, lodge, roof, glass, entry, pot, ellipse, CATEGORIES
OUT=ROOT/'Resources/Art/meadow/skyline'
REVIEW=ROOT/'docs/design-concepts/2026-12-10/woodland-skyline'
from woodland_surface_detail import finish,mask_hash
SIZES={
 'art':[(16,15),(22,20),(26,24),(30,28),(32,32),(34,35),(36,38),(38,41)],
 'history':[(16,14),(22,20),(26,25),(30,30),(32,34),(34,38),(36,42),(38,46)],
 'music':[(16,14),(22,20),(26,24),(30,28),(32,31),(34,34),(36,37),(38,40)],
 'tech':[(18,16),(24,22),(28,26),(30,30),(32,33),(34,36),(36,40),(38,44)],
 'trade':[(20,14),(24,18),(28,22),(30,26),(32,28),(34,31),(36,33),(38,36)],
 'mystic':[(18,18),(22,25),(26,31),(30,37),(32,42),(34,47),(36,51),(38,55)],
}
HALLS=[(42,34),(52,46),(62,56),(68,64),(74,68),(78,72),(82,74),(84,76)]


def house(variant,tall):
    if variant>=3: return extra_house(variant,tall)
    w=[24,26,28][variant];h=([23,26,22] if not tall else [34,38,32])[variant]
    c=Canvas(w,h);b=h-2; ry=10 if not tall else 15
    # A real dwelling has a readable front door and windows, not a miniature tower.
    lodge(c,2,ry,w-4,b-ry)
    if variant==0:
        roof(c,0,3,w,ry-3)
    elif variant==1:
        c.poly([(0,ry+1),(w//2-3,1),(w//2,0),(w-1,ry+2)],'plum1','wood0')
        c.line(1,ry,w//2-2,2,'plum2')
    else:
        roof(c,0,5,w,ry-5)
        c.rect(w-7,0,3,11,'stone1');c.rect(w-8,0,5,1,'stone2')
    entry(c,w//2,b)
    c.window(4,b-10,5,6)
    if w>24: c.window(w-9,b-10,5,6)
    if tall:
        c.rect(3,ry+7,w-6,1,'wood1')
        c.window(w//2-3,ry+1,6,6)
        if variant==1:
            c.rect(3,b-4,5,3,'wood1');c.rect(3,b-4,5,1,'wood3')
    else:
        pot(c,w-5,b-1)
    # Shutters, a flower box and stacked firewood make the frontage feel inhabited.
    c.rect(3,b-9,1,5,'moss0');c.rect(9,b-9,1,5,'moss1')
    c.rect(3,b-3,7,2,'wood2');c.rect(3,b-3,7,1,'wood3')
    for xx in (4,6,8):
        c.set(xx,b-4,'moss2');c.set(xx,b-5,'plum2' if xx%4 else 'wall2')
    if variant==2:
        c.rect(w-5,b-4,5,4,'wood1')
        for xx in range(w-5,w,2):c.set(xx,b-3,'wood3')
    c.rect(w//2-3,h-1,7,1,'stone2')
    return crop(c)



def extra_house(variant,tall):
    widths={3:30,4:24,5:32,6:28,7:26}
    lows={3:26,4:25,5:26,6:23,7:27}
    highs={3:36,4:35,5:38,6:33,7:39}
    w=widths[variant];h=(highs if tall else lows)[variant];b=h-2
    eave=14 if tall else 11
    lodge(c:=Canvas(w,h),2,eave,w-4,b-eave)
    if variant==3:
        # Saltbox: a long sloping terracotta roof and a low side porch.
        c.poly([(0,eave+4),(w//3,2),(w//3+3,2),(w-1,eave-1),(w-1,eave+2),
                (w//3+2,6),(2,eave+5)],'wood2','wood0')
        c.line(1,eave+3,w//3,3,'wood3')
        for xx in range(5,w-3,5):c.set(xx,eave,'wood0')
        c.rect(w-8,0,3,8,'stone1');c.rect(w-9,0,5,1,'stone2')
        c.rect(2,b-7,4,7,'wood1')
    elif variant==4:
        # Stone cottage: slate roof, substantial chimney and deep window reveals.
        c.rect(2,eave,w-4,b-eave,'stone1')
        for yy in range(eave+2,b,3):
            c.rect(3,yy,w-6,1,'stone2')
        roof(c,0,4,w,eave-4,'glass0')
        for yy in range(6,eave+1,3):
            for xx in range(3,w-2,5):c.rect(xx,yy,3,1,'glass1')
        c.rect(4,0,4,9,'stone0');c.rect(3,0,6,2,'stone2')
    elif variant==5:
        # Paired gables, with a small timber bay instead of one repeated facade.
        roof(c,0,1,w//2+3,eave-1,'plum1')
        roof(c,w//2-2,4,w//2+2,eave-2,'moss1')
        c.poly([(2,eave),(8,eave-5),(14,eave),(14,b),(2,b)],'wall2','wood0')
        c.window(5,eave+2,6,6)
        c.rect(w-7,0,3,8,'stone1')
    elif variant==6:
        # Log dwelling: horizontal timbers and a broad, low roof.
        c.rect(2,eave,w-4,b-eave,'wood1')
        for yy in range(eave,b,3):
            c.rect(2,yy,w-4,1,'wood3')
            c.set(1,yy,'wood2');c.set(w-2,yy,'wood2')
        roof(c,0,2,w,eave-2)
        c.rect(w-8,0,3,8,'stone1')
        c.rect(3,b-4,5,4,'wood0')
        for xx in (3,5,7):c.set(xx,b-3,'wood3')
    else:
        # Broken mansard roof and dormer create a rounder silhouette.
        c.poly([(0,eave+2),(3,6),(w//2,1),(w-5,6),(w-1,eave+2)],'plum1','wood0')
        c.line(1,eave+1,4,6,'plum2');c.line(4,6,w//2,2,'plum2')
        c.rect(w//2-4,7,8,5,'wall1')
        roof(c,w//2-6,3,12,5,'plum1')
        c.window(w//2-2,7,5,5)
        c.rect(w-7,0,3,9,'stone1');c.rect(w-8,0,5,1,'stone2')
    entry(c,w//2,b)
    c.window(4,b-10,5,6)
    c.window(w-9,b-10,5,6)
    if tall:
        c.rect(3,eave+8,w-6,1,'wood1')
        c.window(w//2-3,eave+1,6,6)
    # Shared scale, varied frontage details: shutters, a box or firewood.
    if variant in (3,4,7):
        c.rect(3,b-9,1,5,'moss0');c.rect(9,b-9,1,5,'moss1')
    c.rect(w-10,b-3,7,2,'wood2')
    for xx in range(w-9,w-3,2):
        c.set(xx,b-4,'moss2');c.set(xx,b-5,'plum2' if xx%3 else 'wall2')
    c.rect(w//2-3,h-1,7,1,'stone2')
    return crop(c)

def hall(level,w,h):
    c=Canvas(w,h);b=h-3;y=b-19-(2 if level>=5 else 0)
    lodge(c,3,y,w-6,b-y)
    roof(c,0,y-10,w,10)
    # A broad gabled upper room gives height without a thin tower or raised ground.
    cx=w//2-4; loft_width=max(20,w//2)
    left=max(1,cx-loft_width//2);right=min(w-2,left+loft_width)
    c.poly([(left,y),(left,12),(cx,0),(right,12),(right,y)],'wall1','wood0')
    c.poly([(left-1,13),(cx,0),(right+1,13),(right,16),(cx,4),(left,16)],'moss1','wood0')
    c.line(left,12,cx,1,'moss3')
    c.window(cx-3,7,6,6)
    for row in range(18,y-5,10):
        half=max(4,loft_width//4)
        c.window(cx-half-2,row,6,6)
        c.window(cx+half-2,row,6,6)
        c.rect(left+1,row+7,right-left-1,1,'wood1')
        c.line(left+2,row,cx-half-3,row+6,'wood2')
    c.rect(cx,15,1,max(1,y-16),'wood1')
    if level>=3:
        # A second, lower roof joins the long room rather than stretching its wall.
        roof(c,1,y-8,w//2+2,9)
        c.window(6,y+3,6,7)
    for x in range(w//2+6,w-8,10): c.window(x,y+3,6,8)
    entry(c,w//2,b)
    if level>=4:
        c.rect(4,b-7,w-8,1,'wood2')
        for x in range(5,w-6,8): c.rect(x,b-6,1,6,'wood2')
    c.rect(w//2-6,h-2,13,2,'stone2')
    return crop(c)


def ground_contact(c, rows):
    # Remove authored walkways/isolated steps below the actual wall or workshop.
    # The exported bottom row is now the building itself, directly on the grass.
    out=Canvas(c.w,c.h-rows)
    out.p=c.p[:c.w*(c.h-rows)]
    return crop(out)


def main(review=REVIEW):
    review.mkdir(parents=True,exist_ok=True);records=[];sprites={};silhouettes=[]
    for field in CATEGORIES:
        sprites[field]=[]
        for level,(w,h) in enumerate(SIZES[field],1):
            c=draw(field,level,w,h)
            silhouette=mask_hash(c);old=hashlib.sha256(c.png()).hexdigest()
            finish(c,field)
            assert silhouette==mask_hash(c)
            c=ground_contact(c,3)
            silhouettes.append(dict(category=field,level=level,surfaceSilhouette=silhouette,removedGroundRows=3,previousPNG=old,detailedPNG=hashlib.sha256(c.png()).hexdigest()))
            c.save(OUT/f'buildings/building_{field}_{level}.png')
            records.append(dict(category=field,level=level,width=c.w,height=c.h,colors=len({p for p in c.p if p[3]})))
            sprites[field].append(c)
    for level,(w,h) in enumerate(HALLS,1):
        c=ground_contact(finish(hall(level,w,h),'hall'),3)
        for field in ['neutral']+CATEGORIES: c.save(OUT/f'landmarks/landmark_base_{field}_{level}.png')
    homes=[]
    for variant in range(8):
        for tall in [False,True]:
            c=ground_contact(finish(house(variant,tall),'house'),2);c.save(OUT/f'houses/house_{variant}_{"tall" if tall else "low"}.png');homes.append(c)
    sheet=Canvas(8*55,6*70,'moss0')
    for row,field in enumerate(CATEGORIES):
        for col,c in enumerate(sprites[field]):sheet.blit(c,col*55+6,row*70+65-c.h)
    big=Canvas(sheet.w*3,sheet.h*3);big.blit(sheet,0,0,3);big.save(review/'research-3x.png')
    sheet=Canvas(8*40,100,'moss0')
    for i,c in enumerate(homes):
        variant=i//2;row=i%2
        sheet.blit(c,variant*40+4,row*50+46-c.h)
    big=Canvas(sheet.w*4,sheet.h*4);big.blit(sheet,0,0,4);big.save(review/'houses-4x.png')
    names=['woodland cottage','steep attic house','long-roof house','saltbox house',
           'stone cottage','twin-gable house','log dwelling','mansard house']
    (review/'house-catalog.json').write_text(json.dumps([dict(variant=i//2,tall=bool(i%2),name=names[i//2],width=c.w,height=c.h) for i,c in enumerate(homes)],indent=2)+'\n')
    (review/'silhouette-validation.json').write_text(json.dumps(silhouettes,indent=2)+'\n')
    (review/'catalog.json').write_text(json.dumps(records,indent=2)+'\n')
    print('Authored 48 compact research buildings, 8 civic stages and 16 residential silhouettes.')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--review',type=Path,default=REVIEW)
    main(parser.parse_args().review)
