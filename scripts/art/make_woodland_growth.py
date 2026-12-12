#!/usr/bin/env python3
"""Native 1px drawings for 6 x 8 research levels and temporary neutral civic halls.

Level 4 is the approved original, byte-for-byte. Other levels are authored from
architecture and equipment primitives, never resized versions of those PNGs.
"""
import hashlib
import json
from pathlib import Path
import sys

sys.dont_write_bytecode = True
from make_woodland_starter import Canvas, ROOT, ART, validate_and_write
from make_woodland_research import studio, archive, music_hall, workshop, guildhall, observatory, FONT, door, crate

REVIEW = ROOT / "docs/design-concepts/2026-12-10/woodland-growth"
CATEGORIES = ["art", "history", "music", "tech", "trade", "mystic"]
SIZES = {
    "art": [(16,16),(24,26),(32,36),(44,46),(44,52),(46,56),(48,60),(48,64)],
    "history": [(18,15),(26,23),(34,31),(46,42),(46,48),(48,53),(48,58),(48,62)],
    "music": [(14,18),(20,28),(28,40),(38,60),(40,60),(44,62),(46,63),(48,64)],
    "tech": [(18,18),(26,27),(36,38),(48,49),(48,53),(48,57),(48,61),(48,64)],
    "trade": [(20,14),(28,22),(38,31),(48,40),(48,46),(48,50),(48,55),(48,60)],
    "mystic": [(16,18),(24,29),(34,40),(48,56),(48,58),(48,60),(48,62),(48,64)],
}
HALL_SIZES = [(50,42),(62,56),(78,72),(90,90),(104,106),(106,108),(108,110),(110,112)]
STAGES = ["작업대", "오두막", "공방", "연구소", "증축", "전문관", "연구원", "대연구원"]
APPROVED = dict(zip(CATEGORIES, [studio, archive, music_hall, workshop, guildhall, observatory]))
FEATURES = {
    "art": ["야외 이젤과 작은 작업대", "지붕 아래 첫 작업실", "작은 색유리와 이젤", "높은 박공과 큰 색유리", "넓어진 채광 작업실", "복층 전시실과 옆창", "유리 지붕 채광실", "추가 전시 작품과 높은 전시실"],
    "history": ["두루마리를 펼친 탁자", "작은 기록 오두막", "돌기둥과 첫 기록 선반", "두루마리 문장과 회랑", "높은 보관실과 긴 기둥", "네 기둥과 복층 서고", "채광창과 확장 기록 선반", "넓은 석조 기단과 대형 서고"],
    "music": ["탁자 위 작은 종", "첫 목조 종집", "작은 종탑과 오르간", "다섯 파이프와 종탑", "넓어진 연주실과 긴 파이프", "두 보조 종탑 추가", "확장 파이프와 하부 장식띠", "아홉 파이프의 큰 음악당"],
    "tech": ["기어 작업대와 작은 계기", "굴뚝이 달린 첫 공방", "기어와 청록 실험 창", "황동 기어와 넓은 작업 창", "높은 실험실과 큰 기어", "이중 굴뚝과 상층 실험실", "지붕 위 정밀 기어 장치", "높은 복층 실험실과 금속 장식띠"],
    "trade": ["꾸러미와 상자 탁자", "차양이 달린 작은 교역소", "넓어진 상점과 두 상자", "넓은 차양과 물자 꾸러미", "높은 상점과 창고", "복층 창고와 추가 적재 공간", "지붕 하역 장치와 상자", "상층 채광실과 대형 물류관"],
    "mystic": ["작은 야외 망원경", "작은 돔의 첫 관측소", "확장 관측실과 창", "황동 망원경과 마법 유리", "높은 관측실과 상층 창", "보조 망원경과 돔의 관측 틈", "빛나는 별자리 관측 창", "보조 계기와 높은 대관측실"],
}


def roof(c, top, eave, left=0, right=None):
    right = c.w - 1 if right is None else right
    mid = (left + right) // 2
    c.roof([(left,eave),(left+3,eave-1),(mid,top),(mid+2,top+1),
            (right-3,eave-1),(right,eave),(right,eave+3),
            (right-4,eave+1),(mid,top+5),(left+4,eave+1),(left,eave+3)],
           [(left,eave),(left+3,eave),(mid,top)])


def scroll(c, cx, y, width=14):
    x = cx - width // 2
    c.poly([(x,y+1),(x+2,y),(x+width-3,y),(x+width-1,y+1),
            (x+width-1,y+4),(x+width-3,y+5),(x+2,y+5),(x,y+4)], "wall2", "wood1")
    c.rect(x+3,y+1,width-6,3,"wall1")
    for xx in (x+1,x+width-3):
        c.rect(xx,y+2,2,2,"wood3")
        c.set(xx,y+2,"wall2")


def gear(c, cx, cy, r=4):
    for y in range(cy-r,cy+r+1):
        for x in range(cx-r,cx+r+1):
            if (x-cx)**2+(y-cy)**2 <= r*r:
                c.set(x,y,"brass0" if x>cx else "brass1")
    for dx,dy in [(0,-1),(0,1),(-1,0),(1,0)]:
        c.rect(cx+dx*(r+1),cy+dy*(r+1),1 if dx else 2,2 if dx else 1,"brass1")
    c.rect(cx-1,cy-1,3,3,"wood0")


def easel(c, x, y, w=8, h=10):
    c.line(x+w//2,y,x,y+h-1,"wood0")
    c.line(x+w//2,y,x+w-1,y+h-1,"wood0")
    c.rect(x,y+2,w,h-4,"wood2")
    c.rect(x+1,y+3,w-2,h-6,"wall2")
    c.line(x+2,y+h-5,x+w//2,y+4,"moss2")
    c.rect(x+1,y+h-2,w,1,"wood3")


def glass(c, x, y, w, h, colors=False, cyan=False):
    c.rect(x,y,w,h,"wood0")
    c.rect(x+1,y+1,w-2,h-2,"tech" if cyan else "lamp")
    if colors:
        cols=["glassBlue","glassGold","glassGreen","glassPurple","glassRed"]
        for yy in range(y+1,y+h-1):
            for xx in range(x+1,x+w-1):
                c.set(xx,yy,cols[((xx-x-1)//max(2,(w-2)//3)+(yy-y-1)//max(3,(h-2)//2))%5])
    if w>=7:
        c.rect(x+w//2,y+1,1,h-2,"wood1")
    if h>=9:
        c.rect(x+1,y+h//2,w-2,1,"wood1")
    c.rect(x-1,y+h,w+2,1,"wood2")


def open_station(category,w,h):
    c=Canvas(w,h)
    c.rect(0,h-5,w,2,"wood0")
    c.rect(1,h-5,w-2,1,"wood3")
    for x in (2,w-4):
        c.rect(x,h-3,2,3,"wood1")
    if category=="art":
        easel(c,w//2-4,0,8,h-5)
        c.rect(w-4,h-9,3,3,"plum1")
    elif category=="history":
        scroll(c,w//2,0,min(14,w-2))
        c.rect(3,h-9,w-6,3,"wall2")
        c.rect(4,h-8,w-8,1,"wood3")
    elif category=="music":
        roof(c,0,4,2,w-3)
        c.rect(3,5,1,h-10,"wood1")
        c.rect(w-4,5,1,h-10,"wood1")
        c.poly([(w//2-1,6),(w//2+1,6),(w//2+3,h-7),(w//2-3,h-7)],"brass1","brass0")
        c.rect(w//2-3,h-7,7,1,"brass1")
    elif category=="tech":
        gear(c,w//2,5,4)
        c.rect(3,h-9,4,3,"wood1")
        c.rect(4,h-9,2,1,"tech")
    elif category=="trade":
        crate(c,6,0,8,8)
        crate(c,2,h-10,8,5)
        c.rect(12,h-9,5,4,"wall1")
        c.rect(14,h-9,1,4,"wood1")
    else:
        c.poly([(3,6),(w-4,0),(w-1,3),(6,9)],"brass0","wood0")
        c.line(4,6,w-4,1,"brass1")
        c.line(w-4,1,w-2,3,"glass2")
        c.line(w//2,8,w//2-3,h-6,"wood1")
        c.line(w//2,8,w//2+3,h-6,"wood1")
    return c


def basic_lodge(category,level,w,h):
    c=Canvas(w,h)
    eave=9 if level==2 else 13
    peak=0
    if category=="history":
        peak=5
    elif category=="tech":
        peak=4
        c.rect(w-7,0,3,eave+2,"stone1")
        c.rect(w-8,0,5,1,"stone2")
    c.stone_base(2,h-3,w-4,3)
    c.poly([(3,eave),(w//2,peak+2),(w-4,eave),(w-4,h-4),(3,h-4)],"wall1","wood0")
    c.rect(4,eave+2,max(2,w//3-4),h-eave-6,"wall2")
    for x in (3,w-4):
        c.rect(x,eave+2,1,h-eave-5,"wood1")
    roof(c,peak,eave)
    dw=5 if level==2 else 7
    dx=w//2-dw//2
    c.rect(dx,h-9,dw,7,"wood0")
    c.rect(dx+1,h-8,dw-2,6,"wood1")
    c.set(dx+dw-2,h-5,"brass1")
    if category=="art":
        glass(c,w//2-4,eave+2,8,7 if level==3 else 5,colors=level==3)
        easel(c,2,h-12,7,10)
    elif category=="history":
        scroll(c,w//2,0,min(16,w-6))
        for x in (5,w-8):
            c.rect(x,eave+3,2,h-eave-7,"stone2")
        c.rect(w//2-4,eave+4,8,4,"wood0")
        for x in range(w//2-3,w//2+3,2):
            c.rect(x,eave+5,1,2,"wall2")
    elif category=="tech":
        gear(c,w//2,eave+3,3)
        for x in (5,w-10):
            glass(c,x,h-12,5,6,cyan=True)
    elif category=="trade":
        c.rect(1,h-13,w-2,4,"wall2")
        for x in range(3,w-4,6):
            c.rect(x,h-13,3,4,"plum1")
        c.rect(0,h-9,w,1,"wood1")
        crate(c,2,h-7,6,5)
        crate(c,w-8,h-7,6,5)
    return c


def organ(c,x,y,w,h,pipes):
    c.rect(x,y,w,h,"wood0")
    spacing=max(2,(w-3)//pipes)
    for i in range(pipes):
        height=max(4,h-2-abs(i-(pipes-1)//2)*2)
        xx=x+2+i*spacing
        if xx+1>=x+w-1:
            break
        c.rect(xx,y+h-1-height,2,height,"brass0")
        c.rect(xx,y+h-1-height,1,height,"brass1")
        c.set(xx+1,y+h-height,"wood0")
    c.rect(x,y+h-1,w,1,"wood2")


def bell_loft(c,cx,y,w,h):
    x=cx-w//2
    c.rect(x,y+5,w,h-5,"wood0")
    c.rect(x+2,y+6,w-4,h-7,"glass0")
    roof(c,y,y+5,x-2,x+w+1)
    by=y+h-4
    c.rect(cx-1,y+7,2,max(1,by-y-7),"brass0")
    c.poly([(cx-2,by-3),(cx+1,by-3),(cx+3,by),(cx-3,by)],"brass1","brass0")
    c.rect(cx-3,by,7,1,"brass1")


def music_building(level,w,h):
    c=Canvas(w,h)
    eave=11 if level==2 else 18 if level==3 else 25
    loft_h=12 if level==2 else 17 if level==3 else 22
    loft_w=8 if level==2 else 10 if level==3 else 14
    c.stone_base(2,h-4,w-4,4)
    c.rect(3,eave,w-6,h-eave-4,"wood0")
    c.rect(5,eave+2,w-10,h-eave-7,"wall1")
    c.rect(6,eave+3,max(2,w//4),h-eave-8,"wall2")
    bell_loft(c,w//2,0,loft_w,loft_h)
    roof(c,eave-8,eave)
    if level>=6:
        # Two lower bell turrets add real silhouette growth along the wings.
        bell_loft(c,7,8,6,16)
        bell_loft(c,w-8,8,6,16)
    pipes=3 if level==2 else 5 if level<=5 else 7 if level<=7 else 9
    cabinet_w=w-12
    cabinet_h=max(8,h-eave-13)
    organ(c,6,eave+4,cabinet_w,cabinet_h,pipes)
    c.rect(w//2-3,h-10,7,8,"wood0")
    c.rect(w//2-2,h-9,5,7,"wood1")
    c.rect(w//2-1,h-8,3,3,"lamp")
    for x in (4,w-6):
        c.rect(x,h-17,2,5,"lamp")
    if level>=7:
        c.rect(4,h-7,w-8,1,"brass0")
        c.rect(4,h-6,w-8,1,"wood2")
    return c


def telescope(c,x,y,length):
    c.poly([(x,y+5),(x+length-4,y),(x+length-1,y+3),(x+3,y+8)],"brass0","wood0")
    c.line(x+1,y+5,x+length-4,y+1,"brass1")
    c.line(x+length-4,y+1,x+length-2,y+3,"glass2")


def mystic_building(level,w,h):
    c=Canvas(w,h)
    dome_bottom=12 if level==2 else 18 if level==3 else 25
    cy=4 if level<=3 else 5
    body_left=3 if level<=3 else 4
    c.stone_base(2,h-4,w-4,4)
    c.poly([(body_left,dome_bottom),(w-6,dome_bottom),(w-4,h-5),(body_left,h-5)],"wall1","wood0")
    c.rect(body_left+2,dome_bottom+2,max(3,w//3),h-dome_bottom-7,"wall2")
    for x in (body_left+1,w//2,w-5):
        c.rect(x,dome_bottom+1,1,h-dome_bottom-5,"wood1")
    c.poly([(0,dome_bottom),(3,cy+5),(w//3,cy),(w//2,cy-1),
            (w-10,cy+3),(w-5,cy+8),(w-3,dome_bottom),(0,dome_bottom)],"plum1","ink")
    c.poly([(3,dome_bottom-1),(5,cy+6),(w//3,cy+1),(w//2-2,cy),(w//3+1,dome_bottom-1)],"plum2")
    c.line(w//2,cy,w//2-2,dome_bottom-1,"brass0")
    c.rect(0,dome_bottom,w-2,2,"wood0")
    c.rect(1,dome_bottom,w-4,1,"brass1")
    c.rect(w//2-2,0,1,cy,"wood0")
    c.set(w//2-2,0,"brass1")
    telescope(c,w//2,2,w-w//2)
    if level>=6:
        # Roof slit and a second instrument, rather than simply a recolored dome.
        c.line(w//2+2,cy+1,w//2+5,dome_bottom-2,"glass2")
        telescope(c,3,dome_bottom-7,13)
    glass(c,body_left+3,h-20,7,10)
    c.rect(body_left+5,h-18,2,3,"magic")
    glass(c,w-13,h-20,7,10)
    if level>=5:
        c.rect(body_left+1,h-25,w-body_left-6,1,"wood2")
        c.line(body_left+1,dome_bottom+3,body_left+8,dome_bottom+12,"wood1")
        c.line(w-6,dome_bottom+3,w-13,dome_bottom+12,"wood1")
        if level<7:
            glass(c,w//2-4,dome_bottom+3,9,8)
            c.set(w//2,dome_bottom+5,"magic")
    if level>=7:
        glass(c,w//2-5,dome_bottom+4,11,10)
        c.line(w//2,dome_bottom+6,w//2,dome_bottom+11,"magic")
        c.line(w//2-2,dome_bottom+8,w//2+2,dome_bottom+8,"magic")
    door(c,w//2,h-12,10)
    if level>=5:
        c.rect(body_left+1,h-7,w-body_left-6,1,"brass0")
    if level>=8:
        for x in (body_left+2,w-10):
            c.rect(x,dome_bottom+5,3,5,"glass1")
            c.set(x+1,dome_bottom+6,"magic")
    return c


def mature_lodge(category,level,w,h):
    c=Canvas(w,h)
    eave=20 if category=="trade" else 23
    peak=0 if category in ("art","trade") else 7
    if category=="tech":
        for i,x in enumerate([w-9] if level<6 else [5,w-9]):
            y=0 if i==0 else 4
            c.rect(x,y,4,eave-y+2,"stone0")
            c.rect(x+1,y+1,2,eave-y,"stone1")
            c.rect(x-1,y,6,2,"stone2")
            c.rect(x,y+8,4,1,"brass0")
    c.stone_base(2,h-4,w-4,4)
    c.poly([(3,eave),(w//2,peak+3),(w-4,eave),(w-4,h-5),(3,h-5)],"wall1","wood0")
    c.rect(5,eave+2,w//3-2,h-eave-7,"wall2")
    c.rect(w-8,eave+2,3,h-eave-7,"wall0")
    for x in (4,w//3,2*w//3,w-5):
        c.rect(x,eave+1,1,h-eave-5,"wood1")
    roof(c,peak,eave)
    if level>=6:
        # Upper floor and masonry belt; new usable rooms, not color-only upgrades.
        c.rect(4,h-24,w-8,2,"wood1")
        c.rect(4,h-22,w-8,1,"wood3")
    if category=="art":
        glass(c,w//2-9,14,19,17,colors=True)
        if level>=6:
            glass(c,7,h-21,7,9,colors=True)
            glass(c,w-14,h-21,7,9,colors=True)
        easel(c,3,h-16,9,12)
        if level>=7:
            # A glazed roof lantern marks the institute's advanced atelier.
            c.poly([(w//2-4,5),(w//2,1),(w//2+5,5),(w//2+4,8),(w//2-4,8)],"glass1","wood0")
            c.line(w//2,2,w//2,7,"glass2")
        if level==8:
            c.rect(w-12,h-13,7,7,"wood0")
            c.rect(w-11,h-12,5,5,"wall2")
            c.rect(w-10,h-11,3,3,"plum2")
    elif category=="history":
        c.rect(w//2-2,4,5,5,"stone1")
        c.rect(w//2-1,4,2,4,"stone2")
        scroll(c,w//2,0,18 if level<7 else 24)
        xs=[6,w-10] if level==5 else [6,14,w-18,w-10]
        for x in xs:
            c.rect(x,eave+1,4,h-eave-6,"stone1")
            c.rect(x,eave+2,2,h-eave-8,"stone2")
            c.rect(x-1,eave,6,2,"wall2")
            c.rect(x-1,h-7,6,2,"stone2")
        for y in range(eave+4,h-15,5):
            c.rect(w//2-6,y,13,4,"wood0")
            for x in range(w//2-5,w//2+5,3):
                c.rect(x,y+1,2,2,"wall2")
        if level>=7:
            glass(c,w//2-4,13,9,7)
        if level==8:
            c.rect(3,h-10,w-6,2,"stone2")
    elif category=="tech":
        gear(c,w//2,22,5)
        for x in (7,w-16):
            glass(c,x,h-20,9,11,cyan=True)
        if level>=6:
            for x in (9,w-16):
                glass(c,x,eave+4,7,7,cyan=True)
        if level>=7:
            gear(c,w//2,7,5)
            c.rect(w//2,0,1,2,"brass1")
        if level==8:
            c.rect(3,h-7,w-6,1,"brass0")
            c.rect(3,h-6,w-6,1,"wood2")
    else:
        # The warehouse grows upward behind its shop awning and loading porch.
        glass(c,9,18,8,9)
        glass(c,w-17,18,8,9)
        ay=h-20
        c.poly([(1,ay+4),(5,ay),(w-6,ay),(w-2,ay+4),(w-2,ay+8),(1,ay+8)],"wall2","wood0")
        for x in range(7,w-6,10):
            c.poly([(x+2,ay+1),(x+5,ay+1),(x+4,ay+7),(x,ay+7)],"plum1")
        c.rect(1,ay+8,w-2,1,"wood2")
        for x in (4,w-5):
            c.rect(x,ay+9,1,h-ay-13,"wood0")
        crate(c,5,h-11,9,7)
        crate(c,w-14,h-11,9,7)
        if level>=6:
            crate(c,6,h-17,7,6)
        if level>=7:
            # Visible loading loft and pulley, kept physically attached to the ridge.
            c.rect(w//2-1,0,2,11,"wood0")
            c.rect(w//2,1,7,2,"wood2")
            c.rect(w//2+5,3,1,6,"brass0")
            crate(c,w//2+3,8,6,6)
        if level==8:
            glass(c,w//2-4,17,9,9)
    door(c,w//2,h-13,11)
    if category!="history":
        for x in (4,w-6):
            c.rect(x,h-18,2,4,"lamp")
    return c


def research(category,level):
    w,h=SIZES[category][level-1]
    if level==4:
        return APPROVED[category]()
    if level==1:
        return open_station(category,w,h)
    if category=="music":
        return music_building(level,w,h)
    if category=="mystic":
        return mystic_building(level,w,h)
    if level<=3:
        return basic_lodge(category,level,w,h)
    return mature_lodge(category,level,w,h)


def neutral_hall(stage):
    w,h=HALL_SIZES[stage-1]
    c=Canvas(w,h)
    cx=w//2
    peak=0 if stage==1 else h//3
    eave=peak+min(28,w//3)
    c.stone_base(5,h-7,w-10,6)
    if stage>=2:
        tw=min(27,max(12,w//4))
        x=cx-tw//2
        c.rect(x+2,9,tw-4,peak+9,"wood0")
        c.rect(x+4,10,tw-8,peak+6,"wall1")
        c.rect(x,8,tw,15,"wood0")
        c.rect(x+2,10,tw-4,10,"glass0" if stage>=3 else "wood1")
        c.rect(cx-3,12,7,8,"lamp")
        if stage>=3:
            c.rect(x+3,10,3,9,"glass1")
        c.poly([(x-3,8),(cx,1),(x+tw+2,8),(x+tw+2,10),(x-3,10)],"glass1" if stage>=3 else "moss1","wood0")
        c.line(x-1,8,cx,2,"glass2" if stage>=3 else "moss3")
        c.rect(cx,0,1,3,"brass1")
        c.rect(x-1,21,tw+2,3,"wood0")
        c.rect(x,21,tw,1,"wood3")
    c.poly([(6,eave),(cx,peak+2),(w-7,eave),(w-7,h-8),(6,h-8)],"wall1","wood0")
    c.rect(8,eave+2,w//4,h-eave-11,"wall2")
    c.rect(w-12,eave+2,4,h-eave-11,"wall0")
    for x in (7,w//3,2*w//3,w-8):
        c.rect(x,eave+2,2,h-eave-9,"wood1")
    roof(c,peak,eave)
    if stage>=3:
        ww=min(25,w//3)
        wy=eave-6
        glass(c,cx-ww//2,wy,ww,17)
        c.line(cx,wy+2,cx,wy+15,"wood1")
        c.line(cx,wy+10,cx-6,wy+4,"wood1")
        c.line(cx,wy+12,cx+7,wy+6,"wood1")
    for x in (12,w-21):
        glass(c,x,h-24,9,11)
    if stage>=5:
        for x in (11,w-20):
            glass(c,x,eave+4,9,10)
        c.rect(8,h-28,w-16,2,"wood1")
    if stage>=6:
        for x in (8,w-23):
            roof(c,h-37,h-30,x,x+14)
    door(c,cx,h-20,16)
    if stage>=2:
        roof(c,h-29,h-22,cx-18,cx+18)
        for x in (cx-15,cx+14):
            c.rect(x,h-19,2,15,"wood1")
    if stage>=7:
        for x in (10,w-14):
            c.rect(x,h-27,3,15,"wood0")
            c.rect(x+1,h-26,1,5,"lamp")
    c.stone_base(cx-15,h-4,31,2)
    c.stone_base(cx-18,h-2,37,2)
    return c


FONT.update({
    "1":["00100","01100","00100","00100","00100","00100","01110"],
    "2":["01110","10001","00001","00010","00100","01000","11111"],
    "3":["11110","00001","00001","01110","00001","00001","11110"],
    "4":["00010","00110","01010","10010","11111","00010","00010"],
    "5":["11111","10000","10000","11110","00001","00001","11110"],
    "6":["01110","10000","10000","11110","10001","10001","01110"],
    "7":["11111","00001","00010","00100","01000","01000","01000"],
    "8":["01110","10001","10001","01110","10001","10001","01110"],
})


def text(c,word,x,y,scale=1):
    for i,ch in enumerate(word):
        for yy,row in enumerate(FONT[ch]):
            for xx,bit in enumerate(row):
                if bit=="1":
                    c.rect(x+i*6*scale+xx*scale,y+yy*scale,scale,scale,"wall2")


def sheets(drawings,halls):
    small=Canvas(568,500)
    small.rect(0,0,small.w,small.h,(24,33,37,255))
    for col in range(8):
        text(small,str(col+1),56+col*64+29,4)
    for row,category in enumerate(CATEGORIES):
        y0=20+row*80
        text(small,category.upper(),3,y0+35)
        for col in range(8):
            x0=56+col*64
            for yy in range(y0,y0+76):
                for xx in range(x0,x0+60):
                    small.set(xx,yy,(36,49,50,255) if (xx//4+yy//4)%2 else (31,43,45,255))
            sprite=drawings[category][col]
            small.blit(sprite,x0+(60-sprite.w)//2,y0+69-sprite.h)
    small.save(REVIEW/"growth-1x.png")
    large=Canvas(small.w*3,small.h*3)
    large.blit(small,0,0,3)
    large.save(REVIEW/"growth-3x.png")
    for row,category in enumerate(CATEGORIES):
        strip=Canvas(512*3,80*3)
        strip.rect(0,0,strip.w,strip.h,(24,33,37,255))
        for col,sprite in enumerate(drawings[category]):
            strip.blit(sprite,(col*64+(60-sprite.w)//2)*3,(68-sprite.h)*3,3)
            text(strip,str(col+1),(col*64+27)*3,72*3,2)
        strip.save(REVIEW/f"{category}-growth-3x.png")
    hall_sheet=Canvas(8*120,128)
    hall_sheet.rect(0,0,hall_sheet.w,hall_sheet.h,(24,33,37,255))
    for col,hall in enumerate(halls):
        hall_sheet.blit(hall,col*120+(120-hall.w)//2,116-hall.h)
        text(hall_sheet,str(col+1),col*120+57,120)
    hall_sheet.save(REVIEW/"neutral-halls-1x.png")


def main():
    drawings={c:[research(c,level) for level in range(1,9)] for c in CATEGORIES}
    halls=[neutral_hall(stage) for stage in range(1,9)]
    assets=[]
    catalog=[]
    for category in CATEGORIES:
        prior=0
        for level,sprite in enumerate(drawings[category],1):
            name=f"buildings/building_{category}_{level}.png"
            if level==4:
                assert (ART/name).read_bytes()==sprite.png(), f"Preserve approved {category} level 4"
            pixels=sum(p[3]==255 for p in sprite.p)
            assert pixels>prior, (category,level,pixels,prior)
            prior=pixels
            assets.append((name,sprite,(48,64)))
            catalog.append({"category":category,"level":level,"stage":STAGES[level-1],"feature":FEATURES[category][level-1],"width":sprite.w,"height":sprite.h,"opaque_pixels":pixels,"file":name})
    for stage,hall in enumerate(halls,1):
        assets.append((f"landmarks/landmark_base_neutral_{stage}.png",hall,(110,112)))
        for category in CATEGORIES:
            lab=drawings[category][min(8,stage+1)-1]
            assert hall.w>lab.w and hall.h>lab.h
            assert hall.w*hall.h*10>=lab.w*lab.h*15
    validate_and_write(assets,review=REVIEW)
    sheets(drawings,halls)
    (REVIEW/"catalog.json").write_text(json.dumps(catalog,ensure_ascii=False,indent=2)+"\n")
    template=(Path(__file__).parent/"templates/woodland-growth-preview.html").read_text()
    (REVIEW/"preview.html").write_text(template.replace("__CATALOG__",json.dumps(catalog,ensure_ascii=False)))
    print(f"PASS: {len(catalog)} research PNGs, 8 neutral support halls, 6 approved level-4 images unchanged")
    for category in CATEGORIES:
        print(category,[(s.w,s.h,sum(p[3]==255 for p in s.p)) for s in drawings[category]])


if __name__=="__main__":
    main()
