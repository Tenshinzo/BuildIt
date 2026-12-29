"""Rechnet die Töne der Lieferzüge aus, ganz ohne Aufnahmen: train_whistle_0.wav, train_hiss_0.wav und train_loop.wav.
python3 tools/sound/zug.py"""
import os, wave
import numpy as np

RATE = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sounds")
rng = np.random.default_rng(8)


def band(n, low, high):
    """Rauschen, das nur zwischen zwei Frequenzen liegt, mit weichen Flanken. Ende und Anfang passen aneinander."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.rfft(rng.standard_normal(n))
    s *= 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def save(name, x, peak):
    x = (x / np.abs(x).max() * peak * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(x.tobytes())


# Dampfpfeife: zwei weiche Rufe, C-Dur-Sextakkord, ein Hauch Dampf dabei
def call(long):
    t = np.arange(int(RATE * (long + 0.5))) / RATE
    env = np.clip(t / 0.10, 0, 1) ** 1.5 * np.clip((long + 0.42 - t) / 0.42, 0, 1) ** 1.6
    glide = 1 - 0.05 * np.exp(-t / 0.05) - 0.03 * np.clip((t - long) / 0.42, 0, 1)
    x = np.zeros_like(t)
    for f, a in ((329.6, 1.0), (392.0, 0.85), (523.3, 0.7), (659.3, 0.28)):
        phase = 2 * np.pi * np.cumsum(f * glide * (1 + 0.0025 * np.sin(2 * np.pi * 5.2 * t + f))) / RATE
        x += a * (np.sin(phase) + 0.16 * np.sin(2 * phase) + 0.05 * np.sin(3 * phase))
    return (x + 0.35 * band(len(t), 700, 3200)) * env

save("train_whistle_0.wav", np.concatenate([call(0.28), np.zeros(int(RATE * 0.06)), call(0.95)]), 0.8)

# Abblasen beim Halten
t = np.arange(int(RATE * 2.2)) / RATE
save("train_hiss_0.wav", band(len(t), 900, 5200) * np.clip(t / 0.05, 0, 1) * np.exp(-t / 0.7), 0.7)

# Fahrt: vier Auspuffschläge je Umdrehung, der erste etwas kräftiger, dazu leises Rollen
n = int(RATE * 1.6)
x = 0.10 * band(n, 60, 260)
puff = band(n, 130, 1100)
t = np.arange(n) / RATE
for k in range(8):
    u = (t - k * 0.2) % 1.6
    x += (1.0 if k % 4 == 0 else 0.72) * puff * np.clip(u / 0.02, 0, 1) * np.exp(-u / 0.055)
save("train_loop.wav", x, 0.75)
