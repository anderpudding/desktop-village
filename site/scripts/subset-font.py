"""Makes public/fonts/tucktown-pixel.woff2: Neo둥근모 with only the letters the site uses.

The Open Font License keeps the original's name for the original, so the subset gets its own.
Needs fonttools and brotli. Run it again when src/copy.ts gains new letters.
"""
import shutil
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

site = Path(__file__).resolve().parent.parent
source = site.parent / "Resources/Fonts/NeoDunggeunmo"
letters = {c for c in (site / "src/copy.ts").read_text("utf-8") if c.isprintable()} | {chr(c) for c in range(32, 127)}

font = TTFont(source / "neodgm.ttf")
options = subset.Options(flavor="woff2", layout_features=["*"], name_IDs=["*"], notdef_outline=True)
subsetter = subset.Subsetter(options)
subsetter.populate(unicodes=[ord(c) for c in letters])
subsetter.subset(font)
for record in font["name"].names:
    if record.nameID in (1, 3, 4, 16):
        record.string = "Tucktown Pixel"
    elif record.nameID == 6:
        record.string = "TucktownPixel"
out = site / "public/fonts"
out.mkdir(parents=True, exist_ok=True)
font.flavor = "woff2"
font.save(out / "tucktown-pixel.woff2")
shutil.copy(source / "LICENSE.txt", out / "LICENSE.txt")
(site / "src/font-charset.txt").write_text("".join(sorted(letters & {chr(c) for c in font.getBestCmap()})) + "\n", "utf-8")
