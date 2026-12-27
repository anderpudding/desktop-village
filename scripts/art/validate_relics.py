#!/usr/bin/env python3
"""Independently decode the exported relic PNGs; never import the authoring script."""
import argparse
import hashlib
import json
import re
import struct
import zlib
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
CAPS={'common':(11,12),'rare':(12,16),'epic':(13,20),'legendary':(13,24)}


def require(condition,message):
    if not condition: raise ValueError(message)


def read_png(path):
    data=path.read_bytes()
    require(data[:8]==b'\x89PNG\r\n\x1a\n',f'{path}: not PNG')
    offset=8;chunks={}
    while offset<len(data):
        require(offset+12<=len(data),f'{path}: truncated chunk')
        count=struct.unpack('>I',data[offset:offset+4])[0]
        require(offset+12+count<=len(data),f'{path}: truncated chunk payload')
        kind=data[offset+4:offset+8];payload=data[offset+8:offset+8+count]
        crc=struct.unpack('>I',data[offset+8+count:offset+12+count])[0]
        require(zlib.crc32(kind+payload)&0xffffffff==crc,f'{path}: CRC mismatch')
        chunks.setdefault(kind,[]).append(payload);offset+=12+count
        if kind==b'IEND': break
    require(offset==len(data) and b'IEND' in chunks,f'{path}: missing IEND or trailing bytes')
    require(len(chunks.get(b'IHDR',[]))==1,f'{path}: invalid IHDR')
    w,h,depth,kind,compression,filtering,interlace=struct.unpack('>IIBBBBB',chunks[b'IHDR'][0])
    require(w>0 and h>0 and (depth,kind,compression,filtering,interlace)==(8,6,0,0,0),f'{path}: expected noninterlaced RGBA8')
    require(chunks.get(b'sRGB')==[b'\x00'],f'{path}: expected sRGB perceptual intent')
    raw=zlib.decompress(b''.join(chunks[b'IDAT']));stride=w*4
    require(len(raw)==h*(stride+1),f'{path}: unexpected decompressed size')
    previous=bytearray(stride);decoded=bytearray()
    def paeth(a,b,c):
        p=a+b-c;da,db,dc=abs(p-a),abs(p-b),abs(p-c)
        return a if da<=db and da<=dc else b if db<=dc else c
    for y in range(h):
        mode=raw[y*(stride+1)];row=bytearray(raw[y*(stride+1)+1:(y+1)*(stride+1)])
        require(mode<=4,f'{path}: unknown row filter')
        for i in range(stride):
            left=row[i-4] if i>=4 else 0;up=previous[i];corner=previous[i-4] if i>=4 else 0
            delta=0 if mode==0 else left if mode==1 else up if mode==2 else (left+up)//2 if mode==3 else paeth(left,up,corner)
            row[i]=(row[i]+delta)&255
        decoded.extend(row);previous=row
    pixels=[tuple(decoded[i:i+4]) for i in range(0,len(decoded),4)]
    return data,w,h,pixels


def catalog_grades():
    source=(ROOT/'Sources/VillageCore/Relics.swift').read_text()
    constants=dict(re.findall(r'public static let\s+(\w+)\s*=\s*"([^"]+)"',source))
    result={}
    for literal,symbol,grade in re.findall(r'Relic\(id:\s*(?:"([^"]+)"|(\w+)),\s*grade:\s*\.(\w+)',source):
        rid=literal or constants[symbol]
        require(rid not in result,f'duplicate catalog ID {rid}')
        result[rid]=grade
    require(len(result)==30,'Relics.swift must contain exactly 30 relics')
    return result


def light_colors():
    source=(ROOT/'Sources/VillageApp/Art/PixelCanvas.swift').read_text().split('enum Pal {',1)[1]
    values=re.findall(r'static let (?:lamp|fire|tealLight|magic|clockFace):\s*RGB\s*=\s*0x([a-fA-F0-9]{6})',source)
    glass=re.search(r'static let glass:\s*\[RGB\]\s*=\s*\[([^]]+)\]',source).group(1)
    values+=re.findall(r'0x([a-fA-F0-9]{6})',glass)
    require(len(values)==10,'Could not resolve all ten Pal.lights colors')
    return {tuple(bytes.fromhex(value)) for value in values}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--assets',type=Path,default=ROOT/'Resources/Art/meadow/cottage/relics')
    parser.add_argument('--report',type=Path,default=ROOT/'docs/design-concepts/2026-12-26/relics/validation.json')
    args=parser.parse_args();expected=catalog_grades();lights=light_colors()
    paths={p.name:p for p in args.assets.glob('*.png')}
    require(set(paths)=={f'relic_{rid}.png' for rid in expected},'Missing or unexpected relic PNG IDs')
    masks={};pictures={};records=[];emissive=[]
    allowed={'midnight_lantern':{(0xff,0xd7,0x6a)}}
    for rid,grade in sorted(expected.items()):
        path=paths[f'relic_{rid}.png'];data,w,h,pixels=read_png(path)
        require(w<=CAPS[grade][0] and h<=CAPS[grade][1],f'{rid}: {w}×{h} exceeds {grade} cap')
        require({p[3] for p in pixels}<={0,255},f'{rid}: nonbinary alpha')
        require(any(p[3] for p in pixels[-w:]),f'{rid}: empty ground row')
        require(any(p[3] for p in pixels[:w]),f'{rid}: empty top row')
        require(all(any(pixels[y*w+x][3] for y in range(h)) for x in [0,w-1]),f'{rid}: empty left/right border')
        colors={p[:3] for p in pixels if p[3]}
        require(len(colors)<=14,f'{rid}: {len(colors)} colors exceeds the approximate-12-color budget')
        mask=bytearray(13*24);picture=bytearray(13*24*4)
        for y in range(h):
            for x in range(w):
                p=pixels[y*w+x];i=(24-h+y)*13+(13-w)//2+x
                mask[i]=int(p[3]>0);picture[4*i:4*i+4]=bytes(p)
        mask=bytes(mask);picture=bytes(picture)
        require(mask not in masks,f'{rid} shares its silhouette with {masks.get(mask)}')
        require(picture not in pictures,f'{rid} shares its picture with {pictures.get(picture)}')
        masks[mask]=rid;pictures[picture]=rid
        emission=colors & lights
        require(emission<=allowed.get(rid,set()),f'{rid}: unexpected reserved light color {emission}')
        if emission:
            emissive.append(dict(id=rid,colors=sorted('#'+bytes(c).hex() for c in emission),
                                 pixels=sum(p[3]>0 and p[:3] in emission for p in pixels)))
        records.append(dict(id=rid,grade=grade,width=w,height=h,colors=len(colors),
                            sha256=hashlib.sha256(data).hexdigest(),silhouetteSHA256=hashlib.sha256(mask).hexdigest()))
    require({e['id'] for e in emissive}=={'midnight_lantern'},'The lantern flame must be the sole emissive relic')
    report=dict(relics=30,uniquePictures=len(pictures),uniqueSilhouettes=len(masks),
                catalogIDsMatch=True,gradeCaps=CAPS,gradeCounts={g:sum(v==g for v in expected.values()) for g in CAPS},
                sRGB=True,rgbaBits=8,binaryAlpha=True,tightBounds=True,groundContact=True,
                colorRange=[min(r['colors'] for r in records),max(r['colors'] for r in records)],
                emissiveRelics=emissive,records=records)
    args.report.parent.mkdir(parents=True,exist_ok=True)
    args.report.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print('Validated 30 relics: exact catalog IDs, grade caps, sRGB/RGBA8, CRC/filter decoding, binary alpha, tight bounds and ground contact.')
    print('Distinct pictures: 30. Distinct bottom-centered silhouettes: 30.')
    for entry in emissive: print(f"Light colors: {entry['id']} — {', '.join(entry['colors'])} ({entry['pixels']} pixels)")


if __name__=='__main__':
    main()
