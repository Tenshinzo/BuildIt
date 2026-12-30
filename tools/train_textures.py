"""Rechnet die Texturen des Zuges aus: ein Blatt mit allen großen Flächen (Farbe, Normalen, Rauheit und Metall) und vier
kleine, kachelbare Strukturen (Guss, gebürstetes Metall, Kohle, Lack). Alles selbst gerechnet, ohne Bilder von außen.
Die Masken dafür (Rost, Ruß, Staub, Kratzer, Wasserläufer, Abstand zur Kante) entstehen hier und stecken fertig verrechnet im Blatt.
python3 tools/train_textures.py [Ordner für Vorschau]"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "textures", "train")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"      # klassische Schrift, steckt nur gerechnet im Blatt
W, H = 4096, 1152
rng = np.random.default_rng(1885)

## Name: x, y, Breite, Höhe in Bildpunkten und Größe in Metern. Dieselbe Liste steht in scripts/rolling_stock.gd.
SHEET = {
    "cab": (0, 0, 820, 563, 1.20, 0.98), "rear": (840, 0, 1160, 512, 2.56, 0.92), "backhead": (2020, 0, 560, 504, 1.00, 0.90),
    "number": (2600, 0, 512, 512, 0.32, 0.32), "deck": (3116, 0, 980, 1130, 2.40, 2.76),
    "sill": (0, 600, 1560, 60, 5.98, 0.23), "board": (0, 680, 1560, 124, 5.90, 0.42), "end": (0, 824, 640, 124, 2.30, 0.42),
    "gauge": (660, 824, 160, 160, 0.16, 0.16), "works": (840, 824, 160, 104, 0.26, 0.17),
}

A = np.full((H, W, 3), 0.08, np.float32)
Z = np.zeros((H, W), np.float32)             # Höhe in Metern
R = np.full((H, W), 0.5, np.float32)
M = np.zeros((H, W), np.float32)


def noise(h, w, scale, power=1.0, stretch=(1.0, 1.0)):
    """Weiches Rauschen 0..1, das an den Rändern zusammenpasst. scale: Größe der Flecken in Bildpunkten"""
    fy = np.fft.fftfreq(h)[:, None] * stretch[0]
    fx = np.fft.rfftfreq(w)[None, :] * stretch[1]
    f = np.sqrt(fx * fx + fy * fy)
    s = np.fft.rfft2(rng.standard_normal((h, w)))
    s *= 1.0 / (1.0 + (f * scale) ** 2) ** power
    x = np.fft.irfft2(s, (h, w))
    lo, hi = np.percentile(x, (1, 99))
    return np.clip((x - lo) / (hi - lo), 0, 1).astype(np.float32)


def blur(x, r):
    if r <= 0:
        return x
    h, w = x.shape
    p = int(r * 3) + 1
    y = np.pad(x, p, mode="edge")
    fy = np.fft.fftfreq(y.shape[0])[:, None]
    fx = np.fft.rfftfreq(y.shape[1])[None, :]
    y = np.fft.irfft2(np.fft.rfft2(y) * np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy)), y.shape)
    return y[p:p + h, p:p + w].astype(np.float32)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Panel:
    """Eine Fläche des Blatts. Alle Maße in Metern von links oben."""

    def __init__(self, name, color, rough, metal=0.0):
        self.x, self.y, self.w, self.h, self.mw, self.mh = SHEET[name]
        self.px = self.w / self.mw
        self.py = self.h / self.mh
        self.Y, self.X = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        self.X = (self.X + 0.5) / self.px
        self.Y = (self.Y + 0.5) / self.py
        s = (self.h, self.w)
        self.a = np.ones(s + (3,), np.float32) * np.array(color, np.float32)
        self.z = np.zeros(s, np.float32)
        self.r = np.full(s, rough, np.float32)
        self.m = np.full(s, metal, np.float32)
        self.near = np.zeros(s, np.float32)      # wo sich Schmutz fängt: an Nieten, Nähten und Kanten
        self.big = noise(*s, 90)
        self.mid = noise(*s, 22)
        self.fine = noise(*s, 4, 0.8)

    def paint(self, mask, color, rough=None, metal=None, lift=0.0):
        k = mask[..., None]
        self.a = self.a * (1 - k) + np.array(color, np.float32) * k
        if rough is not None:
            self.r = self.r * (1 - mask) + rough * mask
        if metal is not None:
            self.m = self.m * (1 - mask) + metal * mask
        self.z += mask * lift

    def rect(self, x0, y0, x1, y1, soft=0.0012, round_=0.0):
        """Abstand nach innen als Maske 0..1"""
        return step(-soft, soft, self.dist(x0, y0, x1, y1, round_))

    def dist(self, x0, y0, x1, y1, round_=0.0):
        qx = np.abs(self.X - (x0 + x1) / 2) - (x1 - x0) / 2 + round_
        qy = np.abs(self.Y - (y0 + y1) / 2) - (y1 - y0) / 2 + round_
        return round_ - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0)

    def line(self, x0, y0, x1, y1, wide, color, round_=0.05, rough=0.35, metal=0.0):
        """Zierlinie als Rahmen, leicht unruhig wie mit dem Pinsel gezogen und stellenweise abgerieben"""
        d = np.abs(self.dist(x0, y0, x1, y1, round_)) + (self.mid - 0.5) * 0.0012
        worn = step(0.10, 0.24, self.fine * 0.5 + self.mid * 0.5)
        self.paint((1 - step(wide * 0.5 - 0.0011, wide * 0.5 + 0.0011, d)) * worn, color, rough, metal, 0.0002)

    def seam(self, mask_d, wide=0.004, deep=0.0025):
        """Blechstoß: schmale Rille, daneben Schmutz. mask_d: Abstand zur Naht"""
        self.z -= np.exp(-(mask_d / (wide * 0.5)) ** 2) * deep
        self.near = np.maximum(self.near, np.exp(-mask_d / 0.012))

    def rivets(self, points, r=0.011, high=0.005):
        for x, y in points:
            x0, x1 = int((x - r * 4) * self.px), int((x + r * 4) * self.px) + 2
            y0, y1 = int((y - r * 4) * self.py), int((y + r * 4) * self.py) + 2
            s = np.s_[max(y0, 0):max(y1, 0), max(x0, 0):max(x1, 0)]
            if self.X[s].size == 0:
                continue
            d = np.hypot(self.X[s] - x, self.Y[s] - y)
            self.z[s] += np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)) * high
            self.near[s] = np.maximum(self.near[s], np.exp(-np.abs(d - r) / (r * 0.55)) * 0.95)

    def row(self, x0, y0, x1, y1, gap=0.075, **k):
        n = max(1, round(np.hypot(x1 - x0, y1 - y0) / gap))
        self.rivets([(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n + 1)], **k)

    def text(self, what, cx, cy, size, color, shade=None, rough=0.35, metal=0.0, lift=0.0004, wide=1.0):
        im = Image.new("L", (self.w * 2, self.h * 2), 0)
        f = ImageFont.truetype(FONT, int(size * self.py * 2))
        d = ImageDraw.Draw(im)
        gap = int(size * self.py * 2 * 0.06 * wide)
        full = sum(d.textlength(c, font=f) + gap for c in what) - gap
        x = cx * self.px * 2 - full / 2
        for c in what:
            d.text((x, cy * self.py * 2), c, font=f, fill=255, anchor="lm")
            x += d.textlength(c, font=f) + gap
        m = np.asarray(im.resize((self.w, self.h), Image.LANCZOS), np.float32) / 255
        worn = step(0.06, 0.20, self.fine * 0.5 + self.mid * 0.5)
        if shade is not None:                    # Schlagschatten der Schrift
            o = max(1, int(size * self.py * 0.06))
            self.paint(np.roll(m, (o, o), (0, 1)) * worn, shade, rough)
        self.paint(m * worn, color, rough, metal, lift)
        return m

    # --- Masken für Alter und Gebrauch ---

    def chips(self, edge, amount=0.5, base=(0.17, 0.16, 0.155), rust=True):
        """Abgeplatzter Lack nah an Kanten: erst Grundierung, in der Mitte blankes oder rostiges Blech. edge: Abstand zur Kante in Metern"""
        want = np.exp(-edge / 0.020) * 0.75 + np.exp(-edge / 0.12) * 0.22 + self.near * 0.12
        x = self.fine * 0.45 + self.mid * 0.55 + want * amount
        prime = step(0.98, 1.02, x)
        bare = step(1.05, 1.10, x)
        self.z -= prime * 0.0004
        self.paint(prime, base, 0.6, 0.0)
        self.paint(bare, (0.36, 0.17, 0.075) if rust else (0.55, 0.54, 0.52), 0.85 if rust else 0.38, 0.0 if rust else 0.9)
        return bare

    def rust(self, amount=0.5):
        """Rostfahnen, die unter Nieten und Nähten nach unten laufen"""
        src = np.clip(self.near * 1.2 - 0.35, 0, 1) * step(0.55, 0.80, self.mid)
        run = src.copy()
        fade = np.float32(np.exp(-1.0 / (0.075 * self.py)))
        for y in range(1, self.h):
            run[y] = np.maximum(run[y], run[y - 1] * fade)
        thin = noise(self.h, self.w, 9, 0.9, (0.10, 1.0))
        self.paint(np.clip(run * (0.35 + 0.65 * thin), 0, 1) * amount, (0.29, 0.13, 0.055), 0.82, 0.0)

    def streaks(self, amount=0.35, color=(0.50, 0.49, 0.45)):
        """Kalkige Wasserläufer von oben"""
        n = noise(self.h, self.w, 16, 1.2, (0.05, 1.0))
        k = step(0.66, 0.95, n) * np.clip(1.15 - self.Y / self.mh, 0, 1) * amount
        self.paint(k, color, 0.72)

    def grime(self, amount=0.6, color=(0.045, 0.040, 0.035)):
        """Dunkler Schmutz in allem, was tief liegt, und in großen Wolken"""
        self.paint(np.clip(self.near * 0.75 * (0.4 + self.mid) + step(0.55, 1.0, self.big) * 0.22, 0, 1) * amount, color, 0.75, 0.0)

    def dust(self, high, amount=0.5, color=(0.36, 0.31, 0.25)):
        """Heller Staub vom Gleis, unten am dichtesten"""
        k = np.exp(-(self.mh - self.Y) / high) * (0.45 + 0.75 * self.mid) * amount
        self.paint(np.clip(k, 0, 1), color, 0.90, 0.0)

    def soot(self, mask, amount=0.8):
        self.paint(np.clip(mask * (0.55 + 0.7 * self.big), 0, 1) * amount, (0.022, 0.021, 0.022), 0.88, 0.0)

    def scratches(self, count=60, long=0.10, light=0.07):
        count = count // 2
        im = Image.new("L", (self.w, self.h), 0)
        d = ImageDraw.Draw(im)
        for _ in range(count):
            x, y = rng.uniform(0, self.w), rng.uniform(0, self.h)
            a = rng.normal(0.0, 0.9)
            q = rng.uniform(0.2, 1.0) * long * self.px
            d.line((x, y, x + np.cos(a) * q, y + np.sin(a) * q), fill=int(rng.uniform(60, 200)), width=1)
        m = np.asarray(im, np.float32) / 255
        self.a = np.clip(self.a + m[..., None] * light, 0, 1)
        self.r = np.clip(self.r + m * 0.18, 0, 1)

    def coat(self, vary=0.10):
        """Lebendige Fläche: Lack ist nie überall gleich hell, glatt und eben"""
        self.a *= 1 + ((self.big - 0.5) * vary + (self.fine - 0.5) * vary * 0.35)[..., None]
        self.r = np.clip(self.r + (self.mid - 0.5) * 0.16 + (self.big - 0.5) * 0.14, 0.04, 1)
        self.z += blur(self.big, 14) * 0.0035 + (self.fine - 0.5) * 0.00012

    def edge(self):
        return np.minimum(np.minimum(self.X, self.mw - self.X), np.minimum(self.Y, self.mh - self.Y))

    def done(self):
        s = np.s_[self.y:self.y + self.h, self.x:self.x + self.w]
        A[s], Z[s], R[s], M[s] = np.clip(self.a, 0, 1), self.z, np.clip(self.r, 0.04, 1), np.clip(self.m, 0, 1)
        scale[s] = self.px
        # ein paar Bildpunkte über den Rand hinaus, damit beim Verkleinern nichts Fremdes hineinläuft
        for _ in range(6):
            y0, y1, x0, x1 = s[0].start, s[0].stop, s[1].start, s[1].stop
            for t in (A, Z, R, M, scale):
                if y0 > 0: t[y0 - 1, x0:x1] = t[y0, x0:x1]
                if y1 < H: t[y1, x0:x1] = t[y1 - 1, x0:x1]
                if x0 > 0: t[y0:y1, x0 - 1] = t[y0:y1, x0]
                if x1 < W: t[y0:y1, x1] = t[y0:y1, x1 - 1]
            s = np.s_[max(y0 - 1, 0):min(y1 + 1, H), max(x0 - 1, 0):min(x1 + 1, W)]


scale = np.full((H, W), 500, np.float32)
GREEN, DARK, RED, BLACK = (0.070, 0.225, 0.135), (0.030, 0.105, 0.065), (0.47, 0.050, 0.035), (0.10, 0.102, 0.107)
GOLD, CREAM = (0.83, 0.60, 0.25), (0.88, 0.80, 0.60)


def livery(p, x0, y0, x1, y1, left=-1.0, right=9.0):
    """Dunkler Rand, goldene Linie, feine cremefarbene Linie. Der Rand gilt nur zwischen left und right."""
    p.paint((1 - p.rect(x0, y0, x1, y1, 0.0015, 0.06)) * (p.X >= left) * (p.X < right), DARK, 0.32)
    p.line(x0, y0, x1, y1, 0.012, GOLD, 0.06, 0.30, 0.35)
    p.line(x0 + 0.018, y0 + 0.018, x1 - 0.018, y1 - 0.018, 0.0045, CREAM, 0.045)


# Führerhaus: glänzend schwarz, Goldschrift, unten vom Gleis eingestaubt
JET = (0.095, 0.097, 0.102)
p = Panel("cab", JET, 0.17)
p.line(0.055, 0.055, 1.145, 0.925, 0.006, GOLD, 0.05, 0.30, 0.35)
p.text("BUILDIT", 0.60, 0.33, 0.155, GOLD, (0.24, 0.022, 0.016), 0.28, 0.5, wide=1.6)
p.text("1", 0.60, 0.65, 0.26, GOLD, (0.24, 0.022, 0.016), 0.28, 0.5)
p.row(0.022, 0.022, 1.178, 0.022, 0.055, r=0.007, high=0.004); p.row(0.022, 0.958, 1.178, 0.958, 0.055, r=0.007, high=0.004)
p.coat(0.16); p.streaks(0.10); p.grime(0.35); p.rust(0.30); p.scratches(50, light=0.04); p.chips(p.edge(), 0.30); p.dust(0.14, 0.50)
p.done()

# Rückwand mit Nummer
p = Panel("rear", JET, 0.20)
p.text("1", 1.28, 0.47, 0.42, GOLD, (0.24, 0.022, 0.016), 0.28, 0.5)
p.row(0.03, 0.03, 2.53, 0.03, 0.06, r=0.007, high=0.004); p.row(0.03, 0.89, 2.53, 0.89, 0.06, r=0.007, high=0.004)
p.coat(0.16); p.streaks(0.22); p.grime(0.5); p.rust(0.45); p.scratches(70, light=0.05); p.chips(p.edge(), 0.40); p.dust(0.16, 0.6)
p.done()

# Rundes Nummernschild der Rauchkammer: rot, Ziffer und Perlrand erhaben
p = Panel("number", (0.44, 0.045, 0.030), 0.38)
r = np.hypot(p.X - 0.16, p.Y - 0.16)
p.paint(step(0.118, 0.121, r), (0.16, 0.155, 0.15), 0.42, 0.6, 0.003)
p.rivets([(0.16 + np.cos(a) * 0.137, 0.16 + np.sin(a) * 0.137) for a in np.arange(44) * np.pi / 22], 0.0052, 0.0035)
p.text("1", 0.16, 0.163, 0.155, (0.20, 0.19, 0.175), None, 0.40, 0.7, 0.004)
p.coat(0.2); p.grime(0.8); p.rust(0.5); p.scratches(20, light=0.05)
p.done()

# Stehkesselrückwand im Führerstand mit Feuertür
p = Panel("backhead", (0.125, 0.120, 0.117), 0.52, 0.1)
p.row(0.04, 0.04, 0.96, 0.04, 0.08); p.row(0.04, 0.10, 0.04, 0.86, 0.08); p.row(0.96, 0.10, 0.96, 0.86, 0.08)
for y in (0.20, 0.34):
    p.row(0.14, y, 0.86, y, 0.12, r=0.008)
d = p.dist(0.32, 0.50, 0.68, 0.78, 0.09)
p.z += step(-0.002, 0.004, d) * 0.016
p.seam(np.abs(p.X - 0.50) + (d < 0) * 1.0, 0.006, 0.010); p.near = np.maximum(p.near, np.exp(-np.abs(d) / 0.010))
p.coat(0.25)
p.paint(np.exp(-np.clip(-d, 0, 9) / 0.06) * (d < 0) * p.mid * 0.8, (0.23, 0.115, 0.065), 0.9, 0.0)
p.paint(np.exp(-(np.abs(p.X - 0.50) / 0.005) ** 2) * (d > 0.01), (1.0, 0.42, 0.10), 0.9)
p.grime(0.5); p.rust(0.7); p.soot(np.clip(p.Y - 0.35, 0, 1), 0.7); p.scratches(40, light=0.18)
p.done()

# Druckmesser
p = Panel("gauge", (0.90, 0.88, 0.80), 0.18)
r = np.hypot(p.X - 0.08, p.Y - 0.08)
a = np.arctan2(p.X - 0.08, -(p.Y - 0.08))
for i in range(13):
    t = (i / 12 - 0.5) * 4.4
    d = np.abs(np.angle(np.exp(1j * (a - t)))) * r
    p.paint((d < (0.0014 if i % 3 else 0.0022)) * (r > (0.053 if i % 3 else 0.047)) * (r < 0.064) * 1.0, (0.05, 0.05, 0.05))
p.paint((np.abs(np.angle(np.exp(1j * (a - 1.9)))) < 0.32) * (r > 0.057) * (r < 0.064) * 1.0, (0.65, 0.05, 0.04))
q = np.angle(np.exp(1j * (a - 0.75)))
p.paint((np.abs(q) * r < 0.0020) * (r < 0.056) * (np.cos(q) > 0) * 1.0 + (r < 0.007), (0.05, 0.05, 0.05))
p.paint(step(0.066, 0.068, r), (0.80, 0.58, 0.27), 0.25, 0.95)
p.paint(step(0.6, 1, p.big) * 0.3, (0.55, 0.47, 0.33))
p.done()

# Schilder aus Messing: erhabene Schrift auf dunklem Grund
for name, rows in (("works", [("BUILDIT", 0.054, 0.042), ("WORKS No. 1", 0.104, 0.025), ("2026", 0.137, 0.018)]),):
    p = Panel(name, (0.075, 0.018, 0.015), 0.5)
    rim = 1 - step(0.007, 0.009, p.dist(0.004, 0.004, p.mw - 0.004, p.mh - 0.004, 0.016))
    p.paint(np.clip(rim, 0, 1), (0.82, 0.60, 0.28), 0.24, 0.95, 0.003)
    for what, y, size in rows:
        p.text(what, p.mw / 2, y, size, (0.85, 0.63, 0.30), None, 0.22, 0.95, 0.003, 1.3)
    p.r = np.clip(p.r + (p.mid - 0.5) * 0.25, 0.1, 1)
    p.paint(step(0.62, 0.95, p.mid) * 0.35, (0.20, 0.13, 0.07), 0.7, 0.3)      # angelaufen
    p.done()

# Langträger des Wagens
p = Panel("sill", (0.115, 0.110, 0.108), 0.55)
p.row(0.05, 0.045, 5.93, 0.045, 0.14, r=0.012, high=0.006); p.row(0.05, 0.185, 5.93, 0.185, 0.14, r=0.012, high=0.006)
p.text("BUILDIT RAILWAY", 2.25, 0.118, 0.105, CREAM); p.text("10 t", 3.30, 0.118, 0.105, CREAM); p.text("No. 7", 4.00, 0.118, 0.105, CREAM)
p.coat(0.2); p.grime(0.7); p.rust(0.9); p.scratches(90); p.chips(p.edge(), 0.62); p.dust(0.08, 0.6)
p.done()


def planks(p, count, along_x, paint_, bare_amount, seed_shift=0.0):
    """Bretter mit Maserung, Ästen, Nägeln und abgeriebener Farbe. along_x: Die Bretter laufen von links nach rechts."""
    u, v, mu, mv = (p.X, p.Y, p.mw, p.mh) if along_x else (p.Y, p.X, p.mh, p.mw)
    wide = mv / count
    nr = np.clip((v / wide).astype(int), 0, count - 1)
    inside = v - nr * wide
    s = (0.06, 1.0) if along_x else (1.0, 0.06)                    # wenig Dämpfung quer zum Brett: feine, lange Fasern
    grain = noise(p.h, p.w, 5, 0.9, s)
    soft = noise(p.h, p.w, 26, 1.0, s)
    tint = rng.uniform(-0.12, 0.12, count).astype(np.float32)[nr]
    base = np.stack([0.40 + tint * 0.5, 0.315 + tint * 0.42, 0.225 + tint * 0.33], -1) * (0.62 + 0.42 * soft + 0.26 * grain)[..., None]
    grey = step(0.35, 0.8, p.big)[..., None] * 0.65                 # Wetter macht Holz grau
    base = base * (1 - grey) + (np.array([0.34, 0.325, 0.30], np.float32) * (0.65 + 0.55 * grain[..., None])) * grey
    p.a[:] = base
    p.z += (grain - 0.5) * 0.0022 + (soft - 0.5) * 0.0016
    p.r[:] = 0.78 - grain * 0.10
    edge = np.minimum(inside, wide - inside)
    if paint_ is not None:
        keep = step(bare_amount - 0.06, bare_amount + 0.06, p.mid * 0.45 + grain * 0.25 + p.big * 0.30 + np.clip(edge / 0.03, 0, 1) * 0.12)
        p.paint(keep, paint_, 0.55, 0.0, 0.0006)
    for y in range(count):
        c = (y + 0.5) * wide
        for q in np.arange(0.06, mu, (mu - 0.12) / max(2, round(mu / 0.9))):
            pts = [(q, c - wide * 0.27), (q, c + wide * 0.27)]
            p.rivets(pts if along_x else [(b, a) for a, b in pts], 0.007, 0.0015)
    p.z -= np.exp(-(edge / 0.0045) ** 2) * 0.008
    p.near = np.maximum(p.near, np.exp(-edge / 0.007))


p = Panel("board", CREAM, 0.7); planks(p, 2, True, (0.205, 0.066, 0.045), 0.40)
p.text("BUILDIT", 1.515, 0.215, 0.135, CREAM, None, 0.6, wide=1.0); p.text("No. 7", 4.375, 0.215, 0.15, CREAM, None, 0.6)
p.grime(0.7); p.rust(0.7); p.streaks(0.25); p.scratches(120, 0.2, 0.08); p.dust(0.08, 0.45); p.done()
p = Panel("end", CREAM, 0.7); planks(p, 2, True, (0.205, 0.066, 0.045), 0.42)
p.grime(0.7); p.rust(0.7); p.streaks(0.25); p.scratches(60, 0.2, 0.08); p.dust(0.08, 0.45); p.done()
p = Panel("deck", CREAM, 0.7); planks(p, 12, True, None, 0)
p.grime(0.9); p.rust(0.5); p.scratches(260, 0.35, 0.10)
p.paint(step(0.72, 0.95, noise(p.h, p.w, 60)) * 0.45, (0.06, 0.05, 0.04), 0.45); p.done()


def normal(z, px):
    dx = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) * 0.5 * px
    dy = (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * 0.5 * px
    n = np.stack([-dx, dy, np.ones_like(z)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def save(name, x, quality=93):
    im = Image.fromarray((np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8))
    im.save(os.path.join(OUT, name + ".webp"), quality=quality, method=5, exact=True)
    print(name, im.size, os.path.getsize(os.path.join(OUT, name + ".webp")) // 1024, "KB")
    if len(sys.argv) > 1:
        im.convert("RGB").save(os.path.join(sys.argv[1], name + ".png"))


os.makedirs(OUT, exist_ok=True)
hollow = np.clip((blur(Z, 7) - Z) * 110, 0, 1)                      # Verdeckung in Vertiefungen
save("sheet_a", A * (1 - hollow * 0.45)[..., None])
save("sheet_n", normal(Z, scale) * 0.5 + 0.5, 95)
save("sheet_o", np.stack([1 - hollow, R, M], -1), 95)

# Kachelbare Strukturen: Normale in Rot und Grün, Rauheit in Blau, dazu je eine Maske im Alphakanal
S = 1024


def tile(name, z, px, rough, mask):
    n = normal(z.astype(np.float32), px) * 0.5 + 0.5
    save(name, np.dstack([n[..., 0], n[..., 1], rough, mask]), 95)


a, b, c = noise(S, S, 3, 0.7), noise(S, S, 18), noise(S, S, 120)
pits = step(0.70, 0.90, noise(S, S, 7))
tile("cast", (a * 0.5 + b * 0.5) * 0.0020 - pits * 0.0014, 1000, 0.45 + a * 0.25 + pits * 0.2, step(0.45, 0.80, b * 0.55 + c * 0.45))            # Maske: Rost
brush = noise(S, S, 3, 0.7, (1.0, 0.03))
tile("brushed", brush * 0.00035 + c * 0.0006, 1000, 0.30 + brush * 0.35, step(0.50, 0.90, c * 0.6 + b * 0.4))                                      # Maske: angelaufen
tile("paint", a * 0.00016 + b * 0.0007 + c * 0.0018, 1000, 0.35 + c * 0.22 + b * 0.12, step(0.62, 0.70, a * 0.3 + b * 0.7))                           # Maske: abgeplatzt
best = np.full((S, S), 9.0, np.float32)                             # Kohle: gebrochene Flächen aus einem Zellmuster
second = best.copy()
lean = np.zeros((S, S), np.float32)
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
for _ in range(190):
    x, y = rng.uniform(0, 1, 2)
    dx, dy = (xx - x + 0.5) % 1 - 0.5, (yy - y + 0.5) % 1 - 0.5
    d = np.hypot(dx, dy)
    g = rng.uniform(-1, 1, 2)
    h = rng.uniform(0, 0.03) + dx * g[0] * 0.7 + dy * g[1] * 0.7
    first = d < best
    second = np.where(first, best, np.minimum(second, d))
    lean = np.where(first, h, lean)
    best = np.where(first, d, best)
gap = step(0.0, 0.016, second - best)
tile("coal", (lean + gap * 0.02) * 0.9 + a * 0.002, 1024 / 0.9, 0.30 + a * 0.35 + (1 - gap) * 0.3, gap)
