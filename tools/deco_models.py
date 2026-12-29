"""Macht aus heruntergeladenen Poly-Haven-Modellen (glTF, 1k) die Dateien in models/deco: Bilder kleiner und als WebP.
python3 tools/deco_models.py <Ordner mit einem Unterordner je Modell>    Quellen und Lizenz: models/deco/QUELLEN.md"""
import json, os, sys
from PIL import Image

WANTED = {"marble_bust_01": "bust", "horse_statue_01": "horse", "antique_ceramic_vase_01": "blue_vase", "brass_vase_01": "brass_vase", "potted_plant_02": "nephthytis", "potted_plant_04": "aloe"}
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "models", "deco")
for source, name in WANTED.items():
    root = os.path.join(sys.argv[1], source)
    g = json.load(open(os.path.join(root, source + ".gltf")))
    out = os.path.join(here, name)
    os.makedirs(out, exist_ok=True)
    for b in g["buffers"]:
        data = open(os.path.join(root, b["uri"]), "rb").read()
        b["uri"] = name + ".bin"
        open(os.path.join(out, b["uri"]), "wb").write(data)
    for i in g["images"]:
        im = Image.open(os.path.join(root, i["uri"]))
        side = 1024 if "diff" in i["uri"] or "nor" in i["uri"] else 512
        im.thumbnail((side, side), Image.LANCZOS)
        i["uri"] = os.path.basename(i["uri"]).replace(source, name).replace("_1k.jpg", ".webp").replace("_1k.png", ".webp")
        i["mimeType"] = "image/webp"
        im.save(os.path.join(out, i["uri"]), quality=88, method=6)
    json.dump(g, open(os.path.join(out, name + ".gltf"), "w"), separators=(",", ":"))
    print(name, sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out)) // 1024, "KB", [m.get("alphaMode") for m in g["materials"]])
