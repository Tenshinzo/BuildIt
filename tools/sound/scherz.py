"""Rechnet die Geräusche fürs Schubsen, fürs Funkgerät und fürs Schweißen aus und legt sie in sounds/ ab.

Reine Rechnung ohne Aufnahmen und ohne Zusatzpakete. Aufruf: python tools/sound/scherz.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 48000
OUT = Path(__file__).resolve().parents[2] / "sounds"


def noise(n, seed, hz):
    """Rauschen, oberhalb von hz zweimal gedämpft"""
    r = random.Random(seed)
    k = 1 - math.exp(-math.tau * hz / RATE)
    a = b = 0.0
    out = []
    for _ in range(n):
        a += (r.uniform(-1, 1) - a) * k
        b += (a - b) * k
        out.append(b)
    top = max(map(abs, out))
    return [v / top for v in out]


def glide(n, start, end, fall):
    """Ton, der von start nach end gleitet und dabei ausklingt"""
    phase, out = 0.0, []
    for i in range(n):
        t = i / RATE
        phase += math.tau * (end + (start - end) * math.exp(-t / 0.035)) / RATE
        out.append(math.sin(phase) * math.exp(-t / fall) * min(1.0, t / 0.002))
    return out


def save(name, x, peak=0.8, fade=True):
    n = len(x)
    end = int(0.02 * RATE)
    if fade:
        x = [v * min(1.0, i / 48, (n - 1 - i) / end) for i, v in enumerate(x)]
    top = max(map(abs, x))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", round(v / top * peak * 32767)) for v in x))


def main():
    for i in range(3):
        up = [1.0, 1.08, 0.94][i]
        # Schuss: weiches Plopp wie ein Korken, dahinter etwas Luft
        n = int(0.26 * RATE)
        body, air = glide(n, 520 * up, 150 * up, 0.05), noise(n, i, 1500)
        save(f"shove_shot_{i}", [b + 0.40 * a * math.exp(-k / RATE / 0.06) for k, (b, a) in enumerate(zip(body, air))])
        # Treffer: Schaumball, gummiartig nach oben federnd
        n = int(0.30 * RATE)
        body, soft = glide(n, 130 * up, 235 * up, 0.075), noise(n, 10 + i, 700)
        save(f"shove_hit_{i}", [b + 0.55 * a * math.exp(-k / RATE / 0.025) for k, (b, a) in enumerate(zip(body, soft))])
        # Hammer auf Helm: kurz, hölzern und hohl
        n = int(0.28 * RATE)
        low, mid, tap = glide(n, 330 * up, 290 * up, 0.055), glide(n, 720 * up, 700 * up, 0.022), noise(n, 20 + i, 1800)
        save(f"bonk_{i}", [a + 0.35 * b + 0.25 * c * math.exp(-k / RATE / 0.008) for k, (a, b, c) in enumerate(zip(low, mid, tap))])
    # Funk geht auf und zu: kurzes, dumpfes Rauschen mit einem Klick
    for name, long, click in (("radio_on", 0.07, 0.0), ("radio_off", 0.11, 0.075)):
        n = int(long * RATE)
        hiss = noise(n, 31, 2400)
        save(f"{name}_0", [0.5 * h + math.sin(math.tau * 900 * k / RATE) * math.exp(-max(0.0, k / RATE - click) / 0.006) * (k / RATE >= click) for k, h in enumerate(hiss)])

    # Schweißen: weiches Brutzeln über einem leisen Brummen, nahtlos als Schleife
    n, over = int(2.4 * RATE), int(0.2 * RATE)
    r = random.Random(77)
    hiss, body = noise(n + over, 41, 5200), noise(n + over, 42, 900)
    level, goal, x = 0.5, 0.5, []
    for i in range(n + over):
        if i % 380 == 0:                    # das Knistern schwankt unregelmäßig, etwa 125 mal je Sekunde
            goal = r.uniform(0.25, 1.0) ** 1.5
        level += (goal - level) * 0.012
        t = i / RATE
        x.append(hiss[i] * level * 0.75 + body[i] * 0.5 + 0.10 * math.sin(math.tau * 100 * t) + 0.05 * math.sin(math.tau * 200 * t))
    for i in range(over):                   # das Ende blendet in den Anfang über
        k = i / over
        x[i] = x[i] * math.sqrt(k) + x[n + i] * math.sqrt(1 - k)
    save("weld_loop", x[:n], 0.6, False)


if __name__ == "__main__":
    main()
