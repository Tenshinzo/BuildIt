"""Schottertextur, kachelbar, ganz aus gerechneten Steinen: python3 tools/textures/gravel.py
Jeder Stein ist ein kantiger Brocken aus zufälligen Schnittflächen. Sie liegen übereinander wie geschüttet.
Ergebnis: gravel_a (Farbe), gravel_n (Normalen), gravel_o (R Umgebungsschatten, G Rauheit, B Höhe)."""
import numpy as np
from PIL import Image

N = 2048
TILE = 1.6                      # Meter
PX = N / TILE
r = np.random.default_rng(5)


def noise(cells, seed):
    """weiches, kachelbares Rauschen, 0 bis 1"""
    g = np.random.default_rng(seed).random((cells, cells))
    t = np.arange(N) * cells / N
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    j = (i + 1) % cells
    a = g[:, i] * (1 - f) + g[:, j] * f
    return a[i] * (1 - f)[:, None] + a[j] * f[:, None]


def blur(a, sigma):
    k = np.fft.fftfreq(N)
    g = np.exp(-2 * (np.pi * sigma * k) ** 2)
    return np.fft.ifft2(np.fft.fft2(a) * g[:, None] * g[None, :]).real


height = noise(40, 1) * 6 - 14
color = np.zeros((N, N, 3)) + np.array([0.20, 0.175, 0.145])
rough = np.zeros((N, N)) + 0.95
tones = np.array([[.47, .455, .43], [.40, .395, .39], [.55, .53, .49], [.35, .34, .335], [.50, .455, .40], [.43, .44, .455], [.60, .585, .555], [.44, .385, .33]])
odds = np.array([.23, .19, .14, .10, .11, .13, .05, .05])

COUNT = 9500
for k in range(COUNT):
    late = k / COUNT
    size = r.uniform(.011, .030) * PX * (1.0 if r.random() < .8 else .55)      # halber Durchmesser
    flat = r.uniform(.5, .85)
    R = int(size * 1.5) + 2
    y, x = np.mgrid[-R:R + 1, -R:R + 1].astype(float)
    turn = r.uniform(0, 2 * np.pi)
    long = r.uniform(1.0, 1.45)
    u = (x * np.cos(turn) + y * np.sin(turn)) / long
    v = -x * np.sin(turn) + y * np.cos(turn)
    top = np.full(x.shape, size * flat * r.uniform(.75, 1.0))
    top += u * r.uniform(-.25, .25) + v * r.uniform(-.25, .25)
    n = r.integers(7, 11)
    for a in np.linspace(0, 2 * np.pi, n, endpoint=False) + r.uniform(-.3, .3, n):       # Seiten und Schultern
        s = r.uniform(.8, 2.6)
        d = r.uniform(.78, 1.0) * size
        top = np.minimum(top, (d - (u * np.cos(a) + v * np.sin(a))) * s)
    bed = -size * r.uniform(.15, .55) + late * 7
    iy = (int(r.integers(N)) + np.arange(-R, R + 1)) % N
    ix = (int(r.integers(N)) + np.arange(-R, R + 1)) % N
    at = np.ix_(iy, ix)
    h = top + bed
    win = (top > 0) & (h > height[at])
    if not win.any():
        continue
    tone = tones[r.choice(8, p=odds)] * r.uniform(.82, 1.14) * r.uniform(.98, 1.02, 3)
    height[at] = np.where(win, h, height[at])
    color[at] = np.where(win[..., None], tone, color[at])
    rough[at] = np.where(win, r.uniform(.78, .94), rough[at])

fine = noise(1024, 11) * .5 + noise(512, 12) * .3 + noise(256, 13) * .2 - .5
height = blur(height, .8) + fine * 1.5
dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
nrm = np.stack([-dx, dy, np.ones_like(dx) * 1.15], -1)
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
ao = np.ones((N, N))
for s, w in ((5, .045), (14, .030), (34, .016)):
    ao -= np.clip(blur(height, s) - height, 0, None) * w
ao = np.clip(ao, .12, 1)
lo, hi = np.percentile(height, [.5, 99.7])
tall = np.clip((height - lo) / (hi - lo), 0, 1)
dust = np.clip(1.25 - tall * 1.6, 0, 1)[..., None] * .45
color = color * (1 - dust) + np.array([.30, .262, .215]) * dust
color *= (1 + fine * .55)[..., None] * (.55 + .45 * ao)[..., None]


def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f"textures/gravel_{name}.webp", quality=92, method=5)


save("a", color)
save("n", nrm * .5 + .5)
save("o", np.stack([ao, rough, tall], -1))
print("Höhe in m:", (hi - lo) / PX, "mittlere Farbe", color.mean((0, 1)))
