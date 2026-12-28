class_name Updater
extends Control
## Sucht beim Start auf GitHub nach einer neueren Version. Die fertige exe lädt sie sofort, prüft die
## Prüfsumme, tauscht die Dateien aus und startet neu. Esc überspringt das bis zum nächsten Start.

signal opened
signal closed

const REPO := "Tenshinzo/BuildIt"
const ASSET := "BuildIt-Windows.zip"
const OLD := ".alt"             ## Endung der ausgetauschten Dateien bis zum nächsten Start
const MOST := 600 * 1024 * 1024
const TRIED := "user://update_tried.txt"

static var asked := false       ## nur einmal je Programmstart, nicht bei jedem Neuladen der Szene

var latest := "https://api.github.com/repos/%s/releases/latest" % REPO
var origin := "https://github.com/%s/" % REPO   ## nur von hier wird geladen
var version := ""               ## neueste Version auf GitHub

var _http := HTTPRequest.new()
var _url := ""
var _sum := ""
var _file := ""
var _title: Label
var _text: Label
var _bar: ProgressBar
var _page: Button
var _go: Button


static func current() -> String:
	return ProjectSettings.get_setting("application/config/version", "0.0.0")


## true in der exportierten Windows-Fassung, die sich selbst ersetzen kann
static func can_install() -> bool:
	return OS.has_feature("template") and OS.has_feature("windows")


func setup() -> void:
	visible = false
	set_process(false)
	add_child(_http)
	set_anchors_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(UiKit.INK, 0.72)
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	add_child(middle)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(0.94, 28.0, 14))
	middle.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	rows.custom_minimum_size.x = 440
	panel.add_child(rows)
	_title = UiKit.label("", 28, UiKit.BRASS)
	rows.add_child(_title)
	_text = UiKit.wrap("", 18, UiKit.PAPER, 440)
	rows.add_child(_text)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.custom_minimum_size.y = 26
	rows.add_child(_bar)
	_page = UiKit.button("Open download page")
	_page.pressed.connect(func() -> void: OS.shell_open(origin + "releases/latest"))
	rows.add_child(_page)
	_go = UiKit.button("")
	_go.pressed.connect(skip)
	rows.add_child(_go)


## Löscht Reste des letzten Updates und fragt nach der neuesten Version.
func start() -> void:
	if asked or not can_install():
		return
	asked = true
	var folder := OS.get_executable_path().get_base_dir()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(OLD):
			DirAccess.remove_absolute(folder.path_join(file))
	_http.timeout = 8.0
	_http.request_completed.connect(_on_answer, CONNECT_ONE_SHOT)
	if _http.request(latest, ["Accept: application/vnd.github+json", "User-Agent: BuildIt"]) != OK:
		_http.request_completed.disconnect(_on_answer)


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	# Ohne Netz oder ohne Veröffentlichung bleibt es einfach still.
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not read(body.get_string_from_utf8()):
		return
	# Dieselbe Version nicht endlos holen, falls der Austausch nichts geändert hat
	if FileAccess.get_file_as_string(TRIED) == version:
		return
	install(OS.get_executable_path().get_base_dir())


## Liest die Antwort von GitHub. true, wenn es eine neuere Version mit brauchbarer Datei gibt.
func read(text: String) -> bool:
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return false
	version = str(data.get("tag_name", "")).trim_prefix("v").left(20)
	_url = ""
	_sum = ""
	if not newer(version, current()) or not data.get("assets") is Array:
		return false
	for a: Variant in data.assets:
		if a is Dictionary and a.get("name") == ASSET:
			_url = str(a.get("browser_download_url", ""))
			_sum = str(a.get("digest", "")).trim_prefix("sha256:")
	return _url.begins_with(origin) and _sum.length() == 64


static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false


## Lädt die neue Version und tauscht sie im Ordner aus.
func install(folder: String) -> void:
	_title.text = "Updating to version %s" % version
	_text.text = "The game restarts by itself when it is done."
	_go.text = "Skip for now (Esc)"
	_page.visible = false
	_bar.visible = true
	_bar.value = 0.0
	visible = true
	opened.emit()
	if not _writable(folder):
		_fail("The game folder is write-protected. Move the game to another folder, for example Documents.")
		return
	set_process(true)
	_file = OS.get_user_data_dir().path_join("update.zip")
	_http.timeout = 0.0
	_http.body_size_limit = MOST
	_http.download_file = _file
	_http.request_completed.connect(_on_loaded.bind(folder), CONNECT_ONE_SHOT)
	if _http.request(_url, ["User-Agent: BuildIt"]) != OK:
		_http.request_completed.disconnect(_on_loaded)
		_fail("The download failed.")


func _on_loaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray, folder: String) -> void:
	_http.download_file = ""
	set_process(false)
	var why := ""
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		why = "The download failed."
	elif FileAccess.get_sha256(_file) != _sum:
		why = "The downloaded file is damaged."
	else:
		why = swap(_file, folder)
	DirAccess.remove_absolute(_file)
	if why:
		_fail(why)
		return
	var f := FileAccess.open(TRIED, FileAccess.WRITE)
	if f:
		f.store_string(version)
		f.close()
	_restart()


func _restart() -> void:
	OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()


func _fail(why: String) -> void:
	_title.text = "Update to version %s failed" % version
	_text.text = why + " You can keep playing the old version."
	_go.text = "Continue (Esc)"
	_bar.visible = false
	_page.visible = true


func skip() -> void:
	set_process(false)
	if _http.download_file:
		_http.cancel_request()
		_http.request_completed.disconnect(_on_loaded)
		_http.download_file = ""
		DirAccess.remove_absolute(_file)
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	_bar.value = float(_http.get_downloaded_bytes()) / maxf(_http.get_body_size(), 1.0)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey:
		if event.pressed and event.physical_keycode == KEY_ESCAPE:
			skip()
		get_viewport().set_input_as_handled()


static func _writable(folder: String) -> bool:
	var path := folder.path_join("update.probe")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	return DirAccess.remove_absolute(path) == OK


## Windows lässt laufende Programme umbenennen, aber nicht überschreiben. Also erst zur Seite, dann neu.
## Gibt eine Fehlermeldung zurück oder nichts. Bei Fehlern liegt danach wieder der alte Stand da.
static func swap(zip: String, folder: String) -> String:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return "The downloaded file can't be opened."
	var done: Array[String] = []
	var why := ""
	for file in reader.get_files():
		if file.ends_with("/"):
			continue
		if file.contains("..") or file.contains(":") or file.begins_with("/") or file.contains("\\"):
			why = "The downloaded file has unexpected content."
			break
		var target := folder.path_join(file)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target + OLD)
			if DirAccess.rename_absolute(target, target + OLD) != OK:
				why = "The game folder is write-protected."
				break
		done.append(target)
		var out := FileAccess.open(target, FileAccess.WRITE)
		if out == null or not out.store_buffer(reader.read_file(file)):
			why = "The game folder is write-protected or full."
			break
		out.close()
	reader.close()
	if why:
		for target in done:
			DirAccess.remove_absolute(target)
			if FileAccess.file_exists(target + OLD):
				DirAccess.rename_absolute(target + OLD, target)
	return why
