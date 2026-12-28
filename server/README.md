# Vermittlung

Kleiner Dienst für Cloudflare Workers, nach dem Vorbild der Vermittlung von Speed Game, aber getrennt davon.
Er kennt zu jedem Einladungscode den Host und stellt Gast und Host einander vor. Danach reden die Spieler direkt
miteinander. Spieldaten und Spielstände laufen nicht hier durch, gespeichert wird nichts.

Der Code entsteht aus der geheimen Kennung der Baustelle. Er bleibt deshalb bei jedem Öffnen gleich, und nur wer
in der Gruppe ist, kann die Baustelle unter diesem Code öffnen.

## Einrichten (kostenloser Tarif genügt)

1. Bei https://dash.cloudflare.com anmelden, **Workers & Pages** öffnen, **Create application**, **GitHub** wählen.
2. Repository `BuildIt` auswählen. Name: `buildit-lobby`, Root directory: `server`. **Save and Deploy**.
3. Die Adresse in `project.godot` im Abschnitt `[buildit]` eintragen: `lobby="wss://buildit-lobby.<name>.workers.dev/ws"`.

Solange dort nichts steht, geht das Spiel mit Freunden nur im selben Netz.

Freiwillig: Mit den Geheimnissen `TURN_KEY_ID` und `TURN_KEY_TOKEN` (Cloudflare Realtime, TURN) klappt die
Verbindung auch hinter sehr strengen Routern. Sie gehören nur in die Einstellungen des Workers, nie ins Repository.

## Testen

- `test/index.html` prüft `src/index.js` im Browser mit nachgebauter Cloudflare-Umgebung. Dazu im Ordner `server`
  `python -m http.server 8788` starten und http://localhost:8788/test/ öffnen.
- Mit Node: `npm install`, `npm run dev`, dann das Spiel mit der Umgebungsvariable `BUILDIT_LOBBY=ws://127.0.0.1:8787/ws` starten.
- Ohne beides spielt `tests/lobby.gd` die Vermittlung nach.
