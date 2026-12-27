#!/usr/bin/env python3
"""Author 30 native relics on an integer grid; stage 1 does not wire them into the app.

No reference pixels, resampling, antialiasing, random numbers or timestamps enter
the assets. CoreText is used only by the companion Swift review-sheet renderer.
"""
import argparse
import hashlib
import json
import re
import struct
import subprocess
import tempfile
import textwrap
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_REVIEW = ROOT / 'docs/design-concepts/2026-12-26/relics'
DEFAULT_OUTPUT = ROOT / 'Resources/Art/meadow/cottage/relics'
CAPS = {'common': (11, 12), 'rare': (12, 16), 'epic': (13, 20), 'legendary': (13, 24)}
# Material ramps: shadow / base / upper-left highlight. Exact emission is separate.
HEX = {
    'o': '4c3740', 'b': '553c32', 'w': '7a4b2a', 'W': 'c59965',
    'd': '8f4e3d', 'c': 'ba714e', 'C': 'd79a67',
    's': 'c5b99f', 'p': 'ece5d6', 'P': 'fff4dc',
    't': 'ae7938', 'g': 'f2c14e', 'G': 'ffe39b',
    'v': '536a46', 'V': '809452', 'u': 'adb96b',
    'z': '436873', 'a': '72999e', 'A': 'aec3b9',
    'q': '535b5d', 'r': '797d7b', 'R': 'aaa89b',
    'h': '773f41', 'f': 'b65c4d', 'F': 'd49174',
    'l': 'ffd76a',
}
PALETTE = {key: tuple(bytes.fromhex(value))+(255,) for key, value in HEX.items()}
GROUPS = {
    'common': ['empty_box', 'screenshot_shell', 'untitled_pebble', 'twin_mirror',
               'tiny_seed', 'midnight_lantern', 'dawn_dew', 'sunday_picnic',
               'monday_mug', 'payday_coin', 'paper_boat', 'polaroid_frame',
               'cassette_tape', 'dust_bunny'],
    'rare': ['ancient_scroll', 'giants_burden', 'expedition_supplies', 'last_word_quill',
             'faded_album', 'treasure_chest', 'hoarders_wagon', 'moonlit_festival', 'time_capsule'],
    'epic': ['endless_manuscript', 'great_cleanup', 'dragons_hoard', 'leap_day_star', 'christmas_stocking'],
    'legendary': ['new_year_bell', 'friday_13th_phantom'],
}

# Every outline is specific to its named object. Rows run from top to ground.
PIXELS = {
    'empty_box': """
        .WW.....WW.
        WPPW...WPPW
        .WssWoWssW.
        ..WboooWW..
        W.WboooW.W.
        PWWWWWWWWsW
        .WPPWsssWw.
        .WPPWsssWw.
        .WWPWsssWw.
        ..wwwwwww..
    """,
    'screenshot_shell': """
        ....PP.....
        ..PPpPpP...
        .PpCPCPpP..
        PpCPpPCPpP.
        PpCPpPCpPsP
        PpCpPPCpPsp
        .pCPpPCPsp.
        ..pCpPCsp..
        ...pPppp...
        ....sss....
    """,
    'untitled_pebble': """
        .u........
        .Vu..PP...
        ..v.PPRR..
        .uvPRRRRq.
        ..vRRRrrrq
        .RRRRrrrqq
        ..rrrrqqq.
    """,
    'twin_mirror': """
        ..WW...WW..
        .WAAW.WAAW.
        WPAAW.WPAAW
        WAazW.WAazW
        WAazW.WAazW
        .WzzW.WzzW.
        ..WWw.wWW..
        ...wWwWw...
        .WWWWWWWWW.
        .WwWWWWWww.
        ..w.....w..
        .ww.....ww.
    """,
    'tiny_seed': """
        uV.....
        uVV..uu
        .VvVuuV
        ..vVVv.
        ...vV..
        ...v...
        ..WvW..
        .Wwwwb.
        Wwwwbbb
        .bbbbb.
    """,
    'midnight_lantern': """
        ..WW...
        .W..w..
        .W..w..
        ..ww...
        .WgWw..
        WWWWWw.
        .WAaw..
        .WAlw..
        .Wllw..
        .Wgcw..
        WWggWww
        .wwwww.
    """,
    'dawn_dew': """
        .....uu..
        ...uuVVv.
        ..uVv..a.
        .uVv..AAa
        .Vv...APa
        .Vv...Aaz
        .Vv....z.
        ..v......
        ..v..u...
        .uv.uV...
        ..vVv....
        ..vv.....
    """,
    'sunday_picnic': """
        ...WWW.....
        ..W...w....
        .W.....w...
        .W.....w...
        WWWWWWWWWW.
        WPfPfPfPpww
        .WfPfPfPpw.
        .WWWwWWwww.
        .WwWWwWwww.
        ..WWwWwww..
        ...wwwww...
    """,
    'monday_mug': """
        ..p...p...
        .P...p....
        ..p...p...
        ..p.......
        .PPPPPP...
        PddddddC..
        PCPpppccWo
        PCppppcc.o
        PCppppccWo
        PCppppccw.
        .Ccccccd..
        ..dddd....
    """,
    'payday_coin': """
        ..GG...
        .GGgg..
        GGgggt.
        GggGgtt
        GgGGgtt
        Gggtgtt
        Gggggtt
        .gggtt.
        .gttt..
        ..tt...
    """,
    'paper_boat': """
        .....P.....
        ....PPs....
        ...PPPss...
        ..PPPPsss..
        PPsPPPsssPP
        .PPsssssps.
        ..Pppppss..
        ...sssss...
    """,
    'polaroid_frame': """
        .PPPPPP.
        Ppppppps
        PAAAPaps
        PAAVVaps
        PVuVVvps
        PVVVvvps
        Pvvvvvps
        Ppppppps
        Ppppppps
        Ppppppps
        .ssssss.
    """,
    'cassette_tape': """
        .WWWWWWWWW.
        Wpppppppppw
        WpooPPPooow
        WpoWPPPWoow
        Wppsssssspw
        Wwwwpppwwww
        .wwwwwwwww.
    """,
    'dust_bunny': """
        ..RR.....
        .RPR..RR.
        .RPR..Rr.
        ..Rr.Rrr.
        .RPRRRrr.
        RRPRRRrrq
        RRRRoRorq
        .RRRRrrq.
        RRRRrrrqq
        .Rrrrrqq.
        ..rr.qq..
    """,
    'ancient_scroll': """
        .....W.....
        ....W.W....
        GWWWWWWWWWg
        .wPPPPPPPw.
        .wPpppppsw.
        .wPpppppsw.
        .wPpWpppsw.
        .wPpppppsw.
        .wPppppssw.
        .wPppppssw.
        .wPppppssw.
        .wPppppssw.
        .wPpppsssw.
        .wPPppsssw.
        ..WpppssW..
        ...wwwww...
    """,
    'giants_burden': """
        ....WW......
        ...WwwW.....
        ....ww......
        ..WWssWW....
        .WPPsWWsW...
        WPPsWsssWW..
        WPsWssssssW.
        PWWsssssssWw
        PsWssWssssWw
        PsWsssWsssww
        .WsWWssWwww.
        .WWssWWswww.
        ..wwwwwwww..
    """,
    'expedition_supplies': """
        ..FFFFF.....
        .FPfffhf....
        FPhfffhhf...
        FPhfffhhf.W.
        .Fffffhf.WwW
        WWWWWWWWWwwW
        WPPWWWWWWwwW
        WPwWWwwwWwwW
        WPwwWwwwWwwW
        WWWWWWWWWwwW
        WPwwWwwwWwwW
        WPwwWwwwWwwW
        WPwwWwwwWwww
        WWWWWWWWWww.
        .wwwwwwwww..
    """,
    'last_word_quill': """
        .......P
        ......PP
        .....PPs
        ....PPP.
        ...PPPs.
        ...PPs..
        ..PPps..
        ..PPs...
        ...s....
        ..s.....
        .WWW....
        .Wzz....
        WAAzz...
        WAazz...
        Wazzz...
        .qqq....
    """,
    'faded_album': """
        .PPPP.......
        PppppP.PPP..
        PAAapPppppPw
        PAVapPpAAapw
        PVVvpPpAVapw
        PvvvpPpVVvpw
        PppppPpvvvpw
        PppppPpppppw
        PppppPppppsw
        .PpppPpppsw.
        ..PppPppsw..
        ...Ppspsw...
    """,
    'treasure_chest': """
        ...GGGG.....
        .GGCCccgg...
        GGCCGcccggo.
        GCCCgcccgcwo
        GCCCgcccgwwt
        GGGGGGGGGGgt
        WcwWGGGWcwgt
        WcwWGoGWcwgt
        WcwWGtGWcwgt
        WcwWGGGWcwgt
        WcwWwwwWcwgt
        GGGGGGGGGGtt
        .tttttttttt.
    """,
    'hoarders_wagon': """
        ....WW......
        ...WPPw.....
        ...WPpw.....
        .WWwqqw.....
        WPPwqRw.....
        WppwwwwWW...
        .wwWFFfwWw..
        .WWWFffwWww.
        WWwwwwwWWww.
        .WWWWWWWWww.
        .WwwwwwwwwwW
        .Wwwwwwwwww.
        .WWWWWWWWww.
        ..qq...qq...
        .qWqq.qWqq..
        ..qq...qq...
    """,
    'moonlit_festival': """
        ......GG.
        .....Gg..
        .....G...
        ..WW.Gg..
        .WCCW.GG.
        WCCccW...
        WCococw..
        WCCcCcwo.
        .Wcccwo..
        ..Wcwo...
        ...wo....
        ...w.....
        ...w.....
        ...w.....
        ...w.....
        ..www....
    """,
    'time_capsule': """
        ....RRRR....
        ..RPPPRRr...
        .RPAARRRrq..
        RPARRRRrrrq.
        RARRRrrrqrq.
        .RRRrrrqqq..
        ..WwrrqqqW..
        .WWwwWwwWwb.
        WwwwWwwwbbbb
        .bbbbbbbbb..
    """,
    'endless_manuscript': """
        ...PPPPP....
        ..PPpppss...
        ...Ppppsss..
        ..PPPPPPPP..
        .PPpppppsss.
        PPpppppssss.
        .sssssssss..
        ...PPPPPPPP.
        ..PPpppppsss
        ..Ppppppssss
        .ssssssssss.
        .PPPPPPPPP..
        PPppppppsss.
        Pppppppssss.
        .ssssssssss.
        ...Ff.Ff....
        ..FhfFfhf...
        .ffffFffff..
        ..ssssssss..
    """,
    'great_cleanup': """
        ....WW.....
        ....Ww.....
        ....Ww.....
        ....Ww.....
        ....Ww.....
        ....Ww.....
        ....Ww.....
        ....Ww.....
        ...GGgg....
        ..GGgWgt...
        ..GgWggt...
        .GgWgWgtt..
        .GgWgWgtt..
        GgWgWgWttt.
        .GgWgWgtt..
        .....PPpps.
        ....PPpppss
        ....Ppppsss
        .....sssss.
    """,
    'dragons_hoard': """
        .......u.u...
        ......uVuV...
        ......uVVVu..
        .....VVuVVV..
        ..v..VVVVoVVu
        .vuv.VVVVVuuV
        vVuuVVVVVvPoo
        vVCCVVuVvoooo
        vVcccVVuVoFoo
        .vdcccVVVvoo.
        ..vddVVVVvv..
        ...vVVVVvv...
        ..VVVVVvvvv..
        .Vv.vVVvvv...
        Vv...vvv.v...
        .vGGggGgggG..
        GGgGggGggggt.
        .GgggggGggttt
    """,
    'leap_day_star': """
        ......G......
        .....GGg.....
        .....GGg.....
        ....GGggg....
        GGGGGGggggggt
        .GGGgggggggt.
        ..GGggggggt..
        ...Ggggggt...
        ..GGggggggt..
        ..Gggg.gggt..
        .Gggg...gggt.
        .Ggt.....gtt.
        .....Ww......
        .....Ww......
        .....Ww......
        .....Ww......
        .....Ww......
        .....Ww......
        ....wwww.....
    """,
    'christmas_stocking': """
        .WWWWWWW....
        .W.....w....
        .W....w.....
        .W..FFF.GG..
        .W..FgF.Gg..
        .W..FfFgggt.
        .W..PPPPPP..
        .W..Ppppps..
        .W..Ppppps..
        .W...Ffffh..
        .W...Ffffh..
        .W...Fffhh..
        .W...Fffhh..
        .W...Ffffh..
        .W...FffffF.
        .W...FffffhF
        .W...Fffffhh
        .W....Fffhhh
        .w.....hhhh.
        www.........
    """,
    'new_year_bell': """
        ......C......
        .....CCC.....
        ....CCCCc....
        ..CCCCccccc..
        CCCCccccccccc
        .WWWWWWWWWWW.
        .WP...w...Ww.
        .WP...w...Ww.
        .WP...w...Ww.
        .WP...w...Ww.
        .WP..GGg..Ww.
        .WP.GGggt.Ww.
        .WP.GGggt.Ww.
        .WP.GGggt.Ww.
        .WPGGgggttWw.
        .WPGGgggttWw.
        .WPGGGGGggWw.
        .WPGGGggttWw.
        .WP...t...Ww.
        .WP...t...Ww.
        .WP.......Ww.
        .WP.......Ww.
        .WWW......Ww.
        .wwww...wwww.
    """,
    'friday_13th_phantom': """
        ...WWWW.....
        ..WPPWWw....
        .WPPsWWww...
        .WPw...Www..
        WPPw....Wwww
        WPsw....Wwww
        WPs.....Wwww
        WPw....PPPww
        WPw...PPpppw
        WPw...Pppppw
        WPw..Ppoppopw
        WPw..Ppppppsw
        WPw..PpppPpsw
        WPw..Ppppppsw
        WPw..Ppppppsw
        WPw.PPpppppsw
        WPwPpPppppssw
        WPw.PPppppssw
        WPw..Ppppsssw
        WPw..Pppssssw
        WPw..Pss.pssw
        WWWw..ss..sww
        .wwww....www.
    """,
}


def catalog():
    source = (ROOT/'Sources/VillageCore/Relics.swift').read_text()
    constants = dict(re.findall(r'public static let (\w+) = "([^"]+)"', source))
    pattern = (r'Relic\(id:\s*(?:"([^"]+)"|(\w+)),\s*grade:\s*\.(\w+),'
               r'[\s\S]*?nameKo:\s*"([^"]+)",\s*nameEn:\s*"((?:\\.|[^"\\])*)"')
    records = {}
    for literal, identifier, grade, ko, en in re.findall(pattern, source):
        rid = literal or constants[identifier]
        records[rid] = dict(id=rid, grade=grade, nameKo=ko, nameEn=en.replace('\\"', '"'))
    if set(records) != set(PIXELS) or len(records) != 30:
        raise ValueError('Authored IDs must exactly match all 30 catalog relics.')
    return records


def sprite(rid):
    rows = textwrap.dedent(PIXELS[rid]).strip('\n').splitlines()
    width = max(map(len, rows)); height = len(rows)
    pixels = []
    for row in rows:
        for key in row.ljust(width, '.'):
            if key == '.': pixels.append((0, 0, 0, 0))
            elif key in PALETTE: pixels.append(PALETTE[key])
            else: raise ValueError(f'{rid}: unknown pixel key {key!r}')
    occupied = [(i % width, i // width) for i, p in enumerate(pixels) if p[3]]
    x0=min(x for x,y in occupied);x1=max(x for x,y in occupied)
    y0=min(y for x,y in occupied);y1=max(y for x,y in occupied)
    cropped = [pixels[y*width+x] for y in range(y0,y1+1) for x in range(x0,x1+1)]
    return x1-x0+1, y1-y0+1, cropped


def png(width, height, pixels):
    def chunk(kind, data):
        return struct.pack('>I', len(data))+kind+data+struct.pack('>I', zlib.crc32(kind+data)&0xffffffff)
    rows = b''.join(b'\0'+bytes(c for p in pixels[y*width:(y+1)*width] for c in p) for y in range(height))
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
            +chunk(b'sRGB', b'\0')+chunk(b'IDAT', zlib.compress(rows, 9))+chunk(b'IEND', b''))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument('--review', type=Path, default=DEFAULT_REVIEW)
    parser.add_argument('--no-sheets', action='store_true', help='Export native PNGs and catalog without the macOS label renderer.')
    args = parser.parse_args()
    entries = catalog(); records=[]
    args.output.mkdir(parents=True, exist_ok=True); args.review.mkdir(parents=True, exist_ok=True)
    for grade, ids in GROUPS.items():
        for rid in ids:
            entry=entries[rid]; assert entry['grade']==grade
            w,h,pixels=sprite(rid)
            if not (w<=CAPS[grade][0] and h<=CAPS[grade][1]):
                raise ValueError(f'{rid}: {w}x{h} exceeds {grade} cap {CAPS[grade]}')
            colors={p[:3] for p in pixels if p[3]}
            if len(colors)>14: raise ValueError(f'{rid}: {len(colors)} colors exceeds the material budget')
            data=png(w,h,pixels);filename=f'relic_{rid}.png'
            (args.output/filename).write_bytes(data)
            records.append(dict(**entry,file=filename,width=w,height=h,colors=len(colors),sha256=hashlib.sha256(data).hexdigest()))
    (args.review/'catalog.json').write_text(json.dumps(records,ensure_ascii=False,indent=2)+'\n')
    if not args.no_sheets:
        with tempfile.TemporaryDirectory(prefix='desktop-village-relic-sheet-') as tmp:
            subprocess.run(['xcrun','swift','-module-cache-path',str(Path(tmp)/'modules'),
                            str(Path(__file__).with_name('render_relic_sheets.swift')),
                            str(args.review/'catalog.json'),str(args.output),str(args.review)],check=True)
    print(f'Authored {len(records)} deterministic relic PNGs; review: {args.review}')


if __name__ == '__main__':
    main()
