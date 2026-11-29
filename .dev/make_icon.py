"""The BattleText minimap icon: three lines of text rising up the icon, the newest lit.

Run from the addon folder: python -B .dev/make_icon.py media/BattleText-Icon.tga [preview folder]
(Pillow). It writes a 64x64 32-bit TGA, as the 1.12 client reads; with a
preview folder, two enlarged PNGs to look at. The look is ActionBars': a dark
round backdrop and the addons' orange."""
import sys
from PIL import Image, ImageDraw, ImageFilter

S = 256  # drawn at 4x, saved at 64x64
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.ellipse((6, 6, S - 6, S - 6), fill=(12, 10, 8, 235))

ORANGE, ORANGE_HI = (255, 158, 56), (255, 214, 150)
DIM, DIM_HI = (120, 92, 66), (170, 140, 110)
FADED, FADED_HI = (72, 58, 44), (100, 84, 68)
# Each line: left x, top y, length; the top one is the newest and lit.
LINES = ((96, 62, 104, ORANGE, ORANGE_HI), (72, 112, 96, DIM, DIM_HI), (52, 162, 84, FADED, FADED_HI))
HEIGHT = 30
for x, y, length, base, hi in LINES:
    d.rounded_rectangle((x - 3, y - 3, x + length + 3, y + HEIGHT + 3), radius=8, fill=(0, 0, 0, 255))
    d.rounded_rectangle((x, y, x + length, y + HEIGHT), radius=6, fill=base)
    d.rectangle((x + 6, y + 5, x + length - 6, y + 10), fill=hi)  # top shine
# An arrow up beside the lines: they scroll up.
d.polygon([(206, 86), (186, 116), (198, 116), (198, 150), (214, 150), (214, 116), (226, 116)], fill=(0, 0, 0, 255))
d.polygon([(206, 92), (191, 113), (201, 113), (201, 146), (211, 146), (211, 113), (221, 113)], fill=ORANGE)

# A soft glow behind the lit line, kept inside the round backdrop.
x, y, length = LINES[0][0], LINES[0][1], LINES[0][2]
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(glow).rectangle((x - 14, y - 14, x + length + 14, y + HEIGHT + 14), fill=(255, 158, 56, 110))
out = Image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10)), img)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).ellipse((6, 6, S - 6, S - 6), fill=255)
out.putalpha(Image.composite(out.getchannel("A"), Image.new("L", (S, S), 0), mask))

small = out.resize((64, 64), Image.LANCZOS)
small.save(sys.argv[1])
if len(sys.argv) < 3:
    sys.exit()
from pathlib import Path
out_dir = Path(sys.argv[2])
small.resize((256, 256), Image.NEAREST).save(out_dir / "preview_big.png")
# What the minimap shows: 20x20 on a grey map.
bg = Image.new("RGBA", (40, 40), (90, 110, 80, 255))
bg.alpha_composite(small.resize((20, 20), Image.LANCZOS), (10, 10))
bg.resize((160, 160), Image.NEAREST).save(out_dir / "preview_minimap.png")
