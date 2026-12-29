class_name Net
extends Node
## Gemeinsame Baustelle: Einer hostet und rechnet, die anderen schicken ihm Bitten und bekommen den Stand zurück.
## Alle reden nur mit dem Host. Bewegungen gehen unzuverlässig und oft, alles am Bau zuverlässig.
## Wie die Verbindung zustande kommt (lokales Netz oder Internet), ist dieser Klasse egal.

signal changed                          ## Status oder Mitspieler geändert
signal notice(text: String)
signal welcomed(world: Dictionary)      ## Gast: Baustelle des Hosts mit Spielstand
signal said(pid: int, text: String)      ## Zeile im Textchat, auch die eigene
signal marked(pid: int, at: Vector3, normal: Vector3)      ## jemand zeigt auf eine Stelle, auch ich selbst
signal shoved(kind: int, from: int, to: int, dir: Vector3, end: Vector3)     ## Schuss oder Hammer-Schubs, to ist 0 ohne Treffer
signal ended(why: String)               ## Verbindung weg oder abgelehnt

enum { SOLO, JOINING, GUEST, HOST }

const PROTOCOL := 11                     ## Hochzählen, sobald alte Versionen nicht mehr mitspielen können
const MAX_PLAYERS := 8
const PORT := 47810
const NAME_LENGTH := 18
const CHAT_LENGTH := 160
const CHAT_BURST := 5                   ## so viele Zeilen gehen in CHAT_TIME Sekunden
const CHAT_TIME := 8.0
const SEND := 0.05                      ## Bewegung, 20 mal je Sekunde
const FLUSH := 0.033                    ## Bau, höchstens 30 mal je Sekunde
const MARK_BURST := 5                   ## so viele Markierungen gehen in MARK_TIME Sekunden
const MARK_TIME := 6.0
const REACH := 6.0                      ## so nah muss man zum Weitergeben sein, ohne "Zuwerfen"
const VOICE_FULL := 4.0                 ## bis hier hört man Stimmen in voller Lautstärke
const VOICE_END := 40.0                 ## ab hier gar nicht mehr
const RADIO_FROM := 10.0                ## näher hört man sich auch beim Funken direkt

## Was nach dem Neuladen der Szene passieren soll: {"load": Kennung}, {"new": Name}, {"code": …} oder {"address": …, "port": …}
static var next := {}

var state := SOLO
var site: Site
var player: Player
var worker: Worker
var sounds: Sounds
var world_id := ""
var world_name := ""
var key := ""                           ## geheimer Schlüssel dieser Installation, daraus entsteht die Spieler-Nummer
var my_name := "Builder"
var my_color := 0
var people := {}                        ## pid -> {name, color}, mit mir selbst
var mates := {}                         ## pid -> Mate
var muted := {}                         ## pid -> true, gilt nur bei mir

var _pids := {}                         ## Host: Verbindung -> pid
var _waiting := {}                      ## Host: verbunden, aber noch nicht angemeldet
var _parts := {}                        ## Host: was seit dem letzten Paket neu ist
var _bags := {}
var _glass := false              ## Scheiben haben sich geändert
var _broken := []
var _field := false              ## Kisten, Lampen, Robos oder Drohnen haben sich geändert
var _owned := []
var _purse := false
var _shots := {}                        ## Host: [Spieler, Art] -> Zeit des letzten Schusses oder Schubsers
var _marks := {}                        ## Spieler -> Zeiten der letzten Markierungen
var _lines := {}                        ## Spieler -> Zeiten der letzten Chatzeilen
var _hits := {}                         ## Host: Spieler -> Zeit, zu der er zuletzt getroffen wurde
var _send_wait := 0.0
var _flush_wait := 0.0
var _clock_wait := 0.0
var _join_wait := 0.0


static func pid_of(secret: String, again := 0) -> int:
	return ("0x" + (secret + ("#%d" % again if again else "")).sha256_text().left(12)).hex_to_int()


static func clean(text: String, length: int) -> String:
	var out := ""
	for c in text.strip_edges():
		# Steuerzeichen und unsichtbare Richtungszeichen fallen weg.
		var u := c.unicode_at(0)
		if u >= 32 and u != 127 and not (u >= 0x200B and u <= 0x200F) and not (u >= 0x2028 and u <= 0x202E) and not (u >= 0x2066 and u <= 0x2069):
			out += c
	return out.left(length)


func _ready() -> void:
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_open_valve(id)
		if state == HOST:
			_waiting[id] = 8.0)
	multiplayer.peer_disconnected.connect(_on_gone)
	multiplayer.connected_to_server.connect(func() -> void: _knock.rpc_id(1, PROTOCOL, key, my_name, my_color))
	multiplayer.connection_failed.connect(func() -> void: _end("No connection to the host"))
	multiplayer.server_disconnected.connect(func() -> void: _end("The host has left"))
	site.part_changed.connect(func(id: int) -> void:
		_parts[id] = true
		_purse = true)
	site.player_changed.connect(func(pid: int) -> void: _bags[pid] = true)
	site.money_changed.connect(func(_m: float) -> void: _purse = true)
	site.bought.connect(func(pid: int, id: String) -> void: _owned.append([pid, id]))
	site.given.connect(_on_given)
	site.boosted.connect(func(pid: int) -> void: _bags[pid] = true)
	site.field.changed.connect(func() -> void: _field = true)
	site.paid.connect(func(kind: String, amount: float) -> void:
		if state == HOST:
			for id: int in _pids:
				_paid.rpc_id(id, kind, amount))
	site.pane_changed.connect(func(_id: int) -> void: _glass = true)
	site.pane_broken.connect(func(id: int, at: Transform3D) -> void: _broken.append([id, at]))


# --- Sitzung beginnen und beenden ---

## Vor jedem Start: ich selbst, mit der Figurfarbe aus dem Profil
func me() -> void:
	people = {player.pid: {"name": my_name, "color": my_color}}


func host(peer: MultiplayerPeer) -> void:
	_close()
	me()
	multiplayer.multiplayer_peer = peer
	state = HOST
	changed.emit()


func join(peer: MultiplayerPeer) -> void:
	_close()
	multiplayer.multiplayer_peer = peer
	state = JOINING
	_join_wait = 20.0
	changed.emit()


## ENet wirft nach einem Ruckler von sich aus Pakete weg, dann fehlen Stücke der Stimme. Hier darf alles durch.
func _open_valve(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and peer.get_peer(id):
		peer.get_peer(id).throttle_configure(5000, 2, 0)


func active() -> bool:
	return state == GUEST or state == HOST


func leave() -> void:
	if state == SOLO:
		return
	_close()
	me()
	changed.emit()


func _end(why: String) -> void:
	if state == SOLO:
		return
	leave()
	ended.emit(why)


func _close() -> void:
	state = SOLO
	site.remote = Callable()
	for pid: int in mates.keys():
		_drop(pid)
	_pids.clear()
	_waiting.clear()
	muted.clear()
	_lines.clear()
	var old := multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if old:
		old.close()


func _exit_tree() -> void:
	_close()


func kick(pid: int) -> void:
	for id: int in _pids:
		if _pids[id] == pid:
			_refuse(id, "The host removed you from the site")
			return


# --- Anmeldung ---

func _on_gone(id: int) -> void:
	_waiting.erase(id)
	if state != HOST or not _pids.has(id):
		return
	var pid: int = _pids[id]
	_pids.erase(id)
	notice.emit("%s left" % people[pid].name)
	people.erase(pid)
	_share_people()


func _refuse(id: int, why: String) -> void:
	_refused.rpc_id(id, why)
	_waiting[id] = 0.6


@rpc("any_peer", "reliable")
func _knock(protocol: int, secret: String, who: String, color: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or _pids.has(id) or not _waiting.has(id):
		return
	if protocol != PROTOCOL:
		_refuse(id, "Different game versions. Please update both")
		return
	if secret.length() < 16 or secret.length() > 64:
		_refuse(id, "Something is wrong with this player")
		return
	# Zweites Fenster auf demselben PC: eigene Nummer. Eine tote Verbindung wird dagegen abgelöst.
	var pid := pid_of(secret)
	var again := 1
	while people.has(pid):
		if mates.has(pid) and mates[pid].silent() > 3.0:
			for old: int in _pids.keys():
				if _pids[old] == pid:
					_pids.erase(old)
					multiplayer.multiplayer_peer.disconnect_peer(old)
			people.erase(pid)
			_drop(pid)
			break
		again += 1
		pid = pid_of(secret, again)
	if people.size() >= MAX_PLAYERS:
		_refuse(id, "The site is full")
		return
	_flush()
	_waiting.erase(id)
	var taken := people.values().map(func(p: Dictionary) -> int: return p.color)
	color = clampi(color, 0, Robot.COLORS.size() - 1)
	while taken.has(color):              # jede Helmfarbe gibt es nur einmal
		color = (color + 1) % Robot.COLORS.size()
	who = clean(who, NAME_LENGTH)
	site.join(pid)
	_pids[id] = pid
	people[pid] = {"name": who if who else "Builder", "color": color}
	_welcome.rpc_id(id, pid, {"id": world_id, "name": world_name, "site": site.to_dict()}, people)
	_field = true
	notice.emit("%s joined" % people[pid].name)
	_share_people()


@rpc("authority", "reliable")
func _refused(why: String) -> void:
	_end(clean(why, 120))


@rpc("authority", "reliable")
func _welcome(pid: int, world: Dictionary, all: Dictionary) -> void:
	if state != JOINING:
		return
	state = GUEST
	player.pid = pid
	world_id = str(world.get("id", ""))
	world_name = clean(str(world.get("name", "")), 30)
	site.remote = func(what: StringName, args: Array) -> void: _ask.rpc_id(1, what, args)
	welcomed.emit(world)
	_everyone(all)


func _share_people() -> void:
	for id: int in _pids:
		_everyone.rpc_id(id, people)
	_everyone(people)


@rpc("authority", "reliable")
func _everyone(all: Dictionary) -> void:
	var before := people
	people = {}
	for pid: Variant in all:
		if pid is int and all[pid] is Dictionary:
			site.join(pid)
			people[pid] = {"name": clean(str(all[pid].get("name", "")), NAME_LENGTH), "color": clampi(int(all[pid].get("color", 0)), 0, Robot.COLORS.size() - 1)}
	for pid: int in mates.keys():
		if not people.has(pid):
			if state == GUEST:
				notice.emit("%s left" % before.get(pid, {"name": "Somebody"}).name)
			_drop(pid)
	for pid: int in people:
		if pid != player.pid and not mates.has(pid):
			if state == GUEST and before.has(player.pid):
				notice.emit("%s joined" % people[pid].name)
			var m := Mate.new()
			m.pid = pid
			m.title = people[pid].name
			m.color = people[pid].color
			m.sounds = sounds
			m.site = site
			mates[pid] = m
			add_child(m)
	changed.emit()


func _drop(pid: int) -> void:
	if state == HOST and mates.has(pid):      # wer geht, lässt Glas und Kiste los, auch mitten in der Luft
		var at: Vector3 = mates[pid].global_position
		var land := Panes.landing(player.get_world_3d(), at + Vector3.UP * 0.5)
		if site.carrying(pid) >= 0:
			site.pane_drop(pid, Transform3D(Basis(), land), Panes.drop_height(at.y, land.y))
		site.field.drop_of(pid, land)
	if mates.has(pid):
		mates[pid].queue_free()
		mates.erase(pid)


# --- Bau ---

@rpc("any_peer", "reliable")
func _ask(what: StringName, args: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or not _pids.has(id):
		return
	var pid: int = _pids[id]
	if what == &"give" and args.size() == 3 and args[1] is int and _place(pid).distance_to(_place(args[0] if args[0] is int else 0)) > (Worker.THROW + 3.0 if site.has(pid, "vg") else REACH):
		return
	if what == &"pane_join" and args.size() == 1 and _place(pid).distance_to(_place(args[0] if args[0] is int else 0)) > REACH:
		return
	site.request(pid, what, args)
	_bags[pid] = true        # auch angefangene Stücke mitteilen


func _place(pid: int) -> Vector3:
	return player.global_position if pid == player.pid else (mates[pid].global_position if mates.has(pid) else Vector3.INF)


func _on_given(from: int, to: int, material: int, count: int) -> void:
	if to == player.pid:
		_got(from, material, count)
	elif state == HOST:
		for id: int in _pids:
			if _pids[id] == to:
				_got.rpc_id(id, from, material, count)


signal received(from: String, material: int, count: int)

@rpc("authority", "reliable")
func _got(from: int, material: int, count: int) -> void:
	if material >= 0 and material < 3:
		received.emit(people.get(from, {"name": "Somebody"}).name, material, count)


## Alles Neue seit dem letzten Mal an die Gäste
func _flush() -> void:
	if state == HOST and not _pids.is_empty() and (_purse or not _parts.is_empty() or not _bags.is_empty() or not _owned.is_empty()):
		var ids := PackedInt32Array(_parts.keys())
		var values := PackedFloat32Array()
		for id in ids:
			values.append(site.done[id])
		var bags := {}
		for pid: int in _bags:
			bags[pid] = site.pockets(pid)
		for id: int in _pids:
			_news.rpc_id(id, ids, values, site.money, bags, _owned, site.pack_turns(_parts.keys()))
	if state == HOST and _glass:
		for id: int in _pids:
			_panes.rpc_id(id, site.pack_panes(), _broken)
	if state == HOST and _field:
		for id: int in _pids:
			_things.rpc_id(id, site.field.pack(), site.field.pack_moving())
	_field = false
	_glass = false
	_broken.clear()
	_parts.clear()
	_bags.clear()
	_owned.clear()
	_purse = false


@rpc("authority", "reliable")
func _news(ids: PackedInt32Array, values: PackedFloat32Array, purse: float, bags: Dictionary, owned: Array, turns: Dictionary) -> void:
	if state == GUEST:
		site.apply(ids, values, purse, bags, owned, turns)


@rpc("authority", "reliable")
func _panes(all: Array, broken: Array) -> void:
	if state != GUEST:
		return
	site.unpack_panes(all)
	for b: Variant in broken:
		if b is Array and b.size() == 2 and b[0] is int and b[1] is Transform3D:
			site.pane_broken.emit(b[0], b[1])


@rpc("authority", "reliable")
func _things(all: Array, moving: Array) -> void:
	if state == GUEST:
		site.field.unpack(all, moving)


@rpc("authority", "reliable")
func _paid(kind: String, amount: float) -> void:
	if state == GUEST and is_finite(amount):
		site.paid.emit(kind.left(20), amount)


@rpc("authority", "reliable")
func _time(clock: float) -> void:
	if state == GUEST and is_finite(clock):
		site.set_time(clock)


# --- Schubsen ---

## Ich habe geschossen oder mit dem Hammer geschubst. Anzeigen darf ich das gleich, ob es trifft, sagt der Host.
func shove(kind: int, dir: Vector3, to: int, end: Vector3) -> void:
	if state == GUEST:
		_shove.rpc_id(1, kind, dir, to, end)
	elif state == HOST:
		_judge(player.pid, kind, dir, to, end)


@rpc("any_peer", "reliable")
func _shove(kind: int, dir: Vector3, to: int, end: Vector3) -> void:
	var pid: int = _pids.get(multiplayer.get_remote_sender_id(), 0)
	if state == HOST and mates.has(pid):
		_judge(pid, kind, dir, to, end)


func _judge(from: int, kind: int, dir: Vector3, to: int, end: Vector3) -> void:
	var gun := kind == Prank.RIFLE
	if site.peaceful or not dir.is_finite() or not end.is_finite() or absf(dir.length() - 1.0) > 0.01 or kind != Prank.HAMMER and not gun:
		return
	if gun and not site.has(from, "sn") or site.busy(from) or end.distance_to(_place(from)) > Prank.RANGE + 5.0:
		return
	var now := Time.get_ticks_msec() * 0.001
	if now - _shots.get([from, kind], -100.0) < (Prank.RELOAD if gun else Prank.WHACK_WAIT) - 0.3:      # etwas Luft für schwankende Laufzeit
		return
	_shots[[from, kind]] = now
	if not _fair(from, gun, dir, to) or now - _hits.get(to, -100.0) < Prank.SAFE:
		to = 0
	if to != 0:
		_hits[to] = now
		site.tally.add(from, "shoves")
		site.tally.add(to, "shoved")
	for id: int in _pids:
		_shoved.rpc_id(id, kind, from, to, dir, end)
	shoved.emit(kind, from, to, dir, end)


## Stimmt der gemeldete Treffer mit dem überein, was der Host sieht? Beide Figuren sind hier etwas veraltet.
func _fair(from: int, gun: bool, dir: Vector3, to: int) -> bool:
	if to == from or not people.has(to) or to != player.pid and (not mates.has(to) or mates[to].silent() > 1.5):
		return false
	var eye := _place(from) + Vector3(0, Player.EYE, 0)
	var goal := _place(to) + Vector3(0, 0.95, 0)
	var far := eye.distance_to(goal)
	if far > (Prank.RANGE + 3.0 if gun else Prank.WHACK_REACH + 1.8):
		return false
	var speed: float = (player.velocity if to == player.pid else mates[to].robot.velocity).length()
	var miss := goal.distance_to(eye + dir * maxf(0.0, (goal - eye).dot(dir)))
	if miss > 1.6 + 0.35 * speed:
		return false
	var space := player.get_world_3d().direct_space_state
	for up: float in [0.7, 0.0, -0.6]:       # freie Sicht auf Kopf, Bauch oder Beine
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, goal + Vector3(0, up, 0), 1)).is_empty():
			return true
	return false


@rpc("authority", "reliable")
func _shoved(kind: int, from: int, to: int, dir: Vector3, end: Vector3) -> void:
	if state == GUEST and dir.is_finite() and end.is_finite():
		shoved.emit(kind, from, to, dir, end)


## Nur der Host stellt ein, ob geschubst werden darf.
func set_peaceful(on: bool) -> void:
	if state != SOLO and state != HOST:
		return
	site.peaceful = on
	for id: int in _pids:
		_peace.rpc_id(id, on)
	changed.emit()


@rpc("authority", "reliable")
func _peace(on: bool) -> void:
	if state == GUEST and on != site.peaceful:
		site.peaceful = on
		notice.emit("The host turned peaceful %s" % ("on" if on else "off"))
		changed.emit()


# --- Bewegung ---

func _process(delta: float) -> void:
	if state == SOLO:
		_flush()
		return
	if state == JOINING:
		_join_wait -= delta
		if _join_wait <= 0.0:
			_end("The host is not responding")
		return
	for id: int in _waiting.keys():
		_waiting[id] -= delta
		if _waiting[id] <= 0.0:
			_waiting.erase(id)
			if id in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(id)
			_on_gone(id)
	_send_wait -= delta
	if _send_wait <= 0.0:
		_send_wait = SEND
		var mine := Mate.pack(player, worker, people[player.pid].color)
		if state == GUEST:
			_move.rpc_id(1, mine)
		else:
			for id: int in _pids:
				var all := mine.duplicate()
				for pid: int in mates:
					if pid != _pids[id] and mates[pid].raw.size() == Mate.BYTES:
						all.append_array(mates[pid].raw)
				_moves.rpc_id(id, all)
	if state != HOST:
		return
	_flush_wait -= delta
	if _flush_wait <= 0.0:
		_flush_wait = FLUSH
		_flush()
	_clock_wait -= delta
	if _clock_wait <= 0.0:
		_clock_wait = 5.0
		for id: int in _pids:
			_time.rpc_id(id, site.clock)


@rpc("any_peer", "unreliable", "call_remote", 1)
func _move(data: PackedByteArray) -> void:
	var pid: int = _pids.get(multiplayer.get_remote_sender_id(), 0)
	if state == HOST and mates.has(pid) and data.size() == Mate.BYTES:
		data[0] = people[pid].color
		mates[pid].receive(data)


## Mehrere Figuren hintereinander, erkannt an der Helmfarbe
@rpc("authority", "unreliable", "call_remote", 1)
func _moves(data: PackedByteArray) -> void:
	if state != GUEST:
		return
	for i in data.size() / Mate.BYTES:
		var one := data.slice(i * Mate.BYTES, (i + 1) * Mate.BYTES)
		for m: Mate in mates.values():
			if m.color == one[0]:
				m.receive(one)


# --- Textchat ---

## Zeile an alle auf der Baustelle. false, wenn es gerade zu viele sind.
func write(text: String) -> bool:
	text = clean(text, CHAT_LENGTH)
	if not active() or text == "":
		return true
	if not _may(_lines, player.pid, CHAT_TIME, CHAT_BURST):
		return false
	if state == GUEST:
		_say.rpc_id(1, text)
	else:
		_spread_line(player.pid, text)
	return true


## Höchstens "most" Mal in "time" Sekunden
static func _may(log: Dictionary, pid: int, time: float, most: int) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var last: Array = log.get(pid, []).filter(func(t: float) -> bool: return now - t < time)
	log[pid] = last
	if last.size() >= most:
		return false
	last.append(now)
	return true


@rpc("any_peer", "reliable")
func _say(text: String) -> void:
	var pid: int = _pids.get(multiplayer.get_remote_sender_id(), 0)
	if state != HOST or not mates.has(pid) or text.length() > CHAT_LENGTH:
		return
	text = clean(text, CHAT_LENGTH)
	if text and _may(_lines, pid, CHAT_TIME * 0.75, CHAT_BURST):      # etwas Spielraum, falls sich Zeilen unterwegs stauen
		_spread_line(pid, text)


func _spread_line(from: int, text: String) -> void:
	for id: int in _pids:
		_said.rpc_id(id, from, text)
	_read_line(from, text)


@rpc("authority", "reliable")
func _said(from: int, text: String) -> void:
	if state == GUEST:
		_read_line(from, clean(text, CHAT_LENGTH))


func _read_line(from: int, text: String) -> void:
	if people.has(from) and not muted.has(from):
		said.emit(from, text)


# --- Markierungen ---

## Auf eine Stelle zeigen, geht auch allein. false, wenn es gerade zu viele sind.
func mark(at: Vector3, normal: Vector3) -> bool:
	if not _may(_marks, player.pid, MARK_TIME, MARK_BURST):
		return false
	if state == GUEST:
		_mark.rpc_id(1, at, normal)
	else:
		_spread_mark(player.pid, at, normal)
	return true


static func _real(at: Vector3, normal: Vector3) -> bool:
	return at.is_finite() and at.length() < 500.0 and normal.is_finite() and absf(normal.length() - 1.0) < 0.01


@rpc("any_peer", "reliable")
func _mark(at: Vector3, normal: Vector3) -> void:
	var pid: int = _pids.get(multiplayer.get_remote_sender_id(), 0)
	if state == HOST and mates.has(pid) and _real(at, normal) and _may(_marks, pid, MARK_TIME * 0.75, MARK_BURST):
		_spread_mark(pid, at, normal)


func _spread_mark(from: int, at: Vector3, normal: Vector3) -> void:
	for id: int in _pids:
		_marked.rpc_id(id, from, at, normal)
	marked.emit(from, at, normal)


@rpc("authority", "reliable")
func _marked(from: int, at: Vector3, normal: Vector3) -> void:
	if state == GUEST and people.has(from) and _real(at, normal):
		marked.emit(from, at, normal)


# --- Zahlen für die Tafel am Ende ---

## Gast: was seit der letzten Meldung geschehen ist
func report(what: Dictionary) -> void:
	_report.rpc_id(1, what)


@rpc("any_peer", "reliable")
func _report(what: Dictionary) -> void:
	var pid: int = _pids.get(multiplayer.get_remote_sender_id(), 0)
	if state == HOST and mates.has(pid) and what.size() <= Tally.KEYS.size():
		site.tally.take(pid, what)


func share_tally() -> void:
	for id: int in _pids:
		_tally.rpc_id(id, site.tally.pack())


@rpc("authority", "reliable")
func _tally(all: Dictionary) -> void:
	if state == GUEST:
		site.tally.unpack(all, false)


# --- Stimme ---

static func loudness(away: float) -> float:
	return pow(1.0 - clampf((away - VOICE_FULL) / (VOICE_END - VOICE_FULL), 0.0, 1.0), 2.0)


## Eigenes Sprachpaket verschicken. Es geht an die, die nah genug stehen, und mit gedrückter Funktaste an alle mit Funkgerät.
func speak(data: PackedByteArray, radio := false) -> void:
	if state == GUEST:
		_voice.rpc_id(1, data, radio)
	elif state == HOST:
		_spread_voice(player.pid, data, radio)


@rpc("any_peer", "unreliable", "call_remote", 2)
func _voice(data: PackedByteArray, radio: bool) -> void:
	var pid: int = _pids.get(multiplayer.get_remote_sender_id(), 0)
	if state != HOST or not mates.has(pid) or data.size() != VoiceCodec.BYTES:
		return
	_spread_voice(pid, data, radio)
	var way := _way(pid, player.pid, radio)
	if way >= 0:
		_hear(pid, data, way == 1)


## Wie eine Stimme ankommt: 0 direkt, 1 über Funk, -1 gar nicht
func _way(from: int, to: int, radio: bool) -> int:
	var far := _place(from).distance_to(_place(to))
	if radio and far > RADIO_FROM and site.has(from, "wt") and site.has(to, "wt"):
		return 1
	return 0 if far < VOICE_END else -1


func _spread_voice(from: int, data: PackedByteArray, radio: bool) -> void:
	for id: int in _pids:
		var to: int = _pids[id]
		var way := _way(from, to, radio) if to != from else -1
		if way >= 0:
			_voice_of.rpc_id(id, from, data, way == 1)


@rpc("authority", "unreliable", "call_remote", 2)
func _voice_of(from: int, data: PackedByteArray, radio: bool) -> void:
	if state == GUEST:
		_hear(from, data, radio)


func _hear(from: int, data: PackedByteArray, radio: bool) -> void:
	if mates.has(from) and not muted.has(from):
		(mates[from].radio if radio else mates[from].voice).push(data)
