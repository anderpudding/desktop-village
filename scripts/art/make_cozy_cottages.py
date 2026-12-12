#!/usr/bin/env python3
"""Original, integer-authored cottage sprites; common materials, field-specific forms.

The supplied references guide proportions/materials, not pixels. No reference is resized,
filtered, copied or used as a texture. The old skyline edition is left intact.
"""
import argparse, hashlib, json, math, sys
from pathlib import Path
sys.dont_write_bytecode = True
from make_woodland_starter import Canvas, RGB, ROOT

RGB.update({k:tuple(bytes.fromhex(v))+(255,) for k,v in {
    'clay0':'8f4e3d','clay1':'ba714e','clay2':'d79a67',
    'linen':'efe0bd','petal':'d4a59a',
}.items()})
FIELDS=['art','history','music','tech','trade','mystic']
WIDTHS={f:[18,22,26,30,32,34,36,38] for f in FIELDS}
WIDTHS['art']=[20,24,26,30,32,34,36,38]
WIDTHS['history']=[14,18,22,26,28,30,32,34]
WIDTHS['trade']=[20,24,28,30,32,34,36,38]
WIDTHS['mystic']=[17,21,25,29,32,34,36,38]
HEIGHTS={
    'art':[18,21,24,27,29,31,33,35],
    'history':[22,25,28,31,34,37,39,41],
    'music':[18,21,24,27,30,32,34,36],
    'tech':[21,25,28,31,34,36,38,40],
    'trade':[15,17,19,21,23,25,27,29],
    'mystic':[21,24,27,30,33,36,39,42],
}
HALLS=[(42,34),(52,38),(62,42),(68,46),(74,50),(80,54),(84,58),(88,62)]
HOME_W=[24,26,28,30,24,32,28,26]
HOME_H=[(22,31),(25,34),(23,33),(24,33),(23,32),(26,35),(22,31),(26,36)]
ICONS={
 'art':['...X.','..XX.','.XX..','XX...','X....'],
 'history':['XX.XX','X.X.X','X.X.X','X.X.X','.X.X.'],
 'music':['..XXX','..X.X','..X.X','.XX..','XX...'],
 'tech':['.XXX.','XX.XX','X.X.X','XX.XX','.XXX.'],
 'trade':['.XXX.','X...X','XXXXX','.XXX.','.XXX.'],
 'mystic':['...XX','..XXX','.XXX.','XXX..','X....'],
}

class Sprite:
    def __init__(self,w,h): self.c=Canvas(w,h);self.w=w;self.h=h;self.door=None;self.outlets=[]
    def dot(self,x,y,col):
        if 0<=x<self.w and 0<=y<self.h: self.c.set(x,self.h-1-y,col)
    def rect(self,x,y,w,h,col):
        for yy in range(y,y+h):
            for xx in range(x,x+w): self.dot(xx,yy,col)
    def line(self,x0,y0,x1,y1,col):
        steps=max(abs(x1-x0),abs(y1-y0),1)
        for i in range(steps+1): self.dot(round(x0+(x1-x0)*i/steps),round(y0+(y1-y0)*i/steps),col)
    def ellipse(self,cx,cy,rx,ry,col):
        for y in range(cy-ry,cy+ry+1):
            for x in range(cx-rx,cx+rx+1):
                if ((x-cx)/max(1,rx+.25))**2+((y-cy)/max(1,ry+.25))**2<=1: self.dot(x,y,col)

def wall(s,x,y,w,h):
    s.rect(x+1,y,w-2,h,'wall2');s.rect(x,y+1,w,h-2,'wall2')
    s.rect(x+w-2,y+1,2,h-2,'wall1')
    s.rect(x+1,y,w-2,1,'stone1');s.rect(x+1,y+1,1,h-2,'wall1')
    # Short, non-repeating plaster chips and timber corners; no floor-height stripe grid.
    if w>12: s.rect(x+w-6,y+2,3,1,'wall1');s.rect(x+2,y+h-3,2,1,'linen')
    s.rect(x+1,y+2,1,h-3,'wood2');s.rect(x+w-2,y+2,1,h-3,'wood1')

def roof(s,x,eave,w,peak,kind=0,seed=0):
    center=x+int(w*[.38,.52,.61,.44][kind%4])
    profile=[]
    for xx in range(x,x+w):
        if kind%4==3:
            q=max(0,math.sin(math.pi*(xx-x)/max(1,w-1)))**.75
        else:
            q=max(0,1-abs(xx-center)/max(1,center-x if xx<=center else x+w-1-center))
            q=q**.85
        top=eave+int(round((peak-eave)*q))
        low=eave-(1 if xx in (x,x+w-1) else 0)
        s.rect(xx,low,1,top-low+1,'clay1')
        s.dot(xx,low,'wood1');s.dot(xx,top,'clay2')
        for yy in range(low+1,top):
            if (yy+seed)%4==0 and (xx+(yy//4)*3+seed)%7 in (0,1): s.dot(xx,yy,'clay0')
            elif (yy+seed)%4==1 and (xx+seed)%7 in (2,3): s.dot(xx,yy,'clay2')
        profile.append(top)
    # A two-pixel ridge highlight and a few clustered moss tufts, shared by all fields.
    s.rect(center-1,peak,3,1,'clay2')
    if seed%3==0 and w>=24:
        xx=x+w-7; yy=profile[min(w-1,xx-x)]
        s.rect(xx,yy,2,1,'moss1');s.dot(xx+1,yy+1,'moss2')
    return profile

def window(s,x,y,w=5,h=6,round_top=True):
    s.rect(x,y,w,h,'wood1');s.rect(x+1,y+1,w-2,h-2,'amber')
    s.rect(x+1,y+1,max(1,w-3),h-2,'lamp')
    if round_top:
        s.dot(x,y+h-1,'wall2');s.dot(x+w-1,y+h-1,'wall1')
    if w>=6: s.rect(x+w//2,y+1,1,h-2,'wood2')
    if h>=7: s.rect(x+1,y+h//2,w-2,1,'wood2')
    s.rect(x-1,y-1,w+2,1,'wood2')

def round_window(s,cx,cy,r=2):
    s.ellipse(cx,cy,r,r,'wood1');s.ellipse(cx,cy,r-1,r-1,'lamp')
    if r>=3: s.line(cx-r+1,cy,cx+r-1,cy,'wood2');s.line(cx,cy-r+1,cx,cy+r-1,'wood2')

def entrance(s,cx):
    # Same threshold and handle as the app's entry poses; arch corners are existing plaster.
    s.rect(cx-3,0,7,7,'wall1');s.rect(cx-2,7,5,1,'wall1');s.rect(cx-1,8,3,1,'wall1')
    s.rect(cx-2,0,5,6,'wood0');s.rect(cx-1,6,3,1,'wood0')
    s.rect(cx-1,0,3,5,'wood1');s.dot(cx,5,'wood1')
    s.line(cx,0,cx,4,'wood2');s.dot(cx+1,3,'brass1')
    s.door={'x':cx,'height':7,'rounded':True}

def pot(s,x,y=1,flowers=False):
    s.rect(x,y,3,2,'clay0');s.rect(x-1,y+2,5,1,'clay2')
    s.rect(x+1,y+3,1,2,'moss1');s.rect(x,y+4,3,1,'moss2')
    if flowers: s.rect(x,y+5,2,1,'petal')

def sign(s,x,y,field,small=False):
    size=5 if small else 7
    s.line(x-1,y+size+1,x+size-1,y+size+1,'wood1');s.line(x,y+size,x,y+size+2,'wood2')
    s.rect(x,y,size,size,'wood1');s.rect(x+1,y+1,size-2,size-2,'wood3')
    pattern=ICONS[field]
    if small:
        for yy,row in enumerate(pattern[::2]):
            for xx,ch in enumerate(row[::2]):
                if ch=='X': s.dot(x+1+xx,y+3-yy,'wall2')
    else:
        for yy,row in enumerate(pattern):
            for xx,ch in enumerate(row):
                if ch=='X': s.dot(x+1+xx,y+5-yy,'wall2')

def dormer(s,x,y,w=7,h=7):
    wall(s,x,y,w,h-2);roof(s,x-1,y+h-3,w+2,y+h,1)
    window(s,x+2,y+1,3,4,False)

def chimney(s,x,base):
    top=s.h-1
    s.rect(x-1,base,3,top-base+1,'stone1')
    for yy in range(base+1,top,3): s.rect(x-1,yy,2,1,'stone2')
    s.rect(x-2,top,5,1,'stone2');s.rect(x-1,top-1,3,1,'stone0')
    s.outlets=[{'x':x,'y':top+1}]

def shed(s,x,eave,w,peak,reverse=False,seed=0):
    # A single pitched roof with a tall lit edge, not another centered gable.
    for xx in range(w):
        q=(w-1-xx if reverse else xx)/max(1,w-1)
        top=eave+round((peak-eave)*q)
        for yy in range(eave,top+1):
            col='clay1'
            if (yy+seed)%4==0 and (xx+yy//4)%6<2: col='clay0'
            s.dot(x+xx,yy,col)
        s.dot(x+xx,eave,'wood1');s.dot(x+xx,top,'clay2')
    s.rect(x+1,eave+1,2,1,'clay0')


def studio(s,level):
    w,h=s.w,s.h; eave=max(9,h//2-1); split=w//2
    wall(s,1,0,w-2,eave)
    # The two north-light bays are the architecture, present even at level 1.
    shed(s,0,eave-1,split,h-5,seed=level)
    shed(s,split-1,eave-1,w-split+1,h-2,seed=level+1)
    for edge,top in [(split-1,h-5),(w-1,h-2)]:
        gh=max(3,(top-eave)//2+2)
        s.rect(edge-2,top-gh,3,gh,'wood1')
        s.rect(edge-1,top-gh+1,1,gh-1,'glass2')
        s.dot(edge,top,'clay2')
    cw=5 if level<3 else 8
    window(s,2,2,cw,max(6,eave-2),False)
    if level>=3:
        s.line(3,4,3+cw-2,eave-2,'wood2')
        window(s,w-9,3,7,max(6,eave-3),False)
    if level>=5:
        # A low open paint porch gives the front a different lower silhouette.
        shed(s,1,8,10,12,seed=level)
        s.rect(2,0,1,8,'wood2');pot(s,4,1,True)
    return w//2,(w-10,eave-2)


def archive(s,level):
    w,h=s.w,s.h; tw=max(8,round(w*.43)); top=h-8
    wall(s,1,0,tw-1,top)
    # One narrow tower on the left; a low reading hall on the right.
    wing=max(9,round(h*.39))
    wall(s,tw-2,0,w-tw+1,wing)
    roof(s,tw-3,wing-1,w-tw+3,wing+4,0,level)
    roof(s,0,top-1,tw+1,h-2,1,level)
    for yy in range(9,top-3,8):
        window(s,3,yy,max(3,tw-5),6)
        s.rect(2,yy-2,tw-3,1,'stone1')
    if level<3: window(s,3,8,4,6)
    if level>=3:
        # Book shelves are a minor interior detail behind a broad reading window.
        window(s,w-9,3,7,7)
        for xx in range(w-8,w-3,2): s.rect(xx,4,1,2+(xx%3),'wood2')
    if level>=5:
        dormer(s,w-10,wing,7,6)
        s.line(3,top-3,tw-2,top-8,'wood2')
    if level>=7:
        s.rect(2,top-7,tw-3,1,'wood2')
    return max(tw+1,w-7),(max(tw,w-9),wing+1)


def rotunda(s,level):
    w,h=s.w,s.h; cx=w//2; eave=max(9,round(h*.49)); peak=h-2
    # Curved plaster volume and a broad dome, not a rectangle with a gable.
    s.ellipse(cx,eave//2,max(6,(w-4)//2),max(5,eave//2),'wall1')
    s.rect(3,0,w-6,eave,'wall2');s.rect(w-5,1,2,eave-1,'wall1')
    roof(s,0,eave-1,w,peak,3,level)
    if level>=3:
        # Small roof lantern/cupola; it shares the clay dome language.
        s.rect(cx-2,h-6,5,4,'wall2')
        window(s,cx-1,h-5,3,3,False)
        roof(s,cx-4,h-3,9,h-1,3,level)
    r=2 if level<3 else 3 if level<6 else 4
    s.ellipse(cx,eave-1,r,r,'wood1')
    s.ellipse(cx,eave-1,r-1,r-1,'lamp')
    if r>=3:
        # A fanlight above a stage-like portico, rather than a cross-shaped rose.
        s.line(cx,eave-r,cx-r+2,eave+r-3,'wood2')
        s.line(cx,eave-r,cx+r-2,eave+r-3,'wood2')
    if level>=3:
        round_window(s,6,6,2);round_window(s,w-7,6,2)
    else: round_window(s,4,6,2)
    # A curved entrance canopy reinforces the music-hall form at every stage.
    roof(s,cx-5,7,11,9 if level<3 else 11,3,level)
    if level>=5:
        s.rect(3,1,2,eave-3,'wall1');s.rect(w-5,1,2,eave-3,'wall1')
    return cx,(w-9,eave+1)


def cog(s,cx,cy,r):
    # A wooden wheel with a visibly toothed edge and a warm brass rim.
    for i in range(8):
        a=math.pi*i/4;x=cx+round((r+1)*math.cos(a));y=cy+round((r+1)*math.sin(a))
        s.rect(x-1,y-1,3,3,'wood1')
    s.ellipse(cx,cy,r,r,'wood1');s.ellipse(cx,cy,r-1,r-1,'brass1')
    s.ellipse(cx,cy,max(1,r-2),max(1,r-2),'wall1')
    for i in range(8):
        a=math.pi*i/4
        s.line(cx,cy,cx+round((r-1)*math.cos(a)),cy+round((r-1)*math.sin(a)),'wood2')
    s.ellipse(cx,cy,1,1,'wood0');s.dot(cx,cy,'brass1')


def clockshop(s,level):
    w,h=s.w,s.h;r=3 if level<3 else 4 if level<5 else 5 if level<7 else 6
    gx=r+2; gy=r+3; left=max(6,round(w*.35));eave=max(11,round(h*.51))
    wall(s,left,0,w-left-2,eave)
    shed(s,left-1,eave-1,w-left+1,h-6,reverse=True,seed=level)
    # The large side wheel is an occupied piece of the silhouette, not a sign.
    s.rect(gx-1,0,3,gy,'wood2');cog(s,gx,gy,r)
    if level>=2: chimney(s,left+2,eave-1)
    else: s.rect(w-5,h-7,3,3,'stone1')
    cx=w-7
    round_window(s,cx,eave+1,2 if level<4 else 3)
    s.line(cx,eave,cx,eave+2,'wood2');s.dot(cx+1,eave+1,'wood2')
    window(s,w-4,2,3,6)
    if level>=3: window(s,w-7,9,4,6)
    if level>=5:
        window(s,left+1,10,7,max(7,eave-10),True)
        s.line(left+1,eave-3,w-4,eave-8,'wood2')
        s.rect(left+2,eave-5,3,2,'brass0')
    return cx,(w-10,eave-5)


def market(s,level):
    w,h=s.w,s.h; eave=max(9,round(h*.52));cx=w//2
    wall(s,2,0,w-4,eave)
    roof(s,0,eave-1,w,h-2,0,level)
    # A wide covered market with stout posts, counters and a scalloped linen canopy.
    awning=max(8,eave-1)
    s.rect(1,awning,w-2,3,'linen')
    for xx in range(1,w-1,4):
        s.rect(xx,awning,min(2,w-1-xx),3,'clay2');s.rect(xx,awning-1,min(2,w-1-xx),1,'linen')
    for xx in [1,w-3]: s.rect(xx,0,2,awning,'wood2')
    window(s,3,3,5 if level<3 else 7,6,False)
    if level>=3: window(s,w-10,3,7,6,False)
    for xx in [3,w-6]:
        s.rect(xx,1,4,3,'wood1');s.rect(xx,2,4,1,'wood3')
        s.rect(xx,4,4,1,'moss2');s.dot(xx+1,5,'amber')
    if level>=5:
        dormer(s,4,eave+1,7,5)
        s.rect(w-9,1,5,2,'wood2');s.rect(w-8,3,4,2,'linen')
    if level>=7: dormer(s,w-12,eave+1,7,5)
    return cx,(w-9,awning+3)


def conservatory(s,level):
    w,h=s.w,s.h;tw=max(7,round(w*.32));tower=h-9;gx=tw-1;gw=w-gx
    body=max(8,round(h*.40));peak=body+max(4,level//2+2)
    # A large rounded glass growing room attached to a slim herb-drying turret.
    wall(s,gx,0,gw-2,body)
    s.rect(gx+1,3,gw-4,body-3,'glass2')
    for xx in range(gx+2,w-3,4):
        s.rect(xx,3,1,body-3,'wood2')
        s.rect(xx+1,3,2,3,'moss1');s.dot(xx+2,6,'moss2')
    roof(s,gx-1,body-1,gw+1,peak,3,level)
    s.rect(gx+1,body//2+1,gw-4,1,'wood2')
    wall(s,1,0,tw-1,tower)
    roof(s,0,tower-1,tw+1,h-2,2,level)
    window(s,2,9,max(3,tw-3),6)
    if level>=3:
        window(s,tw+1,body-4,4,5,True)
        pot(s,w-5,1)
    if level>=5:
        s.line(2,8,3,tower-2,'moss1');s.rect(2,tower-4,3,2,'moss2')
        s.rect(3,tower-1,2,2,'moss1')
        for yy in range(18,tower-3,6):
            s.rect(4,yy,tw-5,1,'wood2');s.rect(5,yy-3,2,3,'moss1')
            s.dot(7,yy-2,'moss2')
    if level>=7: pot(s,tw+2,1,True)
    return max(4,tw//2),(tw+1,body+1)


RESEARCH_FORMS=dict(art=studio,history=archive,music=rotunda,tech=clockshop,trade=market,mystic=conservatory)

def research(field,level,include_sign=True):
    s=Sprite(WIDTHS[field][level-1],HEIGHTS[field][level-1])
    cx,board=RESEARCH_FORMS[field](s,level)
    if include_sign:
        x,y=board;sign(s,max(0,min(s.w-7,x)),max(8,min(s.h-9,y)),field,small=True)
    entrance(s,cx)
    return s


def home(variant,tall):
    w=HOME_W[variant];h=HOME_H[variant][int(tall)];s=Sprite(w,h)
    smoky=variant>=2;peak=h-5 if smoky else h-2
    eave=12 if not tall else 19
    eave=min(eave,peak-5)
    wall(s,2,0,w-4,eave)
    profile=roof(s,0,eave-1,w,peak,variant%4,seed=variant+int(tall))
    cx=w//2
    window(s,4,3,5,6);window(s,w-8,3,5,6)
    if tall: window(s,5,eave-8,5,5);round_window(s,w-8,eave-6,2)
    if variant in (1,5,7) or tall: dormer(s,w//2-3,eave+1,7,6)
    if variant==3:
        wall(s,1,0,8,8);roof(s,0,7,10,11,0);window(s,3,2,4,4)
    if variant==4:
        s.rect(2,1,3,eave-2,'stone1');s.rect(3,4,2,1,'stone2')
    if variant==6:
        for yy in range(2,eave-1,4): s.rect(3,yy,w-6,1,'wood2')
    if variant==7: roof(s,1,eave-1,w-2,peak-2,3,2)
    # Flower boxes and shutters cluster at the windows, leaving the arched door usable.
    s.rect(3,2,6,1,'wood2');s.rect(w-8,2,5,1,'wood2')
    for xx in (4,6,w-7): s.dot(xx,3,'moss2');s.dot(xx,4,'petal')
    pot(s,w-5,1,variant%2==0)
    if smoky:
        xx=round(w*[.38,.52,.61,.44][variant%4]);chimney(s,xx,profile[xx]-1)
    entrance(s,cx)
    return s

def flower_box(s,x,y,w):
    s.rect(x,y,w,2,'wood1');s.rect(x,y+1,w,1,'wood3')
    for xx in range(x+1,x+w-1,3):
        s.rect(xx,y+2,2,2,'moss2');s.dot(xx,y+4,'petal')


def civic_clock(s,cx,cy):
    s.ellipse(cx,cy,4,4,'wood1');s.ellipse(cx,cy,3,3,'brass1')
    s.ellipse(cx,cy,2,2,'lamp')
    for dx,dy in [(0,3),(3,0),(0,-3),(-3,0)]: s.dot(cx+dx,cy+dy,'wood2')
    s.line(cx,cy,cx,cy+2,'wood1');s.line(cx,cy,cx+2,cy,'wood1')
    s.dot(cx,cy,'brass0')


def hall(level,w,h):
    s=Sprite(w,h);cx=w//2;wing_eave=11+level//2
    # Low shared rooms spread outward from a broad central meeting house.
    wall(s,2,0,w-4,wing_eave)
    roof(s,0,wing_eave-1,w,wing_eave+8,1,level)
    for xx in [5,w-12]: window(s,xx,3,7,7)
    if level>=2:
        for xx in [4,w-12]: flower_box(s,xx,1,8)
    if level>=3:
        # A reading porch and its inhabited attic are added before the right wing.
        wall(s,1,0,17,12);roof(s,0,11,19,18,3,level)
        window(s,4,3,10,7);flower_box(s,4,1,10)
        dormer(s,9,wing_eave+2,7,6)
    if level>=4:
        wall(s,w-19,0,18,13);roof(s,w-21,12,21,20,3,level+1)
        window(s,w-15,3,10,8);flower_box(s,w-15,1,10)
        dormer(s,w-17,wing_eave+2,7,6)
    # A generous central mass, not a thin office/clock tower.
    cw=22+2*level;eave=13+2*level
    wall(s,cx-cw//2,0,cw,eave)
    roof(s,cx-cw//2-2,eave-1,cw+4,h-12,1,level)
    # Short timber braces belong to the rooms, leaving a clear, warm center.
    for xx in [cx-cw//2+2,cx+cw//2-3]:
        s.rect(xx,2,1,eave-4,'wood2')
    for xx in [cx-14,cx+9]: window(s,xx,3,5,7)
    if level>=4:
        for xx in [cx-11,cx+6]: window(s,xx,eave-7,5,6)
        s.line(cx-10,eave-1,cx-6,eave-5,'wood2')
        s.line(cx+6,eave-5,cx+10,eave-1,'wood2')
    if level>=6:
        window(s,cx-4,eave-8,9,7)
        s.rect(cx-5,eave-10,11,2,'wood2')
        if level>=8:
            # A compact shared-room balcony rail, contained in the facade.
            for xx in range(cx-4,cx+5,2): s.rect(xx,eave-12,1,3,'wood3')
            s.rect(cx-6,eave-12,13,1,'wood2')
    if level>=7:
        dormer(s,cx-18,eave+2,7,7);dormer(s,cx+11,eave+2,7,7)
    # The small clock lantern is a stable civic marker from the first stage.
    lw=11+level//2
    wall(s,cx-lw//2,h-18,lw,11)
    s.rect(cx-lw//2+1,h-17,1,8,'wood2');s.rect(cx+lw//2-1,h-17,1,8,'wood2')
    civic_clock(s,cx,h-13)
    roof(s,cx-lw//2-2,h-8,lw+4,h-2,3,level)
    if level>=5:
        s.rect(cx-lw//2-1,h-18,lw+2,1,'wood2')
        for xx in [cx-lw//2-1,cx+lw//2+1]: s.rect(xx,h-19,1,2,'wood2')
    # An arched welcome window and deep timber surround make the entrance legible.
    s.rect(cx-6,0,13,8,'wood1');s.ellipse(cx,8,6,5,'wood1')
    s.rect(cx-5,0,11,8,'wall1');s.ellipse(cx,8,5,4,'lamp')
    s.line(cx-3,9,cx-1,12,'wood2');s.line(cx+1,12,cx+3,9,'wood2')
    roof(s,cx-10,12,21,16,3,level)
    for xx in [cx-8,cx+7]:
        s.rect(xx,0,2,12,'wood2');s.rect(xx,0,2,2,'stone1')
    if level>=2:
        flower_box(s,cx-16,1,6);flower_box(s,cx+11,1,6)
    entrance(s,cx)
    return s


def trim(s):
    occupied=[(i%s.w,i//s.w) for i,p in enumerate(s.c.p) if p[3]]
    x0=min(x for x,y in occupied);x1=max(x for x,y in occupied)
    y0=min(y for x,y in occupied);y1=max(y for x,y in occupied)
    bottom=s.h-1-y1
    c=Canvas(x1-x0+1,y1-y0+1)
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): c.set(x-x0,y-y0,s.c.p[y*s.w+x])
    s.c=c;s.w=c.w;s.h=c.h
    s.door['x']-=x0
    for mouth in s.outlets: mouth['x']-=x0;mouth['y']-=bottom

def validate(s):
    colors={p for p in s.c.p if p[3]}
    assert len(colors)<=32 and {p[3] for p in s.c.p}<={0,255}
    assert any(p[3] for p in s.c.p[-s.w:])
    assert any(p[3] for p in s.c.p[:s.w])
    assert any(s.c.p[y*s.w][3] for y in range(s.h)) and any(s.c.p[y*s.w+s.w-1][3] for y in range(s.h))
    # No categorical emissive glass; the original warm lamp semantics remain exact.
    forbidden={RGB[k] for k in ['tech','magic','glassRed','glassGold','glassGreen','glassBlue','glassPurple']}
    assert not colors & forbidden
    d=s.door
    assert s.c.p[(s.h-1-3)*s.w+d['x']+1] == RGB['brass1']
    for mouth in s.outlets:
        assert mouth['y']==s.h
        for dx in [-1,0,1]: assert s.c.p[mouth['x']+dx] == RGB['stone2']
    return len(colors)

def sheet(sprites,cols,cell,scale,path):
    rows=(len(sprites)+cols-1)//cols
    c=Canvas(cols*cell[0],rows*cell[1],'linen')
    for i,s in enumerate(sprites):
        x=(i%cols)*cell[0]+(cell[0]-s.w)//2;y=(i//cols+1)*cell[1]-3-s.h
        c.blit(s.c,x,y)
    big=Canvas(c.w*scale,c.h*scale);big.blit(c,0,0,scale);big.save(path)

def main(review):
    out=ROOT/'Resources/Art/meadow/cottage';review.mkdir(parents=True,exist_ok=True)
    anchors={};catalog=[];labs=[];homes=[];halls=[]
    def save(name,s,**info):
        trim(s);colors=validate(s);s.c.save(out/(name+'.png'))
        anchors[name]={'door':s.door,'chimneys':s.outlets}
        catalog.append(dict(file=name+'.png',width=s.w,height=s.h,colors=colors,sha256=hashlib.sha256(s.c.png()).hexdigest(),**info))
    for field in FIELDS:
        for level in range(1,9):
            s=research(field,level);labs.append(s);save(f'buildings/building_{field}_{level}',s,field=field,level=level)
    for variant in range(8):
        for tall in [False,True]:
            s=home(variant,tall);homes.append(s);save(f'houses/house_{variant}_{"tall" if tall else "low"}',s,variant=variant,tall=tall)
    for level,(w,h) in enumerate(HALLS,1):
        s=hall(level,w,h);halls.append(s)
        for field in ['neutral']+FIELDS: save(f'landmarks/landmark_base_{field}_{level}',s,level=level)
    (out/'anchors.json').write_text(json.dumps(anchors,indent=2)+'\n')
    (review/'catalog.json').write_text(json.dumps(catalog,indent=2)+'\n')
    sheet(labs,8,(44,49),4,review/'research-4x.png')
    sheet(homes,8,(36,42),4,review/'homes-4x.png')
    sheet(halls,4,(96,72),3,review/'civic-3x.png')
    sheet([halls[i] for i in [0,3,7]],3,(96,72),4,review/'civic-1-4-8-4x.png')
    for level,s in enumerate(halls,1): s.c.save(review/'civic'/f'stage_{level}.png')
    silhouettes=[]
    for s in halls:
        outline=Sprite(s.w,s.h);outline.c.p=[RGB['wood0'] if p[3] else p for p in s.c.p]
        silhouettes.append(outline)
    sheet(silhouettes,4,(96,72),3,review/'civic-silhouettes-3x.png')
    sheet([labs[i*8+7] for i in range(6)],6,(44,48),6,review/'six-fields-6x.png')
    # This separate render never paints the boards. It is not a crop that hides
    # part of a building, so its silhouette really tests the architecture itself.
    unmarked=[]
    for field in FIELDS:
        for level in range(1,9):
            s=research(field,level,include_sign=False);trim(s);unmarked.append(s)
            s.c.save(review/'signless'/f'{field}_{level}.png')
    sheet(unmarked,8,(44,49),4,review/'signless-growth-4x.png')
    sheet([unmarked[i*8+7] for i in range(6)],6,(44,48),6,review/'signless-six-fields-6x.png')
    for s in unmarked: s.c.p=[RGB['wood0'] if p[3] else p for p in s.c.p]
    sheet(unmarked,8,(44,49),4,review/'silhouettes-4x.png')
    print(f'Authored {len(catalog)} cottage PNGs with shared materials and explicit door/chimney anchors.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--review',type=Path,default=ROOT/'docs/design-concepts/2026-12-12/cozy-civic-heart')
    main(parser.parse_args().review)
