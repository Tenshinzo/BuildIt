# Neue Version veröffentlichen

1. `config/version` in `project.godot` erhöhen, zum Beispiel auf `0.2.0`.
2. Hier `0.2.0.md` mit dem Text für das Release anlegen.
3. Beides nach `main` bringen.

GitHub baut und prüft dann die Windows-Version und veröffentlicht sie als `v0.2.0`. Ohne passende Textdatei, oder wenn es das Release schon gibt, wird nur geprüft. Ältere Versionen des Spiels aktualisieren sich beim nächsten Start selbst, solange das Repository öffentlich ist.
