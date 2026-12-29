#!/usr/bin/env python3
"""Rebuild review-only native PNG pieces and exact catalog/localization data. No app writes."""
from pathlib import Path
import json, re, struct, zlib, sys, shutil, hashlib
sys.dont_write_bytecode=True
OUT=Path(__file__).resolve().parents[1]
ROOT=OUT.parents[3]
A=OUT/'assets'; A.mkdir(exist_ok=True)
sys.path.insert(0,str(ROOT/'scripts/art'))
from make_cozy_cottages import Sprite, sign, FIELDS

def png(path,w,h,pixels):
    def chunk(k,d): return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d)&0xffffffff)
    raw=b''.join(b'\0'+bytes(sum(pixels[y*w:(y+1)*w],())) for y in range(h))
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+chunk(b'sRGB',b'\0')+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b''))
def col(h):return tuple(bytes.fromhex(h))+(255,)
for theme,paper,edge,cover,hi,lo in [('light','ece5d6','b8a17c','8f4e3d','d79a67','553c32'),('dark','302c28','6e5945','563a35','a97c54','171b22')]:
    # 32x32 nine-slice: 12px fixed corners, repeat the 8px centre.
    for kind in ('page','wood','cover'):
        p=[]
        for y in range(32):
            for x in range(32):
                d=min(x,y,31-x,31-y)
                c=paper if kind=='page' else ('7a4b2a' if kind=='wood' else cover)
                if d<2:c=lo
                elif d<4:c=hi if x<4 or y<4 else lo
                elif d<6:c=edge if kind=='page' else cover
                elif d==6:c=paper if kind=='page' else hi
                if kind=='page':
                    c=paper
                    if x==0 or y==0:c=hi
                    if x==31:c=edge
                    if y>=28:c=edge if y%2==0 else paper
                    if y==31:c=lo
                if kind=='cover':
                    c=cover
                    if d<1:c=lo
                    elif x<2 or y<2:c=hi
                    elif x>29 or y>29:c=lo
                if kind=='wood' and y in (5,8,24) and x%8 in (4,5,6):c=hi
                p.append(col(c) if not ((x<2 or x>29) and (y<2 or y>29)) else (0,0,0,0))
        png(A/f'{kind}-{theme}.png',32,32,p)
    ramp=['b8a17c','c5b99f','d8cbb2','ece5d6','d8cbb2','b8a17c','8d7053','7a4b2a'] if theme=='light' else ['6e5945','554737','413a31','302c28','302c28','29231e','201e1c','171b22']
    png(A/f'fold-{theme}.png',16,8,[col(ramp[min(x,15-x)]) for y in range(8) for x in range(16)])
    # Thickness: 4px high stripe repeats without any x seam.
    png(A/f'edge-{theme}.png',8,4,[col(paper if y==0 else edge if y<3 else lo) for y in range(4) for x in range(8)])
for f in FIELDS:
    s=Sprite(9,10);sign(s,1,0,f);(A/f'sign-{f}.png').write_bytes(s.c.png())

for name,rows in {'ready':['..........','......oo..','.....ooo..','..o.ooo...','.ooooo....','..ooo.....','...o......','..........','..........','..........'],'pause':['..........','..oo..oo..','..oo..oo..','..oo..oo..','..oo..oo..','..oo..oo..','..oo..oo..','..........','..........','..........'],'warning':['....oo....','...oooo...','...owwo...','..oowwoo..','..oowwoo..','.oooooooo.','.ooowwooo.','oooooooooo','..........','..........']}.items():
    for theme,ink in [('light','744124'),('dark','f2c14e')]:
        png(A/f'state-{name}-{theme}.png',10,10,[(col(ink) if c=='o' else col('ece5d6' if theme=='light' else '302c28') if c=='w' else (0,0,0,0)) for row in rows for c in row])
shutil.copyfile(ROOT/'Resources/Art/meadow/cottage/landmarks/landmark_base_tech_1.png',A/'village-hall.png')
# Parse only presentation fields. Never export acquisition conditions/chances.
src=(ROOT/'Sources/VillageCore/Relics.swift').read_text().replace('id: expeditionSupplyID,', 'id: "expedition_supplies",')
q=r'"((?:[^"\\]|\\.)*)"'
pat=r'Relic\(id: '+q+r', grade: \.(\w+),.*?nameKo: '+q+r', nameEn: '+q+r',\s*descKo: '+q+r',\s*descEn: '+q
items=[]
for m in re.finditer(pat,src,re.S):
    vals=[json.loads('"'+s+'"') if i!=1 else s for i,s in enumerate(m.groups())]
    id,g,nk,ne,dk,de=vals
    p=ROOT/f'Resources/Art/meadow/cottage/relics/relic_{id}.png'
    b=p.read_bytes();w,h=struct.unpack('>II',b[16:24]);shutil.copyfile(p,A/p.name)
    items.append(dict(id=id,grade=g,name=dict(ko=nk,en=ne),desc=dict(ko=dk,en=de),w=w,h=h))
assert len(items)==30,len(items)
grades=['common','rare','epic','legendary'];items.sort(key=lambda r:grades.index(r['grade']))
assert [sum(r['grade']==g for r in items) for g in grades]==[14,9,5,2]
l10n=(ROOT/'Sources/VillageCore/L10n.swift').read_text()
strings={}
for m in re.finditer(r'case \.(\w+):\s*\(\s*'+q+r',\s*'+q+r'\)',l10n):
    key,ko,en=m.groups()
    def dec(v):
        v=re.sub(r'\\u\{([0-9a-fA-F]+)\}',lambda m:chr(int(m[1],16)),v)
        return json.loads('"'+v+'"')
    strings[key]=dict(ko=dec(ko),en=dec(en))
(OUT/'data.js').write_text('window.REVIEW_DATA = '+json.dumps(dict(relics=items,strings=strings),ensure_ascii=False,indent=2)+';\n')
report={'native_files':len(list(A.glob('*.png'))),'catalog_count':len(items),'grade_counts':[14,9,5,2],'strings':len(strings),'hashes':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(A.glob('*.png'))}}
(OUT/'assets-manifest.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k!='hashes'}))
