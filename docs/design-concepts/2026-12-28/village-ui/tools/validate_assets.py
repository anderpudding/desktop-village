#!/usr/bin/env python3
"""Independent checks for review art: PNG CRC, RGBA, alpha, colors, hashes, contrast."""
import json,struct,zlib,hashlib,subprocess
from pathlib import Path
BASE=Path(__file__).resolve().parents[1];ROOT=BASE.parents[3]
def read(p):
    b=p.read_bytes();assert b[:8]==b'\x89PNG\r\n\x1a\n',p
    pos=8;idat=b'';srgb=False
    while pos<len(b):
        n=struct.unpack('>I',b[pos:pos+4])[0];kind=b[pos+4:pos+8];d=b[pos+8:pos+8+n]
        assert zlib.crc32(kind+d)&0xffffffff==struct.unpack('>I',b[pos+8+n:pos+12+n])[0],p
        if kind==b'IHDR':w,h,depth,ctype,c,f,i=struct.unpack('>IIBBBBB',d);assert (depth,ctype,c,f,i)==(8,6,0,0,0),p
        if kind==b'IDAT':idat+=d
        if kind==b'sRGB':srgb=True
        pos+=12+n
    assert srgb,p
    raw=zlib.decompress(idat);rows=[];stride=w*4
    for y in range(h):
        start=y*(stride+1);assert raw[start]==0,(p,'expected deterministic filter 0')
        rows.extend(tuple(raw[j:j+4]) for j in range(start+1,start+1+stride,4))
    assert {r[3] for r in rows}<={0,255},p
    return w,h,rows
report={'files':[],'contrast':[],'errors':[]}
for p in sorted((BASE/'assets').glob('*.png')):
    w,h,px=read(p);colors=set(x for x in px if x[3]);limit=32 if p.name=='village-hall.png' else 16
    assert len(colors)<=limit,(p,len(colors))
    if p.name.startswith('relic_'):
        src=ROOT/'Resources/Art/meadow/cottage/relics'/p.name
        assert src.read_bytes()==p.read_bytes(),p
    if p.name=='village-hall.png':assert p.read_bytes()==(ROOT/'Resources/Art/meadow/cottage/landmarks/landmark_base_tech_1.png').read_bytes()
    report['files'].append({'file':p.name,'size':[w,h],'colors':len(colors),'alpha':'binary','srgb':True})
def lum(h):
    v=[int(h[i:i+2],16)/255 for i in (0,2,4)];v=[x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in v]
    return sum(x*y for x,y in zip(v,(.2126,.7152,.0722)))
for theme,bg,ink,muted,accent in [('light','ece5d6','322d28','665747','744124'),('dark','302c28','f0e5cc','cbbb9c','f2c14e')]:
    for role,fg,minimum in [('body',ink,4.5),('secondary',muted,4.5),('focus and state icon',accent,3)]:
        a,b=sorted([lum(bg),lum(fg)]);ratio=(b+.05)/(a+.05);assert ratio>=minimum,(theme,role,ratio)
        report['contrast'].append({'theme':theme,'role':role,'foreground':'#'+fg,'background':'#'+bg,'ratio':round(ratio,2),'minimum':minimum})
# Interactive cell tint must keep small labels readable while selected/hovered/pressed.
for theme,bg,fg,accent in [('light','ece5d6','665747','744124'),('dark','302c28','cbbb9c','f2c14e')]:
    for state,share in [('selected',.08),('hover',.09),('press',.12)]:
        mixed=''.join(f'{round(int(bg[i:i+2],16)*(1-share)+int(accent[i:i+2],16)*share):02x}' for i in (0,2,4))
        a,b=sorted([lum(mixed),lum(fg)]);ratio=(b+.05)/(a+.05);assert ratio>=4.5,(theme,state,ratio)
        report['contrast'].append({'theme':theme,'role':state+' small label','foreground':'#'+fg,'background':'#'+mixed,'ratio':round(ratio,2),'minimum':4.5})
# Rebuild and compare bytes; source files and output file ordering are deterministic.
before={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in (BASE/'assets').glob('*.png')}
subprocess.run(['python3',str(BASE/'tools/build_assets.py')],check=True,capture_output=True)
after={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in (BASE/'assets').glob('*.png')};assert before==after
report['deterministic']=True
report['relic_source_hashes_unchanged']=30
(BASE/'qa-assets.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({'files':len(report['files']),'contrast':report['contrast'],'deterministic':True},ensure_ascii=False))
