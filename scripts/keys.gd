class_name Keys
extends RefCounted
## Tastenbelegung: jede Handlung hat eine Taste, einstellbar im Menü unter Controls.
## Texte im Spiel schreiben {use} statt F, text() setzt die eingestellte Taste ein.
## Tasten zählen nach ihrem Platz auf der Tastatur. Maustasten stehen als negative Zahl.
## Esc, linke und rechte Maustaste und das Mausrad sind fest.

const LIST := [
	["Moving", [["forward", "Forward", KEY_W], ["left", "Left", KEY_A], ["back", "Back", KEY_S], ["right", "Right", KEY_D], ["jump", "Jump, jetpack", KEY_SPACE], ["sprint", "Sprint, afterburner", KEY_SHIFT], ["down", "Sink with hover jets", KEY_CTRL]]],
	["Building", [["hammer", "Hammer", KEY_1], ["saw", "Saw", KEY_2], ["screw", "Screwdriver", KEY_3], ["use", "Use, gadget", KEY_F], ["carry", "Carry a crate", KEY_G], ["drone", "Drone deliveries", KEY_R]]],
	["Gadgets", [["wheel", "Choose a gadget (hold)", -MOUSE_BUTTON_MIDDLE], ["next", "Next gadget", KEY_B], ["lamp", "Headlamp", KEY_E], ["scan", "Scanner", KEY_C], ["map", "Blueprint map", KEY_M]]],
	["Team", [["mark", "Set a marker", KEY_X], ["chat", "Text chat", KEY_ENTER], ["mic", "Microphone on or off", KEY_V], ["radio", "Walkie-talkie (hold)", KEY_Q]]],
	["Window", [["full", "Fullscreen", KEY_F11]]],
]

static var codes := _defaults()
static var version := 0             ## zählt mit, damit Anzeigen ihre Texte erneuern


static func _defaults() -> Dictionary:
	var out := {}
	for g: Array in LIST:
		for a: Array in g[1]:
			out[a[0]] = int(a[2])
	return out


static func is_default() -> bool:
	return codes == _defaults()


static func reset() -> void:
	codes = _defaults()
	version += 1


static func title(id: String) -> String:
	for g: Array in LIST:
		for a: Array in g[1]:
			if a[0] == id:
				return a[1]
	return ""


## Welche Handlung auf dieser Taste liegt, leer ohne
static func action(code: int) -> String:
	if code == KEY_KP_ENTER:
		code = KEY_ENTER
	var id: Variant = codes.find_key(code)
	return id if id != null else ""


static func is_key(id: String, code: int) -> bool:
	return action(code) == id


static func down(id: String) -> bool:
	var c: int = codes[id]
	return Input.is_mouse_button_pressed(-c) if c < 0 else Input.is_physical_key_pressed(c)


static func allowed(code: int) -> bool:
	return code in [-MOUSE_BUTTON_MIDDLE, -MOUSE_BUTTON_XBUTTON1, -MOUSE_BUTTON_XBUTTON2] if code < 0 else code not in [KEY_NONE, KEY_ESCAPE, KEY_META, KEY_PRINT, KEY_UNKNOWN]


## Neue Taste. Lag dort schon etwas, tauschen beide, so bleibt nie etwas ohne Taste oder doppelt belegt.
## Gibt die andere Handlung zurück, leer, wenn die Taste frei war.
static func bind(id: String, code: int) -> String:
	if code == KEY_KP_ENTER:
		code = KEY_ENTER
	if not codes.has(id) or not allowed(code):
		return ""
	var other := action(code)
	if other == id:
		return ""
	if other:
		codes[other] = codes[id]
	codes[id] = code
	version += 1
	return other


static func label(id: String) -> String:
	return name_of(codes[id])


static func name_of(code: int) -> String:
	if code < 0:
		return {MOUSE_BUTTON_MIDDLE: "Middle mouse", MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}.get(-code, "Mouse %d" % -code)
	var key := code as Key
	if DisplayServer.get_name() != "headless" and code < KEY_SPECIAL:      # was auf der Taste steht, zum Beispiel Z statt Y
		var shown := DisplayServer.keyboard_get_label_from_physical(key)
		if shown != KEY_NONE:
			key = shown
	return OS.get_keycode_string(key)


## Setzt die Tasten in einen Text ein: "Press {map}" wird zu "Press M".
static func text(t: String) -> String:
	if "{" not in t:
		return t
	for id: String in codes:
		if "{" + id + "}" in t:
			t = t.replace("{" + id + "}", label(id))
	return t


static func load_from(f: ConfigFile) -> void:
	codes = _defaults()
	version += 1
	var all := codes.duplicate()
	for id: String in all:
		var v: Variant = f.get_value("keys", id, all[id])
		if v is int and allowed(v):
			all[id] = v
	var used := {}
	for id: String in all:
		if used.has(all[id]):        # von Hand bearbeitete Datei mit doppelten Tasten
			return
		used[all[id]] = true
	codes = all


static func save_to(f: ConfigFile) -> void:
	for id: String in codes:
		f.set_value("keys", id, codes[id])
