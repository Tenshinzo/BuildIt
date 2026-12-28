# Vermittlung

Kleiner Dienst für Cloudflare Workers, nach dem Vorbild der Vermittlung von Speed Game, aber getrennt davon.
Er kennt zu jedem Einladungscode den Host und stellt Gast und Host einander vor. Danach reden die Spieler direkt
miteinander. Spieldaten und Spielstände laufen nicht hier durch. Außerdem macht er aus Fehlermeldungen Tickets auf
GitHub. Gespeichert wird nur einen Tag lang, wie viele Meldungen kamen, mit der Adresse als Prüfsumme.

Der Code entsteht aus der geheimen Kennung der Baustelle. Er bleibt deshalb bei jedem Öffnen gleich, und nur wer
in der Gruppe ist, kann die Baustelle unter diesem Code öffnen.

## Eingerichtet

Der Dienst läuft als `buildit-lobby` im kostenlosen Tarif von Cloudflare unter
`https://buildit-lobby.truespeed.workers.dev`, die Adresse steht in `project.godot` im Abschnitt `[buildit]`.
Cloudflare baut ihn neu, sobald sich auf `claude/erster-testbuild` etwas in `server/` ändert (Einstellung
**Production branch**). Wenn `server/` in `main` liegt, dort auf `main` umstellen.

Für ein eigenes Konto: **Workers & Pages**, **Create application**, **From Git repository**, Name `buildit-lobby`,
Path `/server`, dann die eigene Adresse als `lobby="wss://buildit-lobby.<name>.workers.dev/ws"` eintragen.
Ohne Adresse geht das Spiel mit Freunden nur im selben Netz.

Freiwillig: Mit den Geheimnissen `TURN_KEY_ID` und `TURN_KEY_TOKEN` (Cloudflare Realtime, TURN) klappt die
Verbindung auch hinter sehr strengen Routern. Sie gehören nur in die Einstellungen des Workers, nie ins Repository.

## Fehlermeldungen als Tickets

1. Auf https://github.com/settings/personal-access-tokens/new einen Token anlegen: **Only select repositories** mit nur
   diesem Repository, unter **Permissions** nur **Issues: Read and write**.
2. In Cloudflare beim Worker `buildit-lobby` unter **Settings**, **Variables and Secrets** als Typ **Secret** mit dem
   Namen `GITHUB_TOKEN` eintragen und **Deploy** drücken. Er gehört nie ins Repository, ins Spiel oder in einen Chat.

Grenzen: 3 Meldungen pro Stunde und Adresse, 30 pro Tag insgesamt. E-Mail- und IP-Adressen und Benutzerordner werden
aus dem Text entfernt. Ohne Token antwortet der Dienst mit 503, das Spiel öffnet dann ein ausgefülltes Formular auf
GitHub im Browser. Dafür braucht der Spieler ein GitHub-Konto.

## Testen

- `node server/test/report.mjs` prüft die Fehlermeldungen ohne Cloudflare und ohne echtes GitHub.

- `test/index.html` prüft `src/index.js` im Browser mit nachgebauter Cloudflare-Umgebung. Dazu im Ordner `server`
  `python -m http.server 8788` starten und http://localhost:8788/test/ öffnen.
- Mit Node: `npm install`, `npm run dev`, dann das Spiel mit der Umgebungsvariable `BUILDIT_LOBBY=ws://127.0.0.1:8787/ws` starten.
- Ohne beides spielt `tests/lobby.gd` die Vermittlung nach.
