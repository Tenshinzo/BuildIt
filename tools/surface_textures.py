"""Macht aus Poly-Haven-Texturen (jpg, 2k: diff, nor_gl, arm) die gepackten Oberflächen in textures/build.
name_c.webp: Farbe, im Alpha die Verschattung. name_s.webp: Normale in RG, Rauheit in B, Zeichnung in A. So reichen zwei Texturzugriffe.
python3 tools/surface_textures.py <Ordner mit den Bildern>    Quellen und Lizenz: textures/build/QUELLEN.md"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "build")
SIDE = 1024
WANTED = {"rock_surface": "rock", "oak_veneer_01": "veneer", "seaside_rock": "shale"}
for source, name in WANTED.items():
    load = lambda k: Image.open(os.path.join(sys.argv[1], "%s_%s.jpg" % (source, k))).convert("RGB").resize((SIDE, SIDE), Image.LANCZOS)
    c, n, arm = load("diff"), load("nor_gl"), load("arm")
    a = np.asarray(c).astype(np.float32)
    # große Flecken abschwächen, damit sich nichts sichtbar wiederholt. Dreimal nebeneinander, damit der Rand stimmt
    w, h = c.size
    small = Image.new("RGB", (w * 3 // 4, h * 3 // 4))
    for i in range(9):
        small.paste(c.resize((w // 4, h // 4), Image.LANCZOS), (i % 3 * w // 4, i // 3 * h // 4))
    low = small.filter(ImageFilter.GaussianBlur(w // 4 * 0.07)).crop((w // 4, h // 4, w // 2, h // 2)).resize((w, h), Image.BICUBIC)
    low = np.asarray(low).astype(np.float32)
    flat = np.clip(a - 0.65 * (low - low.mean((0, 1))), 0, 255)
    r = np.asarray(arm).astype(np.float32)
    out = np.dstack([flat, r[..., 0]]).round().astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(here, name + "_c.webp"), quality=86, method=4, exact=True)
    g = flat @ np.array([0.30, 0.59, 0.11], np.float32)
    g = np.clip((g - g.mean()) / (g.std() * 6) + 0.5, 0, 1) * 255
    m = np.asarray(n)
    Image.fromarray(np.dstack([m[..., 0], m[..., 1], r[..., 1].round().astype(np.uint8), g.round().astype(np.uint8)]), "RGBA").save(os.path.join(here, name + "_s.webp"), quality=90, method=4, exact=True)
    l = np.where(flat / 255 < 0.04045, flat / 255 / 12.92, ((flat / 255 + 0.055) / 1.055) ** 2.4)
    print(name, "mittlere Helligkeit (linear) %.4f" % (l.mean((0, 1)) * [0.30, 0.59, 0.11]).sum(), [os.path.getsize(os.path.join(here, name + s)) // 1024 for s in ("_c.webp", "_s.webp")], "KB")
