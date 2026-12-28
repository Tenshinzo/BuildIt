class_name Saves
extends RefCounted
## Spielstände nebeneinander, je Gruppe einer: user://worlds/<Kennung>.json
## Auch Gäste behalten den Stand der gemeinsamen Baustelle. So kann jeder aus der Gruppe sie später wieder öffnen.

static var dir := "user://worlds"


static func path(id: String) -> String:
	return "%s/%s.json" % [dir, id]


static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


static func valid(id: String) -> bool:
	return id.length() == 32 and id.is_valid_hex_number()


static func store(id: String, title: String, site: Site, people: Dictionary) -> bool:
	if not valid(id):
		return false
	DirAccess.make_dir_recursive_absolute(dir)
	var points := 0.0
	for d in site.done:
		points += d
	var known := {}
	var old := read(id)
	if old:
		known = old.get("people", {})
	for pid: int in people:
		known[str(pid)] = people[pid]
	var data := {"id": id, "name": title, "saved": int(Time.get_unix_time_from_system()), "points": points, "part": points / site.plan.total_points(), "people": known, "site": site.to_dict()}
	# Erst daneben schreiben, dann tauschen: Ein Absturz mittendrin kostet nie den alten Stand.
	var f := FileAccess.open(path(id) + ".new", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(data)):
		return false
	f.close()
	return DirAccess.rename_absolute(path(id) + ".new", path(id)) == OK


static func read(id: String) -> Dictionary:
	if not valid(id) or not FileAccess.file_exists(path(id)):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path(id))) != OK or not parser.data is Dictionary or not parser.data.get("site") is Dictionary:
		return {}
	return parser.data


## Zuletzt gespielte zuerst
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				var d := read(f.trim_suffix(".json"))
				if d:
					out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saved > b.saved)
	return out


static func discard(id: String) -> void:
	if valid(id):
		OS.move_to_trash(ProjectSettings.globalize_path(path(id)))


## Kommt vom Host ein älterer Stand als mein eigener, bleibt meiner als eigene Welt erhalten.
static func keep_mine(id: String, incoming: float) -> bool:
	var mine := read(id)
	if mine.is_empty() or float(mine.points) <= incoming + 0.5:
		return false
	mine.id = new_id()
	mine.name = str(mine.name).left(21) + " (my copy)"
	var f := FileAccess.open(path(mine.id), FileAccess.WRITE)
	return f != null and f.store_string(JSON.stringify(mine))


static func when(unix: int) -> String:
	var ago := int(Time.get_unix_time_from_system()) - unix
	if ago < 90:
		return "just now"
	if ago < 5400:
		return "%d min ago" % roundi(ago / 60.0)
	if ago < 129600:
		return "%d h ago" % roundi(ago / 3600.0)
	return "%d days ago" % roundi(ago / 86400.0)
