"""Rechnet alle Geräusche des Spiels mit earshot aus und legt sie in sounds/ ab.

Einrichten und starten steht in tools/sound/README.md. Aufruf: python tools/sound/bauen.py [Name ...]
Ohne Namen entsteht alles neu. Gleiche Angaben ergeben mit derselben earshot-Version dieselben Dateien.
"""
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, sosfiltfilt

RATE = 48000
OUT = Path(__file__).resolve().parents[2] / "sounds"


def layer(sound, seed=0, **k):
    return {"sound": sound, "seed": seed, **k}


def render(name, layers, space="dry"):
    """Ein Rezept aus aufgenommenen Vorlagen, einkanalig."""
    from earshot import api
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "x.wav"
        api.make(recipe={"name": name, "says": name, "space": space, "layers": layers}, out=str(path))
        x, rate = sf.read(path)
    assert rate == RATE
    return x if x.ndim == 1 else x.mean(axis=1)


def fades(x, start=0.001, end=0.03):
    x = x.copy()
    a, b = max(1, int(start * RATE)), max(1, int(end * RATE))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def level(x, peak_db=-1.5):
    return x / max(np.abs(x).max(), 1e-9) * 10 ** (peak_db / 20)


def seam(x, overlap):
    """Das Ende in den Anfang blenden, damit eine Schleife keine Naht hat."""
    n = int(overlap * RATE)
    w = np.sin(np.linspace(0, np.pi / 2, n))
    y = x[:-n].copy()
    y[:n] = y[:n] * w + x[-n:] * w[::-1]
    return y


def join(parts, overlap):
    n = int(overlap * RATE)
    w = np.sin(np.linspace(0, np.pi / 2, n))
    y = parts[0]
    for p in parts[1:]:
        y = np.concatenate([y[:-n], y[-n:] * w[::-1] + p[:n] * w, p[n:]])
    return y


# --- Einzelne Geräusche: Name -> Fassungen, jede Fassung eine Liste von Schichten ---

ONE = {
    # Hammer auf Stein: Hammerkopf auf Beton, ein tiefer Körper, Splitter
    "hammer_stone": [[
        layer("hammer/drop", i % 4, cut=[0, 0.30], pitch=[-2, -1, -3, 0, -2, -1][i]),
        layer("land/concrete", i % 2, pitch=-5, lowpass=700, gain=-5),
        layer("break/rock", i % 3, cut=[0.12, 0.7], pitch=3, highpass=900, gain=-15, at=0.03),
    ] for i in range(6)],
    # Gefachplatten und Kalk: dumpfer, kaum Metall
    "hammer_panel": [[
        layer("land/wood", i % 3, cut=[0, 0.30], pitch=[-3, -1, -4, -2][i]),
        layer("hammer/drop", i, cut=[0, 0.12], lowpass=2600, gain=-7),
        layer("break/rock", i % 3, cut=[0.2, 0.6], pitch=5, highpass=1500, gain=-20, at=0.03),
    ] for i in range(4)],
    # Schiefer: heller, dünn
    "hammer_slate": [[
        layer("hammer/drop", i, cut=[0, 0.18], pitch=[4, 5, 3, 6][i], highpass=350),
        layer("break/rock", i % 3, cut=[0, 0.35], pitch=7, highpass=700, gain=-8),
        layer("knock/wood", i % 2, pitch=-3, gain=-9),
    ] for i in range(4)],
    # Ein Zug der Säge, Stoß (kräftig) und Rückzug (leise)
    "saw_push": [
        [layer("saw/wood", 1, cut=[0.02, 0.27])],
        [layer("saw/wood", 1, cut=[0.74, 1.02])],
        [layer("saw/wood", 3, cut=[0.02, 0.27])],
        [layer("saw/wood", 3, cut=[1.44, 1.76])],
    ],
    "saw_pull": [
        [layer("saw/wood", 1, cut=[0.36, 0.72])],
        [layer("saw/wood", 3, cut=[0.36, 0.72])],
        [layer("saw/wood", 1, cut=[1.08, 1.44])],
    ],
    # Japansäge: dünnes Blatt, schneidet auf Zug
    "japan_pull": [[layer("saw/wood", s, cut=c, pitch=3, highpass=450, lowpass=5200)] for s, c in
                   [(1, [0.02, 0.36]), (3, [0.02, 0.36]), (1, [0.72, 1.06])]],
    "japan_push": [[layer("saw/wood", s, cut=[0.36, 0.72], pitch=2, highpass=450, lowpass=4000)] for s in (1, 3)],
    # Elektrohammer und Presslufthammer: kurze Salve, das Material klingt aus hammer_* dazu
    "power_hit": [[
        layer("land/wood", (i + k) % 3, cut=[0, 0.09], pitch=1 + k % 2, lowpass=1500, gain=-2 * k, at=0.048 * k) for k in range(4)
    ] + [layer("drill/electric", 0, cut=[0.8, 1.05], pitch=-14, lowpass=1300, gain=-15, fade_out=0.1)] for i in range(3)],
    "jack_hit": [[
        layer("land/concrete", (i + k) % 2, cut=[0, 0.10], pitch=-4 + k % 2, lowpass=1100, gain=-1.3 * k, at=0.056 * k) for k in range(6)
    ] + [layer("jackhammer/burst", 0, cut=[0.5 + 0.3 * i, 0.82 + 0.3 * i], pitch=-5, lowpass=1300, gain=-10, fade_out=0.12)] for i in range(3)],
    # Jetpack: Zünden und Ausgehen. Das Brummen dazwischen baut jet_loop().
    "jet_start": [[
        layer("fire/whoosh", i, cut=[0, 1.1], pitch=-2, highpass=60, lowpass=2200, fade_out=0.6),
        layer("whoosh_big/swell", 0, pitch=-5, highpass=60, lowpass=700, gain=-7),
        layer("land/concrete", i % 2, pitch=-10, highpass=50, lowpass=260, gain=-10),
    ] for i in range(2)],
    "jet_stop": [[layer("whoosh/stick", i, pitch=-9, highpass=80, lowpass=900, fade_out=0.25)] for i in range(2)],
    # Die Schraube sitzt: letztes Quietschen aus der Aufnahme
    "screw_tight": [[layer("screwdriver/screw", s, cut=[1.92, 2.30], pitch=-3, lowpass=900, fade_out=0.15)] for s in range(3)],
    # Griff ins Lager
    "take_stone": [[
        layer("break/rock", i, cut=[0, 0.16], highpass=260, lowpass=5000),
        layer("step/stone", i % 2, cut=[0, 0.12], pitch=-3, highpass=200, gain=-4),
    ] for i in range(3)],
    "take_wood": [[
        layer("land/wood", i, cut=[0, 0.16], pitch=5, gain=-3),
        layer("knock/wood", i % 2, pitch=[-4, -2, -6][i]),
    ] for i in range(3)],
    "take_screws": [
        [layer("coins/handful", 0, cut=[0, 0.14], pitch=1, lowpass=8000)],
        [layer("coins/handful", 1, cut=[0.14, 0.32], pitch=2, lowpass=8000)],
        [layer("coins/handful", 0, cut=[0.10, 0.26], pitch=3, lowpass=8000)],
        [layer("coins/handful", 1, cut=[0, 0.12], pitch=-1, lowpass=8000)],
    ],
    # Glasscheibe: zerspringt am Boden (große Scheibe, daher tiefer), aufnehmen, abstellen
    "glass_break": [[
        layer("glass/break", [1, 0, 3, 2][i], cut=[0.04, 0.74], pitch=[-3, -4, -5, -2][i]),
        layer("break/glass", i, pitch=[-2, 0, -3, -1][i], gain=-4, at=0.01),
        layer("glass/break", [0, 1, 2, 3][i], cut=[0.2, 0.7], pitch=2, highpass=1500, gain=-12, at=[0.42, 0.50, 0.38, 0.46][i]),
        layer("land/concrete", i % 2, pitch=-3, lowpass=500, gain=-11),
    ] for i in range(4)],
    "take_glass": [[
        layer("glass/tap", i, pitch=[-9, -7][i], gain=-3),
        layer("cloth/rustle", i, cut=[0.06, 0.32], lowpass=6000, gain=-9),
    ] for i in range(2)],
    "set_glass": [[
        layer("glass/set", i, pitch=[-7, -5][i]),
        layer("land/wood", i, cut=[0, 0.2], pitch=-2, lowpass=900, gain=-7),
    ] for i in range(2)],
    # Schritte je Untergrund
    "step_grass": [[
        layer("step/lawn", i % 3, cut=[0, 0.24], pitch=[0, 1, -1, 2][i]),
        layer("cloth/rustle", i % 2, cut=[0.05, 0.25], highpass=1800, gain=-17),
    ] for i in range(4)],
    "step_path": [[layer("step/pebbles", i % 3, pitch=[0, 0, 0, -2, 2][i])] for i in range(5)],
    "step_wood": [[layer("step/floorboard", i % 3, pitch=[0, 0, 0, -2][i])] for i in range(4)],
    "step_stone": [[layer("step/stone", i % 2, pitch=[-2, -1, 0, -3][i], cut=[0, 0.3])] for i in range(4)],
    "land": [[layer("land/dirt", i, cut=[0, 0.4])] for i in range(2)],
    # Holzabschnitt fällt zu Boden
    "offcut": [[
        layer("land/wood", i, pitch=[2, 4, 3][i]),
        layer("knock/hollow", i % 2, pitch=[-5, -3, -7][i], gain=-8, at=0.02),
        layer("land/wood", (i + 1) % 3, pitch=6, gain=-12, at=[0.21, 0.17, 0.24][i]),
    ] for i in range(3)],
    # Werkzeugwechsel, Werkbank, Kauf, Meldungen
    "swap": [[
        layer("cloth/rustle", i, cut=[0.06, 0.36], gain=-6),
        layer("lock/latch", 0, cut=[0, 0.14], pitch=[-3, -1][i], at=0.13, gain=-3),
    ] for i in range(2)],
    "bench": [[layer("drawer/wood", 0, cut=[0.1, 1.15])]],
    "buy": [[
        layer("cash_register/open", 0, cut=[0.0, 0.18], gain=-6),
        layer("cash_register/open", 0, cut=[0.68, 1.5], at=0.10, lowpass=4500),
        layer("coins/handful", 1, at=0.30, gain=-9, lowpass=5000),
    ]],
    "deny": [[layer("knock/hollow", 0, pitch=-8), layer("knock/hollow", 1, pitch=-11, at=0.13)]],
    "early": [[layer("knock/wood", 0, pitch=2, highpass=300)], [layer("knock/wood", 1, pitch=4, highpass=300)]],
    # Perfekt getroffen: ein trockener Zupfer. Liegt wie "done" und "stage" (siehe robot()) in C-Dur, damit sie
    # sich überlagern dürfen. sounds.gd spielt alle drei immer in der Originaltonhöhe.
    "perfect": [[
        layer("note/harp", 0, pitch=7, cut=[0, 0.24], lowpass=2600, fade_out=0.14),
        layer("knock/wood", 0, pitch=-2, lowpass=1600, gain=-9),
    ]],
}

BEDS = {"day": "forest/morning", "night": "night/crickets", "wind": "wind/trees"}


def tone(hz, length, attack, decay, rich):
    """Weicher elektronischer Ton, zwei leicht verstimmte Stimmen"""
    t = np.arange(int(length * RATE)) / RATE
    y = sum(np.sin(2 * np.pi * hz * d * t) + rich * np.sin(4 * np.pi * hz * d * t) * np.exp(-6 * t) for d in (0.9988, 1.0012))
    return y * np.minimum(1, t / attack) * np.exp(-t / decay)


def rise(hz, length):
    """Gleitet um eine Oktave nach oben"""
    t = np.arange(int(length * RATE)) / RATE
    return np.sin(2 * np.pi * (hz * t + hz * 0.5 * t * t / length)), t / length


def air(*layers):
    x = render("air", list(layers))
    return x / np.abs(x).max()


def stack(length, parts):
    y = np.zeros(int(length * RATE))
    for at, x, gain in parts:
        i = int(at * RATE)
        x = x[:len(y) - i]
        y[i:i + len(x)] += x * gain
    return y


def robot(job):
    """Fertig: der Roboter rastet sanft ein. Abschnitt: er fährt hoch, dann ein warmer Akkord. Tristans Wahl."""
    name, i = job
    if name == "done":
        root = [261.63, 293.66, 329.63][i]
        slide, k = rise(root, 0.16)
        x = stack(0.62, [
            (0, slide * np.sin(np.pi * k), 0.45),
            (0.13, tone(root * 2, 0.45, 0.012, 0.11, 0.12), 0.42),
            (0.13, tone(root, 0.45, 0.012, 0.13, 0.25), 0.30),
            (0, air(layer("whoosh/stick", i, cut=[0, 0.3], pitch=-6, lowpass=1500)), 0.12),
        ])
    else:
        slide, k = rise(130.81, 0.7)
        chord = [(130.81, 0.34), (196.0, 0.26), (329.63, 0.24), (493.88, 0.13), (587.33, 0.10)]
        x = stack(2.4, [
            (0, slide * k ** 1.6 * np.minimum(1, (1 - k) * 0.7 / 0.03), 0.35),
            (0, air(layer("whoosh_big/swell", 0, pitch=-3, lowpass=900)), 0.12),
            (0.68, air(layer("land/concrete", 0, pitch=-9, lowpass=300)), 0.35),
        ] + [(0.68, tone(hz, 1.7, 0.03, 0.55, 0.18), gain) for hz, gain in chord])
    loud = np.flatnonzero(np.abs(x) > 0.006 * np.abs(x).max())
    sf.write(OUT / f"{name}_{i}.wav", level(fades(x[:loud[-1] + 1], 0.001, 0.05)), RATE, subtype="PCM_16")
    return f"{name}_{i}  {loud[-1] / RATE:.2f} s"


def one(job):
    name, i, layers = job
    x = render(f"{name}_{i}", layers)
    loud = np.flatnonzero(np.abs(x) > 10 ** (-42 / 20) * np.abs(x).max())      # Stille am Ende abschneiden
    x = x[:min(len(x), loud[-1] + int(0.05 * RATE))]
    soft = name.startswith("saw_")
    x = fades(x, 0.03 if soft else 0.001, 0.07 if soft else 0.03)
    sf.write(OUT / f"{name}_{i}.wav", level(x), RATE, subtype="PCM_16")
    return f"{name}_{i}  {len(x) / RATE:.2f} s"


def screw_loop(_):
    """Gleichmäßiges Drehen aus vier Aufnahmen, ohne hörbare Naht."""
    takes = [render("screw", [layer("screwdriver/screw", s, cut=[1.15, 1.92], lowpass=6500)]) for s in range(4)]
    takes = [t / np.sqrt(np.mean(t ** 2)) for t in takes]
    x = seam(join(takes, 0.10), 0.10)
    turns = round(len(x) / RATE * 3.6)                      # Nachfassen der Hand, geht in der Schleife auf
    x *= 0.55 + 0.45 * np.abs(np.sin(np.pi * turns * np.arange(len(x)) / len(x))) ** 0.7
    sf.write(OUT / "screw_loop.ogg", level(x, -3), RATE, format="OGG", subtype="VORBIS")
    return f"screw_loop  {len(x) / RATE:.2f} s"


def low(x, hz, order=2):
    return sosfiltfilt(butter(order, hz, "low", fs=RATE, output="sos"), x)


def even(x, window=0.12):
    """Lautstärke glätten, damit ein Motor gleichmäßig läuft"""
    power = np.convolve(x ** 2, np.ones(int(window * RATE)) / int(window * RATE), "same")
    y = x / np.sqrt(power + 1e-8)
    return y / np.sqrt(np.mean(y ** 2))


def steady(sound, seeds, cut, pitch, hz):
    return even(low(join([render("m", [layer(sound, s, cut=cut, pitch=pitch)]) for s in seeds], 0.15), hz))


def rasp(hz):
    """Blatt im Holz: die kräftigen Stellen der Handsäge, dicht aneinander"""
    cuts = [(1, [0.05, 0.22]), (3, [0.05, 0.22]), (1, [0.78, 0.98]), (3, [1.48, 1.72]), (3, [0.80, 0.98]), (1, [1.50, 1.70])]
    takes = [even(render("r", [layer("saw/wood", s, cut=c)]), 0.05) for s, c in cuts * 3]
    return even(low(join(takes, 0.05), hz), 0.06)


def beat(n, hits, sounds):
    y = np.zeros(n)
    for k, (at, gain) in enumerate(hits):
        s = sounds[k % len(sounds)] * gain
        y[np.arange(int(at * RATE), int(at * RATE) + len(s)) % n] += s      # läuft über die Naht weiter
    return y


def pulse(n, times, depth):
    """Schwankung mit ganzer Zahl von Wellen, geht in der Schleife auf"""
    return 1.0 - depth * (0.5 + 0.5 * np.cos(2 * np.pi * times * np.arange(n) / n))


def motor_loop(name):
    """Laufende Werkzeuge. Tief gestimmt und oben gedämpft, damit sie auf Dauer nicht nerven."""
    n = 2 * RATE
    fit = lambda x: seam(x[:n + RATE // 5], 0.2)
    if name == "jigsaw_loop":
        wood = fit(rasp(2600)) * pulse(n, 76, 0.75)                       # 38 Hübe in der Sekunde
        x = 0.75 * wood + 0.55 * fit(steady("drill/electric", (0, 0), [0.6, 3.2], -15, 1300))
    elif name == "circular_loop":
        wood = fit(rasp(2200)) * pulse(n, 46, 0.18)
        x = 0.6 * wood + 0.8 * fit(steady("vacuum/cleaner", (0, 0), [1.0, 3.0], -8, 1100))
    elif name == "driver_loop":
        x = fit(steady("drill/electric", (0, 0), [0.6, 3.2], -12, 1700)) * pulse(n, 22, 0.25)
        x += 0.25 * fit(rasp(1500))
    elif name == "impact_loop":
        x = 0.6 * fit(steady("drill/electric", (0, 0), [0.6, 3.2], -16, 1200))
        clack = [low(render("c", [layer("hammer/drop", s, cut=[0, 0.05], pitch=-2), layer("land/wood", s % 3, cut=[0, 0.06], gain=-3)]), 1500) for s in range(4)]
        clack = [fades(c / np.abs(c).max(), 0.001, 0.02) for c in clack]
        x += beat(n, [(i / 14.0, 2.6 + 0.3 * (i % 3)) for i in range(28)], clack)
    else:      # ratchet_loop: drehen, dann klickend zurückfassen
        turn = fit(even(low(join([render("s", [layer("screwdriver/screw", s, cut=[1.15, 1.92])]) for s in range(4)], 0.1), 3200)))
        gate = np.clip(np.sin(2 * np.pi * 3 * np.arange(n) / n) * 3, 0, 1)
        click = [low(render("k", [layer("lock/latch", 0, cut=[0, 0.05], pitch=p), layer("knock/wood", 0, cut=[0, 0.05], pitch=2, gain=-5)]), 3500) for p in (2, 3, 1)]
        click = [fades(c / np.abs(c).max(), 0.0005, 0.015) for c in click]
        hits = [((c + 0.54 + 0.085 * k) * 2 / 3, 2.4) for c in range(3) for k in range(5)]
        x = 0.8 * turn * gate + beat(n, hits, click)
    # auf dieselbe Lautheit bringen, Spitzen weich begrenzen
    x = np.tanh(x / np.sqrt(np.mean(x ** 2)) * 0.13 / 0.8) * 0.8
    sf.write(OUT / f"{name}.ogg", x, RATE, format="OGG", subtype="VORBIS")
    return f"{name}  {len(x) / RATE:.2f} s"


def hiss(n, lo, hi, seed):
    """Gleichmäßiges Rauschen, das nahtlos in sich übergeht"""
    spec = np.fft.rfft(np.random.default_rng(seed).standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)
    y = np.fft.irfft(spec / np.sqrt(f) / np.sqrt(1 + (lo / f) ** 4) / np.sqrt(1 + (f / hi) ** 6), n)
    return y / np.sqrt(np.mean(y ** 2))


def jet_loop(name):
    """jet_hover: tiefes, ruhiges Brummen. jet_thrust: Luftstrom, kommt beim Steigen dazu.
    Alle Schwingungen gehen in acht Sekunden auf, deshalb gibt es keine Naht."""
    n = 8 * RATE
    t = np.arange(n) / RATE
    if name == "jet_hover":
        hum = sum(g * np.sin(2 * np.pi * hz * t + p) for hz, g, p in
                  [(65, 0.7, 0), (65.25, 0.18, 1), (130, 1.0, 2), (130.375, 0.22, 0.5), (195, 0.55, 3), (260, 0.30, 1.4), (390, 0.10, 0.3)])
        x = hum / np.sqrt(np.mean(hum ** 2)) + 0.55 * hiss(n, 120, 520, 1) * (1 + 0.12 * np.sin(2 * np.pi * 0.375 * t))
    else:
        x = hiss(n, 160, 1100, 2) * (1 + 0.10 * np.sin(2 * np.pi * 0.625 * t) + 0.06 * np.sin(2 * np.pi * 1.375 * t))
    x = np.tanh(x / np.sqrt(np.mean(x ** 2)) * 0.13 / 0.8) * 0.8
    sf.write(OUT / f"{name}.ogg", x, RATE, format="OGG", subtype="VORBIS")
    return f"{name}  {n / RATE:.2f} s"


LOOPS = ["jigsaw_loop", "circular_loop", "driver_loop", "impact_loop", "ratchet_loop"]


def bed(item):
    from earshot import api
    name, design = item
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "x.wav"
        api.make("a seamless loop", sound=design, out=str(path), dur=24, loop=True)
        x, rate = sf.read(path)
    if name == "day":      # die Vorlage rauscht unter den Vögeln, der Wind kommt aus wind.ogg
        cut = butter(2, 1400, "high", fs=rate, output="sos")
        x = sosfilt(cut, np.concatenate([x, x]), axis=0)[len(x):]      # zweimal, damit die Naht stimmt
    sf.write(OUT / f"{name}.ogg", level(x, -3), rate, format="OGG", subtype="VORBIS")
    return f"{name}  {len(x) / rate:.2f} s"


def main():
    want = set(sys.argv[1:])
    OUT.mkdir(exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        jobs = [pool.submit(one, (n, i, v)) for n, takes in ONE.items() if not want or n in want for i, v in enumerate(takes)]
        if not want or "screw_loop" in want:
            jobs.append(pool.submit(screw_loop, None))
        jobs += [pool.submit(robot, j) for j in [("done", 0), ("done", 1), ("done", 2), ("stage", 0)] if not want or j[0] in want]
        jobs += [pool.submit(jet_loop, n) for n in ("jet_hover", "jet_thrust") if not want or n in want]
        jobs += [pool.submit(motor_loop, n) for n in LOOPS if not want or n in want]
        jobs += [pool.submit(bed, b) for b in BEDS.items() if not want or b[0] in want]
        for j in jobs:
            print(j.result(), flush=True)


if __name__ == "__main__":
    main()
