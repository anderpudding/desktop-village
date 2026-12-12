#!/usr/bin/env python3
"""Independently read the authored PNGs and their runtime door/roof manifest."""
import hashlib
import itertools
import json
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'Resources/Art/meadow/cottage'
REVIEW = ROOT / 'docs/design-concepts/2026-12-12/cozy-civic-heart'
FIELDS = ['art', 'history', 'music', 'tech', 'trade', 'mystic']


def read(path):
    data = path.read_bytes()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', path
    off, chunks = 8, {}
    while off < len(data):
        n = struct.unpack('>I', data[off:off+4])[0]
        kind, payload = data[off+4:off+8], data[off+8:off+8+n]
        crc = struct.unpack('>I', data[off+8+n:off+12+n])[0]
        assert zlib.crc32(kind+payload) & 0xffffffff == crc, path
        chunks[kind] = chunks.get(kind, b'') + payload
        off += 12+n
    w, h, depth, color, compression, filtering, interlace = struct.unpack('>IIBBBBB', chunks[b'IHDR'])
    assert (depth, color, compression, filtering, interlace) == (8, 6, 0, 0, 0), path
    assert b'sRGB' in chunks, path
    raw = zlib.decompress(chunks[b'IDAT'])
    assert len(raw) == h*(w*4+1), path
    pixels = []
    for y in range(h):
        row = raw[y*(w*4+1):(y+1)*(w*4+1)]
        assert row[0] == 0, path  # The authoring encoder deliberately uses filter 0.
        pixels.extend(tuple(row[i:i+4]) for i in range(1, len(row), 4))
    return data, w, h, pixels


def main():
    anchors = json.loads((ART/'anchors.json').read_text())
    catalog = {r['file']: r for r in json.loads((REVIEW/'catalog.json').read_text())}
    roof = {(0x8f, 0x4e, 0x3d), (0xba, 0x71, 0x4e), (0xd7, 0x9a, 0x67)}
    forbidden = {tuple(bytes.fromhex(c)) for c in ['5ef2d6', 'ff78f0', 'ff6b6b', 'ffd166', '3fc79a', '4cb4e8', 'b06fe0']}
    records, decoded, mouths = [], {}, 0
    for path in sorted(ART.rglob('*.png')):
        name = str(path.relative_to(ART))
        data, w, h, pixels = read(path)
        colors = {p[:3] for p in pixels if p[3]}
        assert {p[3] for p in pixels} <= {0, 255} and len(colors) <= 32, name
        cap = (48, 64) if name.startswith('buildings/') else (32, 40) if name.startswith('houses/') else (110, 112)
        assert 0 < w <= cap[0] and 0 < h <= cap[1], name
        assert any(p[3] for p in pixels[:w]) and any(p[3] for p in pixels[-w:]), name
        assert all(any(pixels[y*w+x][3] for y in range(h)) for x in [0, w-1]), name
        assert roof <= colors and not (forbidden & colors), name
        assert (0xea, 0xd0, 0xa4) in colors and (0xff, 0xd7, 0x6a) in colors, name
        sha = hashlib.sha256(data).hexdigest()
        assert (w, h, sha) == (catalog[name]['width'], catalog[name]['height'], catalog[name]['sha256']), name
        anchor = anchors[name[:-4]]
        d = anchor['door']
        assert d['height'] == 7 and d['rounded'] is True and 2 <= d['x'] < w-2, name
        def local(x, y):
            return pixels[(h-1-y)*w+x]
        assert local(d['x']+1, 3) == (0xd8, 0xb7, 0x7b, 255), name
        assert all(local(x, y)[3] == 255 for x in range(d['x']-2, d['x']+3) for y in range(7)), name
        for m in anchor['chimneys']:
            assert m['y'] == h and 1 <= m['x'] < w-1, name
            assert all(local(m['x']+dx, h-1) == (0xaa, 0xa8, 0x9b, 255) for dx in [-1, 0, 1]), name
            yy=h-1
            stone={(0x50,0x55,0x5d),(0x7b,0x7d,0x7d),(0xaa,0xa8,0x9b)}
            while yy>=0 and local(m['x'],yy)[:3] in stone: yy-=1
            assert yy>=0 and local(m['x'],yy)[3]==255, (name,'detached chimney')
            mouths += 1
        decoded[name] = (w, h, pixels, sha)
        records.append(dict(file=name, width=w, height=h, colors=len(colors), sha256=sha))
    assert len(records) == len(anchors) == len(catalog) == 120
    assert mouths == 19
    previous_catalog = {r['file']: r for r in json.loads((ROOT/'docs/design-concepts/2026-12-11/cozy-field-forms/catalog.json').read_text())}
    assert all(r['sha256'] == previous_catalog[r['file']]['sha256'] for r in records if not r['file'].startswith('landmarks/'))
    masks = set()
    for f in FIELDS:
        previous = (0, 0, 0)
        for level in range(1, 9):
            w, h, pixels, _ = decoded[f'buildings/building_{f}_{level}.png']
            area = sum(p[3] != 0 for p in pixels)
            assert w >= previous[0] and h >= previous[1] and area > previous[2], (f, level)
            previous = w, h, area
            if level == 8:
                masks.add((w, h, tuple(p[3] for p in pixels)))
    assert len(masks) == 6
    assert len({v[3] for k, v in decoded.items() if k.startswith('houses/')}) == 16
    civic_growth=[];previous_hall=(0,0,0)
    for level in range(1, 9):
        aliases = [decoded[f'landmarks/landmark_base_{f}_{level}.png'] for f in ['neutral']+FIELDS]
        assert len({a[3] for a in aliases}) == 1
        hw,hh,hpixels,_=aliases[0]
        area=sum(p[3]!=0 for p in hpixels)
        assert hw>previous_hall[0] and hh>previous_hall[1] and area>previous_hall[2], level
        assert abs(anchors[f'landmarks/landmark_base_neutral_{level}']['door']['x']-hw//2)<=1, level
        previous_hall=hw,hh,area
        civic_growth.append(dict(stage=level,width=hw,height=hh,opaqueArea=area))
        for f in FIELDS:
            w, h, *_ = decoded[f'buildings/building_{f}_{min(8, level+1)}.png']
            assert aliases[0][0] > w and aliases[0][1] > h
            assert hw*hh*10 >= w*h*15
    assert len({decoded[f'landmarks/landmark_base_neutral_{level}.png'][3] for level in range(1,9)})==8
    signless=[]
    for level in range(1,9):
        masks=[]
        for field in FIELDS:
            _,w,h,pixels=read(REVIEW/'signless'/f'{field}_{level}.png')
            masks.append({(x-w//2,h-1-y) for y in range(h) for x in range(w) if pixels[y*w+x][3]})
        overlaps=[len(a&b)/len(a|b) for a,b in itertools.combinations(masks,2)]
        # This is only a near-duplicate guard; semantic readability is reviewed visually.
        assert max(overlaps)<0.9, (level,max(overlaps))
        signless.append(dict(level=level,distinctMasks=len({frozenset(m) for m in masks}),
                             maximumPairIoU=round(max(overlaps),4),meanPairIoU=round(sum(overlaps)/15,4)))
    report = dict(pngs=120, research=48, homes=16, civicStages=8, civicAliases=56,
                  usableResearchDoors=48, usableHomeDoors=16, chimneyStates=mouths,
                  uniqueLateResearchSilhouettes=6, binaryAlpha=True, sRGB=True,
                  paletteLimit=32, sharedRoofPalette=True, monotonicResearchGrowth=True,
                  tightBounds=True, catalogHashesMatch=True, researchAndHousesUnchanged=True,
                  civicGrowth=civic_growth,uniqueCivicStages=8,centeredCivicDoors=True,
                  chimneysConnected=True,signlessSilhouettes=signless,records=records)
    (REVIEW/'asset-validation.json').write_text(json.dumps(report, indent=2)+'\n')
    print('Validated 120 cottage PNGs: CRC, sRGB, binary alpha, <=32 colors, tight bounds, shared palette, growth, doors, chimneys and catalog hashes.')


if __name__ == '__main__':
    main()
