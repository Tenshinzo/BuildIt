class_name Gadgets
extends Node
## Alles, was man mit einer Taste auslöst: Das Auswahlrad auf der Mausradtaste oder B wählt eines der gekauften Geräte, F benutzt es.
## Schaut man etwas an, das man benutzen kann, gilt F dafür. G trägt Kisten.
## Mit „Unequip“ ist kein Gerät gewählt, dann kann F auch keines aus Versehen auslösen.

## Kennung des Upgrades -> Hinweis
const LIST := {
	"vk": "Set down the crate",
	"wl": "Set down the steel cart",
	"wk": "Mark a spot for the crane",
	"vd": "Call the drone",
	"ms": "Fire the grappling hook",
	"mz": "Set the zip line",
	"mr": "Recall",
	"ro": "Send the robots here",
	"ia": "Set down a work lamp",
	"im": "Set down the floodlight mast",
	"iv": "Preview this section",
	"if": "Colour filter",
	"sn": "Get out the sniper rifle",
}
const WIDE := "      "           ## trennt im Hinweis das Gerät vom Rad
const NONE := "none"             ## Feld „Unequip“
const RECALL := 600.0
const RECALL_BACK := 120.0       ## so lange kann man zurückspringen
const HOOK := 20.0

var game: Node
var current := ""
var filter := false
var preview := 0.0
var recall := 0.0                ## bis zum nächsten Rückruf
var back := Vector3.INF          ## Rückweg des Rückrufs
var _back_left := 0.0
var _first := Vector3.INF        ## erstes Ende der Seilrutsche
var _hook_wait := 0.0


func _ready() -> void:
	game.site.bought.connect(func(pid: int, id: String) -> void:
		if LIST.has(id) and (pid == game.player.pid or game.site.shared.has(id)):
			if pid == game.player.pid or current == "":
				current = id)


func owned() -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST:
		if game.site.has(game.player.pid, id):
			out.append(id)
	return out


## Felder des Rads: oben immer „Unequip“, danach die Geräte. Leer, solange man keines besitzt.
func choices() -> Array[String]:
	var out := owned()
	if out:
		out.push_front(NONE)
	return out


## Das gewählte Gerät, NONE nach „Unequip“, leer ohne Geräte
func _chosen() -> String:
	var all := choices()
	if current not in all:
		current = "" if all.is_empty() else all[1]
	return current


func choose(id: String) -> void:
	if id != "sn":
		game.prank.put_away()
	if id != current:
		current = id
		_first = Vector3.INF
		game.sounds.play("swap")


func next() -> void:
	var all := choices()
	if all:
		choose(all[(all.find(_chosen()) + 1) % all.size()])


## Welches Symbol zum Hinweis gehört
func icon() -> String:
	var pid: int = game.player.pid
	if game.site.field.hauling(pid) >= 0:
		return "vk"
	if game.site.field.pushing(pid) >= 0:
		return "wl"
	return "sn" if game.prank.out else _chosen()


## Text für die Anzeige, leer ohne Geräte
func hint() -> String:
	if _chosen() == "":
		return ""
	var site: Site = game.site
	var p: Player = game.player
	if p.bearing:
		return "[{carry}]  Set it down"
	if site.field.hauling(p.pid) >= 0:
		return "[{carry}]  Set the crate down"
	if site.field.pushing(p.pid) >= 0:
		return "[{carry}]  Let go of the cart"
	if game.prank.out:
		return game.prank.hint()
	if current == NONE:
		return "No gadget selected      [Hold {wheel}]  Choose"
	var text: String = LIST[current]
	match current:
		"vk":
			if site.field.count(Field.CRATE) >= site.field.most(Field.CRATE):
				text = "Move an empty crate here"
		"wl":
			if site.field.count(Field.CART):
				text = "Move the empty cart here"
		"wk":
			if not site.field.crane.is_empty():
				var h := _aim(40.0)
				if h and site.field.near_crane(h.position):
					text = "Remove the crane spot"
		"vd":
			var wait: float = site.players[p.pid].drone
			text = "Drone is back in %d s" % ceili(wait) if wait > 0.0 else "Drone: bring %s" % Yard.NAMES[game.worker.tool].to_lower()
		"mz":
			if _first != Vector3.INF:
				text = "Zip line: choose the other end"
		"mr":
			if back != Vector3.INF:
				text = "Go back to work"
			elif recall > 0.0:
				text = "Recall ready in %d:%02d" % [int(recall) / 60, int(recall) % 60]
			else:
				text = "Recall to the workbench"
		"if":
			text = "Colour filter: %s" % ("on" if filter else "off")
	return "%s%s%s" % ["" if game.worker.can_use() else "[{use}]  ", text, "      [Hold {wheel}]  Choose"]


func _process(delta: float) -> void:
	recall = maxf(0.0, recall - delta)
	_hook_wait -= delta
	if back != Vector3.INF:
		_back_left -= delta
		if _back_left <= 0.0:
			back = Vector3.INF
	if preview > 0.0:
		preview -= delta
		if preview <= 0.0:
			_show_preview(false)
	var want: int = game.worker.tool if filter else -1
	if PartView.filter != want:
		PartView.filter = want
		for v: PartView in game.views:
			v.refilter()


## Fester Punkt unter dem Fadenkreuz
func _aim(far: float) -> Dictionary:
	var cam: Camera3D = game.player.cam
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * far, 1)
	return cam.get_world_3d().direct_space_state.intersect_ray(q)


## Ebene Stelle vor dem Spieler zum Abstellen, mit der Vorderseite in Blickrichtung
func _floor() -> Transform3D:
	var p: Player = game.player
	var turn := Basis(Vector3.UP, p.yaw)
	var h := _aim(4.5)
	var at := p.global_position - turn.z * 1.3
	if h and h.normal.y > 0.8:
		at = h.position
	var off := at - p.global_position
	off.y = 0.0
	if off.length() < 1.0:
		at = p.global_position - turn.z * 1.0
	var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 3.0, 1)
	h = p.get_world_3d().direct_space_state.intersect_ray(down)
	return Transform3D(turn, h.position) if h and h.normal.y > 0.8 else Transform3D(turn, Vector3.INF)


func use() -> void:
	var f: Field = game.site.field
	var pid: int = game.player.pid
	if game.prank.out:
		game.prank.put_away()
		return
	if game.player.bearing:
		game.railway.set_down()
		return
	if f.hands(pid) >= 0:                   # die getragene Kiste abstellen, egal welches Gerät gewählt ist
		var at := _floor()
		var cart := f.pushing(pid)
		if cart >= 0:                         # der Wagen bleibt stehen, wo er ist
			at = game.gear.where(cart)
		var ok := at.origin.is_finite() and f.let_go(pid, at)
		game.sounds.play(("set_steel" if cart >= 0 else "take_wood") if ok else "deny")
		return
	if _chosen() in ["", NONE]:
		return
	if not _do(current):
		game.sounds.play("deny")


## G: Kiste nehmen und wieder abstellen
func carry() -> void:
	var f: Field = game.site.field
	var pid: int = game.player.pid
	if game.prank.out:
		return
	if f.hands(pid) >= 0 or game.player.bearing:
		use()
		return
	var aimed: int = game.worker.use.get("thing", -1)
	if game.worker.use.has("deco"):
		game.railway.act(game.worker.use)
		return
	if game.worker.use.has("cart"):
		game.worker.stop_weld()
		game.sounds.play("take_steel" if f.grab(pid, game.worker.use.cart) else "deny")
	elif f.things.has(aimed) and f.things[aimed].kind == Field.CRATE:
		game.sounds.play("take_wood" if f.grab(pid, aimed) else "deny")


func _do(id: String) -> bool:
	var site: Site = game.site
	var p: Player = game.player
	var f := site.field
	if site.busy(p.pid) and id not in ["if", "iv", "ro", "vd"]:
		return false
	match id:
		"vk", "ia", "im", "wl":
			var at := _floor()
			if not at.origin.is_finite():
				return false
			var ok := f.place(p.pid, {"vk": Field.CRATE, "ia": Field.LAMP, "im": Field.MAST, "wl": Field.CART}[id], at)
			if ok:
				game.sounds.play("set_steel" if id == "wl" else "take_wood")
			elif id == "wl":
				game.hud.toast(Keys.text("The cart is loaded or in use. Look at it and press {carry} to push it"))
			elif id == "vk":
				game.hud.toast(Keys.text("All crates are in use. Look at one and press {carry} to carry it"))
			return ok
		"wk":
			var h := _aim(40.0)
			if not h or h.normal.y < 0.8:
				game.hud.toast("The crane needs firm, level ground")
				return false
			var gone := f.near_crane(h.position)
			var ok := f.set_crane(p.pid, Transform3D(Basis(Vector3.UP, p.yaw), h.position))
			if ok:
				game.sounds.play("marker")
				if gone:
					game.hud.toast("Crane spot removed")
				elif f.missing(h.position) < 0:
					game.hud.toast("Crane spot set. Nothing within %d m needs more steel right now" % int(Field.CRANE_NEED))
			else:
				game.hud.toast("The crane can not reach that far")
			return ok
		"vd":
			var to: int = game.worker.use.get("mate", p.pid)
			return f.call_drone(p.pid, to, game.worker.tool)
		"ms":
			var h := _aim(HOOK)
			if not h or _hook_wait > 0.0 or p.riding() or h.position.y < p.global_position.y + 0.3 or h.position.distance_to(p.global_position) < 2.0:
				return false
			_hook_wait = 1.0
			p.launch(h.position)
			return true
		"mz":
			var h := _aim(Field.ZIP_LONG)
			if not h or h.normal.y < 0.6:
				game.hud.toast("The zip line needs firm, level ground")
				return false
			if _first == Vector3.INF:
				_first = h.position
				game.sounds.play("take_wood")
				return true
			var a := _first
			_first = Vector3.INF
			var ok := f.set_zip(p.pid, a, h.position)
			if ok:
				game.sounds.play("take_wood")
			else:
				game.hud.toast("Both ends must be 3 to %d m apart" % Field.ZIP_LONG)
			return ok
		"mr":
			if back != Vector3.INF:
				p.warp_to(back)
				back = Vector3.INF
				game.sounds.play("buy")
				return true
			if recall > 0.0:
				return false
			back = p.global_position
			_back_left = RECALL_BACK
			recall = RECALL
			p.warp_to(World.DEPOT + Vector3(-0.9, 0.05, 0.0))
			game.sounds.play("buy")
			return true
		"ro":
			var h := _aim(40.0)
			if not h:
				return false
			game.sounds.play("take_screws")
			return f.order(p.pid, h.position)
		"iv":
			preview = 6.0
			_show_preview(true)
			return true
		"if":
			filter = not filter
			return true
		"sn":
			return game.prank.take_out()
	return false


func _show_preview(on: bool) -> void:
	for v: PartView in game.views:
		if v.part.stage <= game.site.stage or not on:
			v.set_preview(on)
