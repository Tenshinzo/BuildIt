"""Packt die beiden Marmorplatten (Farbkarten als jpg) in textures/build/marble.webp: helle Platte in R, dunkle in G, je nur die Helligkeit.
Die Farbe kommt im Shader dazu (Mats.WHITE_MARBLE, GREEN_MARBLE). python3 tools/marble_texture.py hell.jpg dunkel.jpg    Quellen: textures/build/QUELLEN.md"""
import os, sys
import numpy as np
from PIL import Image
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "build", "marble.webp")
SIDE = 2048
out = []
for path in sys.argv[1:3]:
    a = np.asarray(Image.open(path).convert("RGB").resize((SIDE, SIDE), Image.LANCZOS)).astype(np.float32) @ np.array([0.30, 0.59, 0.11], np.float32)
    seam = np.abs(a[:, 0] - a[:, -1]).mean(), np.abs(a[0] - a[-1]).mean(), np.abs(a[:, 1] - a[:, 0]).mean()
    if len(out) == 0:      # helle Platte: große Wolken abschwächen, sonst ist eine Fliese grau und die nächste weiß
        s = np.fft.fft2(a)
        f = np.hypot(np.fft.fftfreq(SIDE)[:, None], np.fft.fftfreq(SIDE)[None]) * SIDE
        low = np.fft.ifft2(s * np.exp(-(f / 2.2) ** 2)).real
        a = a - 0.7 * (low - low.mean())
    lo, hi = np.percentile(a, (0.4, 99.6))
    a = np.clip((a - lo) / (hi - lo), 0, 1)
    print(os.path.basename(path), "Naht links/rechts %.1f oben/unten %.1f, normal %.1f, Mittel %.2f" % (*seam, a.mean()))
    out.append((a * 255).round().astype(np.uint8))
Image.fromarray(np.dstack([out[0], out[1], out[0]])).save(here, quality=88, method=5)
print(os.path.getsize(here) // 1024, "KB")
