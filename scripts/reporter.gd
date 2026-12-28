class_name Reporter
extends PanelContainer
## Fenster „Report a bug“. Die Meldung geht an die Vermittlung (Ordner server), die daraus ein Ticket auf
## GitHub macht. Der Zugang zu GitHub liegt nur dort, nie im Spiel. Klappt das nicht, öffnet sich ein
## ausgefülltes Formular auf GitHub im Browser.

signal closed

const LEAST := 10               ## so viele Zeichen braucht eine Meldung
const MOST := 4000
const ISSUES := "https://github.com/Tenshinzo/BuildIt/issues/"
const LONGEST_LINK := 6000

static var _log: ErrorLog       ## überdauert das Neuladen der Szene

var describe := Callable()      ## liefert die Lage im Spiel als Zeilen
var url := ""                   ## Adresse der Vermittlung für Meldungen
var link := ""                  ## Ticket oder ausgefülltes Formular

var _http := HTTPRequest.new()
var _busy := false
var _facts := ""
var _text := TextEdit.new()
var _with: CheckBox
var _preview := UiKit.wrap("", 15, UiKit.MUTED, 600)
var _answer := UiKit.wrap("", 18, UiKit.BRASS, 620)
var _send: Button
var _open: Button


## Merkt sich die letzten Fehler, die Godot meldet.
class ErrorLog extends Logger:
	var _lines := PackedStringArray()
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		var text := "%s (%s:%d, %s)" % [rationale if rationale else code, file.get_file(), line, function]
		_lock.lock()
		if not _lines.has(text):
			_lines.append(text)
			if _lines.size() > 5:
				_lines.remove_at(0)
		_lock.unlock()

	func all() -> PackedStringArray:
		_lock.lock()
		var out := _lines.duplicate()
		_lock.unlock()
		return out


func setup() -> void:
	if _log == null:
		_log = ErrorLog.new()
		OS.add_logger(_log)
	url = address()
	visible = false
	_http.timeout = 20.0
	_http.body_size_limit = 65536
	_http.request_completed.connect(_on_answer)
	add_child(_http)
	add_theme_stylebox_override("panel", UiKit.box(0.96, 28.0, 14))
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	rows.custom_minimum_size.x = 620
	add_child(rows)
	rows.add_child(UiKit.label("Report a bug", 32, UiKit.BRASS))
	_text.placeholder_text = "What happened, and what did you expect?"
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.custom_minimum_size.y = 130
	_text.add_theme_font_size_override("font_size", 19)
	_text.text_changed.connect(_refresh)
	rows.add_child(_text)
	_with = CheckBox.new()
	_with.text = "Include technical details"
	_with.button_pressed = true
	_with.focus_mode = Control.FOCUS_NONE
	_with.add_theme_font_size_override("font_size", 18)
	_with.toggled.connect(func(_on: bool) -> void: _refresh())
	rows.add_child(_with)
	rows.add_child(UiKit.wrap("This becomes a public ticket on GitHub, anyone can read it. Leave out names, addresses and passwords. Your player name and invite code are not sent.", 17, UiKit.PAPER, 620))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 210
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_preview)
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(scroll)
	rows.add_child(_answer)
	_open = UiKit.button("")
	_open.pressed.connect(func() -> void: OS.shell_open(link))
	rows.add_child(_open)
	_send = UiKit.button("Send as public ticket")
	_send.pressed.connect(send)
	rows.add_child(_send)
	var back := UiKit.button("Back")
	back.pressed.connect(close)
	rows.add_child(back)


func open() -> void:
	_facts = "\n".join(system() + (describe.call() if describe.is_valid() else PackedStringArray()) + _problems())
	if not _busy:
		_say("")
	_refresh()
	visible = true
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_text.grab_focus()


func close() -> void:
	visible = false
	closed.emit()


static func system() -> PackedStringArray:
	var size := DisplayServer.window_get_size()
	return ["Version %s, protocol %d%s" % [Updater.current(), Net.PROTOCOL, "" if OS.has_feature("template") else ", from source"],
		"System: %s %s" % [OS.get_name(), OS.get_version()],
		"Graphics: %s, %d x %d, %d fps" % [RenderingServer.get_video_adapter_name(), size.x, size.y, Engine.get_frames_per_second()]]


func _problems() -> PackedStringArray:
	var out := PackedStringArray()
	for line in _log.all():
		out.append("Error: " + line.left(300))
	return out


## Nimmt E-Mail- und IP-Adressen und den Namen des Benutzerordners heraus, wie safe() in server/src/report.js.
static func clean(text: String) -> String:
	for rule: Array in [["(?i)([a-z]:[\\\\/]+users|/home|/users)[\\\\/]+[^\\\\/\\s\"']+", "~"], ["[\\w.+-]+@[\\w-]+(\\.[\\w-]+)+", "[email removed]"], ["\\b\\d{1,3}(\\.\\d{1,3}){3}\\b", "[address removed]"], ["~{3,}", "~~"]]:
		text = RegEx.create_from_string(rule[0]).sub(text, rule[1], true)
	return text.strip_edges().left(MOST)


func _details() -> String:
	return clean(_facts) if _with.button_pressed else ""


func title() -> String:
	var first := clean(_text.text).get_slice("\n", 0)
	return "[%s] %s" % [Updater.current(), first if first.length() <= 80 else first.left(79) + "…"]


## So steht die Meldung danach auf GitHub, wie ticket() in server/src/report.js.
func ticket_text() -> String:
	var out := "_Reported from the game._\n\n~~~text\n%s\n~~~" % clean(_text.text)
	if _details():
		out += "\n\n**Technical details**\n\n~~~text\n%s\n~~~" % _details()
	return out


func _refresh() -> void:
	var words := clean(_text.text)
	_send.disabled = _busy or words.length() < LEAST
	_preview.text = "Title: %s\n\n%s%s" % [title(), words if words else "(your text)", "\n\nTechnical details\n" + _details() if _details() else ""]


func _say(text: String, page := "", button := "") -> void:
	_answer.text = text
	_answer.visible = text != ""
	link = page
	_open.text = button
	_open.visible = page != ""


func send() -> void:
	if _busy:
		return
	_busy = true
	_say("Sending ...")
	_refresh()
	var body := JSON.stringify({text = clean(_text.text), details = _details(), version = Updater.current()})
	if url.is_empty() or _http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		_by_hand("The report could not be sent.")


## Die Vermittlung nimmt Meldungen unter derselben Adresse an wie die Einladungscodes.
static func address() -> String:
	var lobby := Online.address()
	return "" if lobby.is_empty() else "http" + lobby.trim_prefix("ws").trim_suffix("/ws") + "/report"


## Ausweg ohne Vermittlung: Formular auf GitHub, abschicken muss man dort selbst.
func _by_hand(why: String) -> void:
	_busy = false
	var page := ISSUES + "new?title=" + title().uri_encode() + "&body="
	var body := ticket_text()
	while (page + body.uri_encode()).length() > LONGEST_LINK:
		body = body.left(int(body.length() * 0.9))
	_say(why + " You can post it yourself on GitHub instead, you need an account there. Your text is already filled in.", page + body.uri_encode(), "Open the form on GitHub")
	_refresh()


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_by_hand("No connection to the report service.")
	elif code == 201:
		_busy = false
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		var number := int(data.get("number", 0)) if data is Dictionary else 0
		_text.text = ""
		_say("Thanks! This is ticket no. %d." % number, ISSUES + str(number) if number > 0 else "", "View the ticket")
		_refresh()
	elif code == 429:
		_by_hand("Too many reports just now, try again later.")
	else:
		_by_hand("The report service is not available right now.")
