# BuildIt

Ein Progress-Game, in dem man allein oder online mit Freunden ein einziges riesiges Gebäude baut, zum Beispiel eine Kathedrale.

- **Bauen:** Start auf leerer Fläche mit Hologramm-Blaupausen, gebaut wird mit Hämmern, Sägen und Schrauben.
- **Material:** Schrauben, Holz und Stein werden geholt, verbraucht und an Mitspieler weitergegeben.
- **Fortschritt:** Die Gruppe teilt sich das Geld, Upgrades kauft jeder Spieler für sich an der Werkbank.
- **Mehrspieler:** Online-Sitzungen werden gespeichert, mehrere Spielstände sind nebeneinander möglich.

## Testbuild spielen

Fertig für Windows: `BuildIt-Windows.zip` aus dem [neuesten Release](https://github.com/Tenshinzo/BuildIt/releases/latest) laden, entpacken und `BuildIt.exe` starten. Neue Versionen lädt das Spiel beim Start selbst.

Aus dem Quellcode: `Spielen.bat` doppelklicken. Beim ersten Mal lädt sie Godot 4.8 (etwa 70 MB) und bereitet das Projekt vor, danach startet das Spiel direkt. Liegt der Ordner `TrueSpeed` daneben, wird dessen Godot mitbenutzt.

Beim ersten Start gibt es eine kleine Tutorial-Welt: ein Vogelhaus aus 16 Teilen, das alle drei Werkzeuge zeigt. Mehrspieler geht erst, wenn es fertig oder übersprungen ist.

Wer aus dem Projektordner startet (`Spielen.bat`), hat im Startbildschirm zusätzlich "Test world": Plattformen, Wände, Bögen, Stein zum Sägen und genug Geld für alle Upgrades. Sie liegt in `scripts/dev`, dieser Ordner fehlt in jedem Release, und der Release-Ablauf prüft das.

Im Menü gibt es dann auch "Developer Tools": Upgrades einzeln schalten, sofort bauen, zu einem Bauabschnitt springen, Nuts, Material, Uhrzeit, fliegen und Cutscenes abspielen. Der erste Eingriff legt eine Testkopie der Baustelle an, der echte Spielstand bleibt unberührt.

Gebaut wird danach ein kleines Testhaus mit einem Raum. Jede Baustelle wird automatisch gespeichert, mehrere liegen nebeneinander.

Mit Freunden (bis zu 8): Einer öffnet im Menü unter **Friends** seine Baustelle, die anderen wählen im Startbildschirm **Join friends**. Im selben Netz erscheint sie dort von selbst. Übers Internet geht es mit dem Einladungscode, der unter **Friends** steht (Vermittlung: `server/README.md`).

Sprachchat: Mit **V** schaltet man das Mikrofon ein. Bis 4 m hört man Mitspieler in voller Lautstärke, danach immer leiser, ab 40 m gar nicht mehr. Gerät, Empfindlichkeit, Lautstärke und ein Mikrofontest stehen im Menü unter **Audio**, einzelne Spieler lassen sich unter **Friends** nur für einen selbst stummschalten.

| Taste | Wirkung |
| --- | --- |
| W A S D, Leertaste, Maus | laufen, springen, umsehen |
| 1, 2, 3 oder Mausrad | Hammer, Säge, Schraubendreher |
| Linke Maustaste | arbeiten (Hammer: im Takt klicken, Säge und Schrauben: halten) |
| F mit Glas | Scheibe nehmen, abstellen, aufheben, einsetzen |
| Linke / rechte Maustaste halten | Material nehmen / zurücklegen, in eine Kiste füllen oder einem Mitspieler geben. Mit einer Kiste in den Händen füllt und leert man diese |
| F | Werkbank, Glas, Lift, Seilrutsche, Kaffee. Ist nichts davon da, das gewählte Gerät |
| Mausradtaste halten | Gerät im Auswahlrad wählen, oben „Unequip“ (B wechselt der Reihe nach) |
| X | Markierung setzen, auch auf der ausgerollten Karte. Alle sehen sie ein paar Sekunden lang |
| F am Stahl eines Mitspielers | Das andere Ende nehmen, zu zweit geht es normal schnell. Noch einmal F lässt los |
| G an einer Kiste | Kiste samt Inhalt tragen und wieder abstellen |
| R an einer Kiste | Lieferungen der Drohnen für diese Kiste an oder aus |
| E | Stirnlampe an oder aus |
| Umschalt, C | Sprint, Scanner, wenn gekauft |
| Q halten | ins Walkie-Talkie sprechen |
| Enter | Textchat an alle auf der Baustelle, Enter sendet, Esc schließt |
| V | Mikrofon an oder aus, nach jedem Start aus |
| T | Zeit zwei Stunden vorstellen, nur in der Testwelt |
| M | Blaupausen-Karte ausrollen und einrollen (Upgrade) |
| Esc, F11 | Menü mit Tastenbelegung, Bild, Ton und Team, Vollbild |

Alle Tasten außer Esc lassen sich im Menü unter **Controls** ändern.

## Technik

Godot 4.8, GDScript.

- `scripts/plan.gd` ist der Bauplan als Liste von Bauteilen, `scripts/site.gd` der Bauzustand mit allen Regeln. Beide kennen weder Szene noch Eingabe. Im Netz rechnet nur der Host: Bei Gästen schicken dieselben Funktionen eine Bitte an ihn. `to_dict()` liefert den Spielstand.
- `scripts/part_view.gd` zeigt ein Bauteil nur an, `scripts/worker.gd` übersetzt Eingaben in Arbeit.
- `scripts/field.gd` ist wie `site.gd` ohne Bild und enthält alles, was herumsteht oder sich selbst bewegt: Kisten, Lampen, Robos, Drohnen. `scripts/gear.gd` zeigt es, `scripts/gadgets.gd` löst die Geräte aus, `scripts/wheel.gd` ist ihr Auswahlrad.
- `scripts/net.gd` überträgt Bau, Kasse und Bewegung, `scripts/online.gd` verbindet über Einladungscode und WebRTC, `scripts/lan.gd` findet Baustellen im selben Netz. `scripts/mate.gd` zeigt einen Mitspieler, `scripts/robot.gd` ist die Figur.
- `scripts/mic.gd` nimmt auf und blendet Stille aus, `scripts/voice_codec.gd` packt die Sprache (8 kB pro Sekunde), `scripts/voice_out.gd` spielt sie ab. Alle drei stammen aus Speed Game. Gesprochenes geht über den Host und nur an Spieler, die in Hörweite stehen. Aufgezeichnet wird nichts.
- `scripts/reporter.gd` macht aus **Report a bug** im Menü ein Ticket auf GitHub, der Zugang dafür liegt nur in der Vermittlung (`server/README.md`).
- `scripts/keys.gd` kennt alle Tasten. Texte schreiben sie als `{use}` oder `{carry}` und laufen vor der Anzeige durch `Keys.text()`, feste Buchstaben gehören in keinen Text.
- `scripts/marks.gd` zeigt die Markierungen, `scripts/tally.gd` sammelt die Zahlen für die Tafel am Ende (`scripts/board.gd`).
- `scripts/saves.gd` legt Spielstände unter `user://worlds` ab. Auch Gäste behalten eine Kopie, so kann jeder aus der Gruppe die Baustelle wieder öffnen.
- Fertige Teile verlieren ihr Hologramm ganz, fertige Seitenwände verdecken beim Zeichnen, was dahinter liegt. Es gibt drei Grafikstufen.
- `sounds/` enthält alle Geräusche. Wie sie entstehen, steht in `tools/sound/README.md`, Quellen und Lizenzen in `sounds/QUELLEN.md`.
- `addons/webrtc_native` ist [webrtc-native](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) 1.2.2-stable aus `godot-extension-webrtc_native.zip` (SHA-256 laut GitHub `98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5`), übernommen aus Speed Game und auf Windows und Linux x86_64 gekürzt. Größe und CRC-32 der vier Bibliotheken stimmen mit diesem Zip überein. Die Lizenzen liegen daneben.

- `scripts/craft.gd` hält Material und Farben für Werkzeug, Laternen und Geräte bereit: Ein Modell ist ein Zeichenaufruf, `shaders/craft.gdshaderinc` rechnet Muster, Abrieb und Staub. Die Modelle in `models/craft` sind gebacken, nach einer Änderung `godot --headless --path . -s tools/bake_craft.gd` laufen lassen. Lager, Werkbank und Baustellengeräte aus Blender werden dabei zu einem Netz je Teil (`Craft.YARD`, `models/craft/yard`), Draisine und Stahlregal entstehen in `scripts/handcar.gd` und `Yard.steel_rack`. Lager und Schilder modelliert dabei `scripts/yard_parts.gd`, die fünf Stufen der Werkbank `scripts/bench_parts.gd`, Geräte wie Drohne, Strahler und Aufzug `scripts/gear_parts.gd`, die Ausrüstung der Figur und den Stahlwagen `scripts/kit_parts.gd`, Kran und Gerüst (gleiche Felder, beim Aufstellen aneinandergereiht) `scripts/rig_parts.gd`; was sie aus Blender behalten, steht in `YardParts.KEEP`. Einzelne Modelle: `-- yard/Stufe2 handcar`. Hand und Formhelfer stehen in `scripts/tool_parts.gd`. Alle 15 Werkzeuge werden beim Backen fast ganz neu modelliert, aus Blender bleiben nur Lage, Griff und wenige Teile: `scripts/tool_hammer.gd` (Hammer, Fäustel), `tool_hand.gd` (Handsägen, Schraubendreher, Ratsche), `tool_saw.gd`, `tool_bow.gd` (Stich- und Lasersäge), `tool_drill.gd` (Pistolengehäuse mit Akku) und `tool_power.gd` (elektrische Hämmer und Schrauber).
- Stein, Holz, Schiefer und Stahl der Bauteile kommen aus `textures/build` (gepackt mit `tools/surface_textures.py`, Marmor mit `tools/marble_texture.py`) und brauchen in `shaders/pbr.gdshaderinc` nur ein bis zwei Texturzugriffe.
- Der Waldrand (`World._forest`, `shaders/tree.gdshader`) zeigt echte Tannen als gebackene Ansichten von acht Seiten, zwei Dreiecke je Baum. Neu backen: `tools/bake_trees.py`.
- `tools/statues` baut die beiden Ganzkörperstatuen (Körper, Haltung, Stoffsimulation, Backen), Anleitung in `tools/statues/LIESMICH.md`. Braucht nur, wer sie ändern will.

Prüfungen (mit der Konsolenversion von Godot):

```
godot --headless --path . -s tests/site.gd       Regeln, Spieldauer, Spielstand
godot --headless --path . -s tests/update.gd     Selbst-Update mit lokalem Server
godot --headless --path . -- run=reach           jedes Bauteil ist zu Fuß erreichbar
godot --headless --path . -- run=devtools user=dev      Developer Tools: Testkopie, Upgrades, sofort bauen, Abschnitte
godot --headless --path . -- run=sandbox kind=test    Testwelt: Sägeblätter, Karte, alle Upgrades
godot --headless --path . -- run=bird kind=birdhouse    Testspieler baut das ganze Vogelhaus der Tutorial-Welt
godot --headless --path . -- run=first user=neu fresh   erster Start: Sperre, Tutorial, Überspringen
godot --headless --path . -- run=climb                 klettern auf Mauer, Balken und Dach, übers Geländer springen
godot --headless --path . -- run=glass                 Glasscheiben tragen, abstellen, einsetzen, zerbrechen
godot --headless --path . -- run=fixes           Feststecken, Schrauben an jedem Ende, fallendes Glas, Gerüst-Abbau
godot --headless --path . -- run=prank user=host  Schubsen, Peaceful und Funkgerät, gleichzeitig mit user=mia und user=tom starten
godot --headless --path . -- run=round user=host  Tasten, Markierungen, Tafel, Stahl zu zweit, gleichzeitig mit user=mia und user=tom starten
godot --headless --path . -- run=play            Testspieler durch Tutorial, Lager und Werkbank
godot --headless --path . -- run=sound           Geräusche, Untergrund, Raumklang
godot --headless --path . -- run=report          Fehler melden, gegen einen Server auf dem eigenen PC
godot --headless --path . -- run=net user=host    Mehrspieler, gleichzeitig mit user=mia und user=tom starten
godot --path . -- run=robot                      Bilder der Figur in allen Haltungen
godot --path . -- run=look names=hud,shop,start   Bilder der Oberfläche ohne 3D-Welt, geht auch ohne Grafikkarte
godot --path . -- run=bench names=bench3,yard,house   Bilder von Werkbank, Lager und Haus in kleiner Testszene
godot --path . -- run=wheel counts=1,5,11      Bilder vom Auswahlrad mit verschieden vielen Geräten
godot --path . -- run=friends user=bild          Bilder der Mehrspieler-Fenster, Bildrate mit 8 Figuren
godot --path . -- run=shots names=yard,room      Bilder und Bildrate, landen in shots/
godot --headless --fixed-fps 97 --path . -- run=hold   Werkzeug liegt ruhig in der Hand
godot --headless --path . -s tests/grip.gd       Hand sitzt an allen 15 Werkzeugen richtig herum
godot --path . -- run=perf at=yard,room       Zeit je Bild auf der Grafikkarte, einzeln nach Merkmal
```

Windows-Version bauen (Exportvorlagen für Godot 4.8 nötig, landet in `build/windows/`):

```
mkdir -p build/windows
godot --headless --path . --import
godot --headless --path . --export-release Windows build/windows/BuildIt.exe
```

Wie eine neue Version online geht, steht in `releases/README.md`.
