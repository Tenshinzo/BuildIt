"""Prüft unter Windows, ob sich die fertige exe selbst austauscht und neu startet:
python tests/selfupdate.py build/windows/BuildIt.exe
"""
import functools
import hashlib
import http.server
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import zipfile

exe = pathlib.Path(sys.argv[1])
files = [f for f in exe.parent.iterdir() if f.is_file()]    # exe und die DLLs daneben
work = pathlib.Path(tempfile.mkdtemp())
game, web = work / "game", work / "web"
game.mkdir()
web.mkdir()
for f in files:
    shutil.copy(f, game / f.name)

asset = web / "BuildIt-Windows.zip"
with zipfile.ZipFile(asset, "w", zipfile.ZIP_STORED) as z:
    for f in files:
        z.write(f, f.name)
    z.writestr("neu.txt", "neu")

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=web)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
origin = f"http://127.0.0.1:{server.server_port}/"
(web / "latest.json").write_text(json.dumps({
    "tag_name": "v99.0.0",
    "assets": [{
        "name": asset.name,
        "browser_download_url": origin + asset.name,
        "digest": "sha256:" + hashlib.sha256(asset.read_bytes()).hexdigest(),
    }],
}))

old = subprocess.Popen([game / "BuildIt.exe", "--headless", "--", "run=selfupdate", "from=" + origin])
code = old.wait(timeout=150)
time.sleep(2)
tasks = subprocess.run(["tasklist", "/FI", "IMAGENAME eq BuildIt.exe", "/FO", "CSV", "/NH"], capture_output=True, text=True).stdout
subprocess.run(["taskkill", "/F", "/IM", "BuildIt.exe"], capture_output=True)

checks = {
    "Altes Spiel hat sich beendet": code == 0,
    "Neue Dateien liegen da": (game / "neu.txt").exists() and all((game / f.name).read_bytes() == f.read_bytes() for f in files),
    "Alte Dateien zur Seite gelegt: " + ", ".join(f.name for f in files): all((game / (f.name + ".alt")).exists() for f in files),
    "Neues Spiel wurde gestartet": "BuildIt.exe" in tasks,
}
for what, ok in checks.items():
    print("ok     " if ok else "FEHLER ", what)
sys.exit(0 if all(checks.values()) else 1)
