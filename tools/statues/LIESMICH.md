# Statuen

Baut die Ganzkörperstatuen in `models/deco/builder` und `models/deco/guard`. Braucht `pip install bpy numpy scipy pillow` und das Paket `anny` 0.6.2 für die Körperdaten (nur entpacken, CC0).

	export MPFB=<entpacktes Paket>/anny/data/mpfb2
	python3 wear.py builder                     Stoff an der Figur simulieren, etwa 8 Minuten
	python3 build.py builder                    Haare, Mütze, Stiefel, Gürtel und Gerät ansetzen, Sekunden
	python3 pic.py builder [head]               Vorschau in Lehm
	python3 finish.py builder builder marble    verschmelzen, auf 26.000 Dreiecke vereinfachen, Texturen backen, 2 Minuten
	python3 finish.py guard guard bronze

`figs.py` legt Körperform und Haltung fest, `kit.py` das Zubehör, `plinth.py` Platte und Größe. Zwischenstände liegen in `/tmp/statues` oder in `STATUE_WORK`.
