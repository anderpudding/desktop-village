#!/usr/bin/env python3
"""Read back exported PNG bytes, including all civic aliases and cottage variants."""
import json, struct, zlib, argparse
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
parser=argparse.ArgumentParser()
parser.add_argument('edition',nargs='?',choices=['woodland-v2','skyline'],default='woodland-v2')
parser.add_argument('--report',type=Path)
args=parser.parse_args()
edition=args.edition
root=ROOT/'Resources/Art/meadow'/edition
review='woodland-skyline' if edition=='skyline' else edition
records=[]
for path in sorted(root.rglob('*.png')):
    data=path.read_bytes(); off=8; chunks={}
    assert data[:8]==b'\x89PNG\r\n\x1a\n', path
    while off<len(data):
        n=struct.unpack('>I',data[off:off+4])[0]
        kind=data[off+4:off+8]; payload=data[off+8:off+8+n]
        crc=struct.unpack('>I',data[off+8+n:off+12+n])[0]
        assert zlib.crc32(kind+payload)&0xffffffff==crc, path
        chunks[kind]=chunks.get(kind,b'')+payload; off+=12+n
    w,h,depth,color,*_=struct.unpack('>IIBBBBB',chunks[b'IHDR'])
    assert (depth,color)==(8,6) and b'sRGB' in chunks, path
    raw=zlib.decompress(chunks[b'IDAT']); pixels=[]
    for y in range(h):
        row=raw[y*(w*4+1):(y+1)*(w*4+1)]
        assert row[0]==0, path
        pixels.extend(tuple(row[i:i+4]) for i in range(1,len(row),4))
    assert {p[3] for p in pixels}<={0,255}, path
    colors={p[:3] for p in pixels if p[3]}
    assert len(colors)<=32, path
    cap=(48,64) if 'buildings' in path.parts else ((32,40) if edition=='skyline' else (14,24)) if 'houses' in path.parts else (110,112)
    assert w<=cap[0] and h<=cap[1], path
    assert any(p[3] for p in pixels[-w:]) and any(p[3] for p in pixels[:w]), path
    assert any(pixels[y*w][3] for y in range(h)) and any(pixels[y*w+w-1][3] for y in range(h)), path
    records.append(dict(file=str(path.relative_to(root)),width=w,height=h,colors=len(colors)))
assert len(records)==(120 if edition=='skyline' else 110)
report=args.report or ROOT/f'docs/design-concepts/2026-12-10/{review}/asset-validation.json'
report.write_text(json.dumps(records,indent=2)+'\n')
print(f'Validated {len(records)} PNGs: dimensions, binary alpha, <=32 colors, sRGB, CRC and tight bounds.')
