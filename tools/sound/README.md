# Geräusche bauen

`bauen.py` beschreibt jedes Geräusch als Rezept und schreibt die Dateien nach `sounds/`. Lautstärke und Stimmenzahl stehen in `scripts/sounds.gd`, Quellen und Lizenzen in `sounds/QUELLEN.md`.

Zum Spielen ist nichts davon nötig. Einmalig einrichten (Python 3.10 oder neuer, etwa 350 MB):

```
python -m venv .venv-sound
.venv-sound/bin/pip install "earshot @ git+https://github.com/Leonxlnx/earshot@613c86743cc912c1dbbbf7a8c54ac472184b5b05"
```

Unter Windows heißt der Ordner `.venv-sound\Scripts` statt `.venv-sound/bin`.

```
.venv-sound/bin/python tools/sound/bauen.py                 alles neu, etwa 15 Sekunden
.venv-sound/bin/python tools/sound/bauen.py hammer_stone    nur ein Geräusch
.venv-sound/bin/earshot sounds --search hammer              passende Vorlagen suchen
```

Prüfen und Hörprobe aufnehmen (landet in `shots/sound.wav`):

```
godot --headless --path . -- run=sound save
```
