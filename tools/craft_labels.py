"""Zeichnet textures/craft/labels.webp: Aufkleber für Werkzeuge. Alpha 0: Dort bleibt die Farbe des Gehäuses.
python3 tools/craft_labels.py    Die Felder stehen auch in scripts/tool_details.gd."""
import os
from PIL import Image, ImageDraw, ImageFont
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
S = 4
im = Image.new("RGBA", (512 * S, 512 * S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
font = lambda n, s: ImageFont.truetype(os.path.join(here, "fonts", n), s * S)
LILITA, BARLOW = "LilitaOne-Regular.ttf", "BarlowSemiCondensed-Medium.ttf"
WHITE, DARK, YELLOW = (236, 234, 226, 255), (22, 23, 26, 255), (242, 178, 20, 255)
b = lambda *q: [v * S for v in q]
t = lambda x, y, s, f, z, c, a="lm": d.text((x * S, y * S), s, font=font(f, z), fill=c, anchor=a)

# 1 Schriftzug, 0..320 x 0..96
t(12, 50, "BuildIt", LILITA, 88, WHITE)
# 2 Typenschild, 0..256 x 104..232
d.rounded_rectangle(b(2, 106, 254, 230), 10 * S, fill=(188, 190, 192, 255))
d.rounded_rectangle(b(7, 111, 249, 225), 7 * S, outline=DARK, width=2 * S)
t(16, 128, "BuildIt", LILITA, 24, DARK)
t(240, 128, "18 V DC", BARLOW, 20, DARK, "rm")
d.line(b(14, 143, 242, 143), fill=DARK, width=S)
for i, (l, r) in enumerate((("No load speed", "5200 /min"), ("Blade / bit", "152 / 13 mm"), ("Serial no.", "0815 - 4711"))):
    t(16, 157 + i * 18, l, BARLOW, 16, DARK)
    t(240, 157 + i * 18, r, BARLOW, 16, DARK, "rm")
for i in range(46):
    if (i * 7 + i * i // 3) % 5 < 3:
        d.rectangle(b(16 + i * 3, 208, 17.6 + i * 3, 220), fill=DARK)
# 3 Warnschild, 264..512 x 104..232
d.rounded_rectangle(b(266, 106, 510, 230), 10 * S, fill=YELLOW)
d.rounded_rectangle(b(271, 111, 505, 225), 7 * S, outline=DARK, width=3 * S)
d.polygon(b(322, 126, 366, 206, 278, 206), fill=DARK)
d.polygon(b(322, 140, 354, 199, 290, 199), fill=YELLOW)
d.polygon(b(318, 156, 326, 156, 324, 180, 320, 180), fill=DARK)
d.ellipse(b(318, 184, 326, 192), fill=DARK)
t(376, 134, "WARNING", LILITA, 27, DARK)
for i, l in enumerate(("Keep fingers clear.", "Wear eye protection.", "Hit nails, not thumbs.")):
    t(376, 162 + i * 19, l, BARLOW, 15, DARK)
# 4 Skala der Bodenplatte, 0..512 x 240..280
for i in range(41):
    h = 26 if i % 10 == 0 else 18 if i % 5 == 0 else 11
    d.rectangle(b(16 + i * 12 - 1, 278 - h, 16 + i * 12 + 1, 278), fill=DARK)
    if i % 10 == 0 and i:
        t(16 + i * 12 - 4, 250, str(i // 10 * 5), BARLOW, 13, DARK, "rm")
# 5 Drehrichtung und Gänge, 0..160 x 288..368
for x, s in ((8, "1"), (60, "2"), (112, "3")):
    d.rounded_rectangle(b(x, 296, x + 40, 336), 6 * S, outline=WHITE, width=3 * S)
    t(x + 20, 316, s, LILITA, 28, WHITE, "mm")
t(80, 354, "SPEED", BARLOW, 18, WHITE, "mm")
# 6 Prägung im Hammerkopf, 168..424 x 288..368
t(296, 316, "BUILDIT", LILITA, 38, (12, 12, 13, 255), "mm")
t(296, 350, "FORGED  ·  500 g", BARLOW, 22, (12, 12, 13, 255), "mm")
# 7 Akku, 0..256 x 376..504
t(12, 420, "18 V", LILITA, 74, WHITE)
t(14, 478, "5.0 Ah  Li-Ion", BARLOW, 28, WHITE)
# 9 Ätzung im Sägeblatt, 264..512 x 376..504
t(388, 410, "BUILDIT", LILITA, 46, (12, 12, 13, 255), "mm")
d.line(b(300, 438, 476, 438), fill=(12, 12, 13, 255), width=2 * S)
t(388, 456, "TEMPERED STEEL", BARLOW, 24, (12, 12, 13, 255), "mm")
t(388, 482, "WARRANTED  ·  No. 7", BARLOW, 18, (12, 12, 13, 255), "mm")
# 8 Pfeil der Drehrichtung, 432..512 x 288..368
d.arc(b(444, 300, 500, 356), 200, 80, fill=WHITE, width=7 * S)
d.polygon(b(466, 342, 466, 368, 484, 355), fill=WHITE)
im = im.resize((512, 512), Image.LANCZOS)
im.save(os.path.join(here, "textures/craft/labels.webp"), quality=94, method=6, exact=True)
