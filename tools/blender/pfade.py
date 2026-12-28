"""Blender schreibt Ordner des PCs in jede .blend-Datei (eigener Speicherort, zuletzt geöffneter Ordner). Das Repository
ist öffentlich, also vor jedem Commit prüfen. Aufruf mit dem Python von Blender, es bringt zstandard mit:

    python tools/blender/pfade.py                 nur prüfen, Ende 1 wenn etwas gefunden wurde
    python tools/blender/pfade.py --leeren        gefundene Pfade mit Nullen füllen, sonst bleibt jedes Byte gleich
"""
import glob
import os
import re
import sys

import zstandard

PACKED = b"\x28\xb5\x2f\xfd"
FOUND = re.compile(rb"(?:[A-Za-z]:[\\/]+Users|/home|/Users)[\\/]+[^\x00]*", re.I)


def unpack(data):
    if not data.startswith(PACKED):
        return data
    with zstandard.ZstdDecompressor().stream_reader(data, read_across_frames=True) as r:
        return r.read()


def clean(data):
    """Liefert (neue Datei, gefundene Pfade). Ohne Fund kommt die Datei unverändert zurück."""
    raw = unpack(data)
    hits = FOUND.findall(raw)
    if not hits:
        return data, hits
    out = FOUND.sub(lambda m: bytes(len(m.group())), raw)
    return (zstandard.ZstdCompressor(level=10).compress(out) if data.startswith(PACKED) else out), hits


if __name__ == "__main__":
    fix = "--leeren" in sys.argv
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "blender")
    left = 0
    for path in sorted(glob.glob(os.path.join(root, "**", "*.blend"), recursive=True)):
        with open(path, "rb") as f:
            new, hits = clean(f.read())
        if not hits:
            continue
        print("%s: %d Pfade %s" % (os.path.basename(path), len(hits), "geleert" if fix else "gefunden"))
        if fix:
            with open(path + ".neu", "wb") as f:
                f.write(new)
            os.replace(path + ".neu", path)
        else:
            left += 1
    sys.exit(1 if left else 0)
