extends SceneTree
## Prüft das Selbst-Update mit einem kleinen Server auf diesem Rechner:
## godot --headless --path . -s tests/update.gd

const PORT := 47613

var failed := 0
var server := TCPServer.new()
var payload := PackedByteArray()


class Quiet extends Updater:
	var restarted := false
	func _restart() -> void:
		restarted = true


func check(ok: bool, what: String) -> void:
	print("ok      " if ok else "FEHLER  ", what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if server.is_connection_available():
		_answer(server.take_connection())
	return false


func _answer(c: StreamPeerTCP) -> void:
	while c.get_available_bytes() == 0 and c.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		c.poll()
		await process_frame
	c.get_utf8_string(c.get_available_bytes())
	c.put_data(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % payload.size()).to_ascii_buffer())
	c.put_data(payload)
	await create_timer(0.2).timeout
	c.disconnect_from_host()


func _zip(path: String, files: Dictionary) -> void:
	var z := ZIPPacker.new()
	z.open(path)
	for name: String in files:
		z.start_file(name)
		z.write_file(files[name].to_utf8_buffer())
		z.close_file()
	z.close()


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _release(tag: String, sum: String, url: String) -> String:
	return JSON.stringify({tag_name = tag, assets = [{name = Updater.ASSET, browser_download_url = url, digest = "sha256:" + sum}]})


func _run() -> void:
	var dir := OS.get_temp_dir().path_join("buildit_update_%d" % OS.get_process_id())
	var game := dir.path_join("game")
	DirAccess.make_dir_recursive_absolute(game)
	var exe := game.path_join("BuildIt.exe")
	var zip := dir.path_join("new.zip")
	_put(exe, "alt")
	_zip(zip, {"BuildIt.exe": "neu", "Licenses/a.txt": "x"})
	var sum := FileAccess.get_sha256(zip)
	payload = FileAccess.get_file_as_bytes(zip)
	server.listen(PORT, "127.0.0.1")
	var here := "http://127.0.0.1:%d/" % PORT

	check(Updater.newer("0.10.0", "0.9.9") and Updater.newer("1.0", "0.9.9"), "Neuere Versionen werden erkannt")
	check(not Updater.newer("0.1.0", "0.1.0") and not Updater.newer("0.1.0", "0.2.0"), "Gleiche und ältere nicht")
	check(not Updater.can_install(), "Im Quellcode ersetzt sich nichts")

	var u := Quiet.new()
	root.add_child(u)
	u.setup()
	u.origin = here
	check(not u.read("kaputt") and not u.read("{}") and not u.read(_release("v" + Updater.current(), sum, here)), "Kein Update ohne neuere Version")
	check(not u.read(_release("v99.0.0", sum, "https://example.com/x.zip")), "Fremde Adresse wird abgelehnt")
	check(not u.read(_release("v99.0.0", "", here)), "Ohne Prüfsumme kein Update")

	check(u.read(_release("v99.0.0", "0".repeat(64), here + "a.zip")), "Update gefunden")
	u.install(game)
	await _until(func() -> bool: return u._page.visible)
	check(u._page.visible and not u.restarted and FileAccess.get_file_as_string(exe) == "alt", "Falsche Prüfsumme: alte Version bleibt")
	u.skip()
	check(not u.visible, "Danach geht das Spiel weiter")

	u.read(_release("v99.0.0", sum, here + "a.zip"))
	u.install(game)
	u.skip()
	await create_timer(0.4).timeout
	check(not u.restarted and FileAccess.get_file_as_string(exe) == "alt", "Überspringen bricht ab")

	u.install(game)
	await _until(func() -> bool: return u.restarted)
	check(u.restarted and FileAccess.get_file_as_string(exe) == "neu", "Neue Version liegt da")
	check(FileAccess.get_file_as_string(exe + Updater.OLD) == "alt" and FileAccess.file_exists(game.path_join("Licenses/a.txt")), "Alte Datei zur Seite gelegt, Unterordner angelegt")
	DirAccess.remove_absolute(Updater.TRIED)

	_put(exe, "alt")
	_zip(zip, {"BuildIt.exe": "neu", "../boese.txt": "x"})
	check(Updater.swap(zip, game) != "" and FileAccess.get_file_as_string(exe) == "alt" and not FileAccess.file_exists(dir.path_join("boese.txt")), "Unerlaubter Pfad: alles zurück")

	for f: String in ["game/Licenses/a.txt", "game/Licenses", "game/BuildIt.exe", "game/BuildIt.exe" + Updater.OLD, "game", "new.zip", ""]:
		DirAccess.remove_absolute(dir.path_join(f))
	print("OK" if failed == 0 else "%d Fehler" % failed)
	quit(mini(failed, 1))


func _until(done: Callable) -> void:
	for i in 100:
		if done.call():
			return
		await create_timer(0.05).timeout
