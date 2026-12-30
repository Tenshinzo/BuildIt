"""Kachelbares 3D-Rauschen für die Wolken, 64 Schichten zu 64 x 64 als 8 x 8 Felder: python3 tools/textures/clouds.py
R: Form (Perlin mit Worley, gibt runde Ballen), G: feine Ränder (Worley), B: wo überhaupt Wolken sind (weich und grob)."""
import struct
import zlib
import numpy as np

N = 64
P = (np.arange(N) + 0.5) / N
Z, Y, X = np.meshgrid(P, P, P, indexing="ij")


def perlin(cells, seed):
    g = np.random.default_rng(seed).normal(size=(cells, cells, cells, 3))
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    q = np.stack([Z, Y, X], -1) * cells
    i = np.floor(q).astype(int)
    f = q - i
    w = f ** 3 * (f * (f * 6 - 15) + 10)
    out = 0
    for c in np.ndindex(2, 2, 2):
        k = (i + c) % cells
        d = (g[k[..., 0], k[..., 1], k[..., 2]] * (f - c)).sum(-1)
        out = out + d * np.prod(np.where(np.array(c) == 1, w, 1 - w), -1)
    return out


def worley(cells, seed):
    p = np.random.default_rng(seed).random((cells, cells, cells, 3))
    q = np.stack([Z, Y, X], -1) * cells
    i = np.floor(q).astype(int)
    best = np.full(X.shape, 9.0)
    for c in np.ndindex(3, 3, 3):
        k = i + np.array(c) - 1
        m = k % cells
        best = np.minimum(best, ((k + p[m[..., 0], m[..., 1], m[..., 2]] - q) ** 2).sum(-1))
    return 1 - np.clip(np.sqrt(best), 0, 1)


def even(a):
    """auf 0 bis 1 spreizen, die äußersten Werte abgeschnitten"""
    lo, hi = np.percentile(a, [0.5, 99.5])
    return np.clip((a - lo) / (hi - lo), 0, 1)


soft = even(perlin(4, 1) + 0.5 * perlin(8, 2) + 0.25 * perlin(16, 3))
balls = even(0.625 * worley(4, 4) + 0.25 * worley(8, 5) + 0.125 * worley(16, 6))
shape = even(soft * 0.55 + balls * 0.65)
edge = even(0.6 * worley(5, 7) + 0.3 * worley(10, 8) + 0.1 * worley(20, 9))
where = even(perlin(3, 10) + 0.45 * perlin(6, 11))
v = (np.stack([shape, edge, where], -1) * 255 + 0.5).astype(np.uint8)
sheet = v.reshape(8, 8, N, N, 3).transpose(0, 2, 1, 3, 4).reshape(8 * N, 8 * N, 3)


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


rows = b"".join(b"\0" + r.tobytes() for r in sheet)
with open("textures/clouds.png", "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 8 * N, 8 * N, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
