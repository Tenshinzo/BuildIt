class_name Worker
extends Node3D
## Zielen, Werkzeug führen und das Timing der drei Tätigkeiten.
## Meldet Arbeit nur an Site.work() und Site.snap_screw(), ändert den Bau nie selbst.

const REACH := 2.8                          ## ab Auge gemessen, tests/reach.gd beweist, dass das überall reicht
const COVER := 0.32                         ## so dick darf ein Teil vor der Schnittlinie sein, durch das man hindurch sägt
const BEAT := 0.72                          ## Takt der Hammerschläge in Sekunden
const SWEET_BEFORE := 0.10
const SWEET_AFTER := 0.17
const ZONE_END := 0.97                      ## der goldene Bereich beim Schrauben endet hier
const ZONE_SECONDS := 0.26                  ## und dauert mit jedem Schrauber mindestens so lange
const SWAP := 0.55                          ## so lange dauert ein Werkzeugwechsel ohne Gürtel
const THROW := 15.0                         ## so weit kann man Material zuwerfen
const HOLD := REACH + 0.4                   ## angefangene Schnitte und Schrauben halten bis hier
const NAMES: Array[String] = ["Hammer", "Saw", "Screwdriver"]

signal struck(perfect: bool)
signal whacked(to: int)          ## Mitspieler mit dem Hammer geschubst
signal fetched(material: int)
signal bench_used
signal coffee_used
signal gave
signal told(text: String)         ## kurzer Hinweis
signal empty(material: int)

var site: Site
var player: Player
var sounds: Sounds
var views: Array[PartView] = []
var tool := Plan.HAMMER
var target := -1                 ## Bauteil unter dem Fadenkreuz, zum Werkzeug passend
var other := -1                  ## Bauteil, das ein anderes Werkzeug braucht
var deco: Railway                ## Platzhalter und Deko, setzt main.gd
var use := {}                    ## {"bench"}, {"coffee"}, {"supply": 0..2}, {"mate": Spieler}, {"rack": Art}, {"pane": Nummer}, {"slot": Bauteil}, {"weld": Bauteil} oder {"cart": Nummer, "kind": Art}
var held := false                ## linke Maustaste
var take_held := false            ## linke Maustaste nimmt gerade Material
var back_held := false            ## rechte Maustaste legt zurück, füllt ein oder gibt weiter

var beat := 9.0                  ## Zeit seit dem letzten Schlag
var gauge := 0.0                 ## Fortschritt der aktuellen Schraube
var accuracy := 0.0              ## wie genau die Säge geführt wird, 0 bis 1
var working := false
var zone := Vector2(0.80, ZONE_END)          ## goldener Bereich der aktuellen Schraube
var too_far := false
var cut := {}
var swapping := 0.0              ## 1 bis 0, während das Werkzeug gewechselt wird
var rough := false               ## Mitspieler schubsen ist erlaubt, setzt prank.gd
var whack := 9.0                 ## Zeit seit dem letzten Schubs
var whack_at := Vector3.ZERO
var _whack_to := Vector3.UP
var _mate_at := Vector3.INF      ## angesehene Stelle am Mitspieler
var strikes := 0                 ## zählt die Schläge, damit Mitspieler sie sehen

var weld := -1                   ## Bauteil, für das man das Schweiß-Set in der Hand hat
var weld_at := {}                ## Naht unter dem Fadenkreuz, siehe PartView.aim_seam()
var _zap := 0.0                  ## Punktschweißen: so lange blitzt es noch

# Zahlen für die Auswertung am Ende
var stats := {"work": 0.0, "time": 0.0, "trips": 0, "perfect": 0, "supply": 0.0, "misses": 0}

var _models: Array[Node3D] = []
var _tiers := [-1, -1, -1]
var _hit := Vector3.ZERO
var _normal := Vector3.UP
var _swing := 9.0                ## Zeit seit dem Schlag, für die Bewegung
var _buffer := false
var _press := 0.0
var _slack := 0.0                ## Arbeitszeit, die noch nicht gemeldet ist
var _stroke := 0.0
var _saw_half := -1
var _spin := 0.0
var _swap := 0.0
var _from := 0                   ## das Werkzeug, das gerade weggesteckt wird
var _series := 0.0               ## Serienlauf: so lange darf das nächste Teil mit Vorsprung beginnen
var _series_part := -1
var _fetch := 0.0
var _at_depot := false
var _dot := MeshInstance3D.new()
var _dust: Array[GPUParticles3D] = []
var _pose := Transform3D()
var _posed := false
var _last_cam := Transform3D()
var _grab := -1                  ## Bauteil, auf dem die Maustaste gedrückt wurde. Nur dort läuft die Arbeit.
var _grab_step := -1             ## und der Arbeitsgang dort
var _chain := false              ## perfekt losgelassen: die nächste Schraube dreht von allein
var _chain_left := 0.0           ## so lange darf die Reihe bis zum nächsten Bauteil unterbrochen sein
var screw := -1                  ## Schraube, die man anschaut oder gerade dreht
var _screw := Vector2i(-1, -1)   ## Bauteil und Block der laufenden Schraube
var _snapped := Vector2i(-1, -1) ## schon mit perfektem Timing gemeldet
var _by_hand := 0.0              ## selbst gewähltes Werkzeug eine Weile nicht automatisch tauschen
var _speed := 0.0                ## Tempo des Sägepunkts in m/s
var _last_cut := Vector3.INF
var _spark := OmniLight3D.new()
var _arm := Arm.new()
var _size := 1.0


func _ready() -> void:
	top_level = true
	# Die Hand folgt der Kamera in jedem Bild. Die Glättung zwischen den Physikschritten ließe sie zittern.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 3:
		_models.append(null)
		_refresh_model(i)
	var s := SphereMesh.new()
	s.radius = 0.016
	s.height = 0.032
	_dot.mesh = s
	var bright := Mats.glowing(Color(1.0, 0.85, 0.45), 5.0)
	bright.no_depth_test = true              # immer vor dem Werkzeug, sonst verdeckt es die Stelle
	bright.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bright.render_priority = 100
	_dot.material_override = bright
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot.visible = false
	add_child(_dot)
	_spark.omni_range = 1.8
	_spark.light_energy = 0.0
	add_child(_spark)
	add_child(_arm)
	_arm.set_shadow(false)       # den Schatten wirft die ganze Figur
	_dust = [_particles(Color(0.72, 0.68, 0.60), 0.028, 26, 1.5), _particles(Color(0.80, 0.56, 0.30), 0.009, 60, 1.1), _particles(Color(1.0, 0.75, 0.35), 0.006, 14, 1.3)]
	_dust[1].one_shot = false
	_dust[1].explosiveness = 0.0
	site.player_changed.connect(func(pid: int) -> void:
		if pid == player.pid:
			for i in 3:
				_refresh_model(i))


func _particles(color: Color, size: float, count: int, push: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 62.0
	m.initial_velocity_min = push * 0.4
	m.initial_velocity_max = push * 1.4
	m.gravity = Vector3(0, -5.5, 0)
	m.scale_min = 0.4
	m.scale_max = 1.3
	m.angle_max = 360.0
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.03
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(0.6, 0.8))
	fade.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = fade
	m.scale_curve = ct
	p.process_material = m
	var b := BoxMesh.new()
	b.size = Vector3(size, size * 0.6, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	b.material = mat
	p.draw_pass_1 = b
	p.amount = count
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _refresh_model(i: int) -> void:
	_arm.gloves(site.has(player.pid, "t0"))
	var tier := site.tier(player.pid, i)
	if _tiers[i] == tier:
		return
	_tiers[i] = tier
	if _models[i]:
		_models[i].queue_free()
	_models[i] = ToolModels.make(i, tier)
	_models[i].visible = i == tool
	add_child(_models[i])


func refresh_models() -> void:
	for i in 3:
		_refresh_model(i)


func select(i: int, by_hand := true) -> void:
	i = posmod(i, 3)
	stop_weld()
	if by_hand:
		_by_hand = 1.5
	if i == tool:
		return
	_from = tool if swapping <= 0.5 else _from
	tool = i
	if site.has(player.pid, "tg"):
		_from = tool
		_swap = 1.0
	else:
		swapping = 1.0
	_posed = false
	beat = 9.0
	_buffer = false
	_grab = -1
	_chain = false
	sounds.play("swap")


## Links baut, wo es etwas zu bauen gibt, sonst nimmt es Material. Was es ist, entscheidet der Moment des Drückens:
## Eine gehaltene Taste geht nie vom Bauen ins Nehmen über oder umgekehrt.
func press() -> void:
	if weld >= 0:
		held = true
		_press = 0.0
		_grab = weld_at.get("seam", -1)
		if _grab >= 0 and site.can_spot(player.pid, weld, _grab):
			_zap = 0.22
			_grab = -1
			site.spot_weld(player.pid, weld, weld_at.seam)
			_celebrate()
		return
	if use.has("weld") and not site.busy(player.pid) and not player.rifle:
		take_kit(use.weld)
		return
	if target < 0 and (use.has("deco") or use.has("spot")) and not player.rifle and deco.act(use):
		return
	if target < 0 and _take_piece():
		return
	if target < 0 and (use.has("supply") or use.has("thing")) and site.carrying(player.pid) < 0:
		take_held = true
		if site.space(player.pid) <= 0:
			sounds.play("deny")
		return
	if site.busy(player.pid):
		if use.has("slot"):
			_glass_pressed()
		return
	if can_whack():
		whack = 0.0
		whack_at = _mate_at
		_whack_to = player.cam.global_basis.z
		whacked.emit(use.mate)
		return
	held = true
	_press = 0.0
	_grab = target
	_grab_step = site.step(target) if target >= 0 else -1
	if _chain and tool == Plan.SCREW and target >= 0:      # auch ein Klick im richtigen Moment zählt
		_chain = _golden()
		if _chain:
			_snap()
	if tool == Plan.SCREW and target >= 0 and _series > 0.0 and target != _series_part and site.has(player.pid, "ds"):
		site.run_on(player.pid, target, screw)
		_series = 0.0
	if tool == Plan.HAMMER and target >= 0:
		if swapping > 0.0:
			_buffer = true
		elif beat >= BEAT - SWEET_BEFORE:
			_strike(beat <= BEAT + SWEET_AFTER)
		else:
			_buffer = true
			sounds.play("early")
	if target >= 0 and not site.supplied(player.pid, tool, target):
		_complain()


## Links am Gestell, an einem abgestellten Stück oder am Wagen: ein Stück nehmen, mit Exoskelett auch ein zweites dazu
func _take_piece() -> bool:
	if _rack_cart(1):
		return true
	if player.rifle or site.field.hands(player.pid) >= 0 or not (use.has("rack") or use.has("pane") or use.has("cart")):
		return false
	var kind := -1
	var ok := false
	if use.has("rack"):
		kind = use.rack
		ok = site.pane_take(player.pid, kind)
	elif use.has("pane"):
		kind = site.panes[use.pane].kind if site.panes.has(use.pane) else Site.GLASS
		ok = site.pane_lift(player.pid, use.pane)
	else:
		kind = site.holds(player.pid)
		if kind < 0 or site.field.on_cart(use.cart, kind) != kind:
			kind = site.field.on_cart(use.cart, use.kind)
		if kind < 0 and site.busy(player.pid) or kind >= 0 and not site.can_hold(player.pid, kind):
			_put_piece()               # Stahl im Arm: Links legt ihn auf den Wagen
			return true
		ok = site.field.unstow(player.pid, use.cart, kind)
		if kind < 0:
			told.emit("The cart is empty. Bring steel from the rack")
	sounds.play(Panes.sound(kind, true) if ok else "deny")
	return true


## Am Stahlgestell mit dem Wagen in den Händen: Links lädt ein Stück auf, rechts legt eines zurück.
func _rack_cart(count: int) -> bool:
	if site.field.pushing(player.pid) < 0 or use.get("rack", -1) not in [Site.BEAM, Site.PLATE]:
		return false
	sounds.play(Panes.sound(use.rack, count < 0) if site.field.rack_cart(player.pid, use.rack, count) else "deny")
	return true


## Rechts mit Glas oder Stahl in den Händen: ein Stück zurück ins Gestell oder auf den Wagen, sonst abstellen
func back_press() -> bool:
	if player.bearing:
		deco.set_down()
		return true
	if _rack_cart(-1):
		return true
	if site.carrying(player.pid) < 0 or player.rifle:
		return false
	if use.has("slot"):
		return true
	_put_piece()
	return true


func _put_piece() -> void:
	var kind := site.holds(player.pid)
	if use.has("cart"):
		sounds.play(Panes.sound(kind, false) if site.field.stow(player.pid, use.cart) else "deny")
	elif use.has("rack"):
		sounds.play(Panes.sound(kind, false) if use.rack == kind and site.pane_return(player.pid) else "deny")
	elif site.pane_leave(player.pid):      # zu zweit: nur das eigene Ende
		sounds.play("swap")
	else:
		_let_go_pane()


## Der Hammer schubst nur, wenn hier gerade gar nichts zu bauen ist und der letzte Schlag eine Weile her ist.
func can_whack() -> bool:
	return rough and tool == Plan.HAMMER and swapping <= 0.0 and target < 0 and other < 0 and use.has("mate") and beat > 1.5 and whack > Prank.WHACK_WAIT \
		and not player.rifle and not site.busy(player.pid) and player.cam.global_position.distance_to(_mate_at) < Prank.WHACK_REACH


func release() -> void:
	held = false
	take_held = false
	if _chain and _press < 0.25:         # kurzer Klick während die Reihe läuft
		return
	if tool == Plan.SCREW and working and target >= 0 and _golden():
		_snap()
		_chain = true
		_chain_left = 1.5
		return
	_chain = false
	working = false
	_slack = 0.0


func _golden() -> bool:
	return gauge >= zone.x and gauge <= zone.y and _screw != _snapped


func _snap() -> void:
	_snapped = _screw
	_slack = 0.0
	_series = Site.SERIES
	_series_part = target
	site.snap_screw(player.pid, target, screw)
	sounds.play("screw_tight")
	_celebrate()


## Darf an diesem Bauteil gearbeitet werden? Die Taste muss hier gedrückt worden sein, sonst könnte
## man sie einfach festhalten und nur noch umherschauen. Auch der zweite Schnitt braucht einen neuen Druck.
func engaged() -> bool:
	return target >= 0 and _grab == target and _grab_step == site.step(target)


func _complain() -> void:
	sounds.play("deny")
	empty.emit(tool)


func _celebrate() -> void:
	stats.perfect += 1
	sounds.play("perfect")
	struck.emit(true)


func _strike(perfect: bool) -> void:
	if target < 0 or tool != Plan.HAMMER:
		return
	if not site.supplied(player.pid, tool, target):
		_complain()
		beat = 9.0
		return
	var secs := clampf(beat, 0.5, BEAT * 1.15) if beat < 5.0 else BEAT
	beat = 0.0
	_swing = 0.0
	strikes += 1
	_buffer = false
	views[target].strike_from(_hit)
	var at := _hit
	site.work(player.pid, target, tool, secs, 1.0 if perfect else 0.0)
	stats.work += secs
	sounds.hammer(site.plan.parts[target].kin(), perfect, tier())
	_dust[0].global_transform = Transform3D(_up_basis(_normal), at)
	_dust[0].amount_ratio = 1.0 if perfect else 0.6
	_dust[0].restart()
	player.shake(0.022 if perfect else 0.012)
	if perfect:
		_spark.light_color = Mats.TONES[0]
		_spark.global_position = at + _normal * 0.2
		_spark.light_energy = 3.0
		_celebrate()
	else:
		stats.misses += 1
		struck.emit(false)


static func _up_basis(n: Vector3) -> Basis:
	var side := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK).normalized()
	return Basis(side, n, side.cross(n))


# --- Zielen ---

func _ray(mask: int, length := REACH) -> Dictionary:
	var from := player.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - player.cam.global_basis.z * length, mask)
	return get_world_3d().direct_space_state.intersect_ray(q)


func _physics_process(_delta: float) -> void:
	use = {}
	other = -1
	if not player.can_act():
		_set_target(-1)
		_chain = false
		return
	var u := _ray(1 | Yard.USE_LAYER | (2 << Plan.WELD), 4.6 if player.pushing else 3.2)      # der Wagen ist lang, mit ihm steht man weiter weg
	if not u and site.has(player.pid, "vg"):       # weit weg zählen nur Mitspieler
		u = _ray(1 | Yard.USE_LAYER, THROW)
		if u and not u.collider.has_meta("mate"):
			u = {}
	if u and u.collider.has_meta("thing"):
		use = {"thing": u.collider.get_meta("thing")}
	elif u and u.collider.has_meta("deco"):
		use = {"deco": u.collider.get_meta("deco")}
	elif u and u.collider.has_meta("spot"):
		use = {"spot": u.collider.get_meta("spot")}
	elif u and u.collider.has_meta("door"):
		use = {"door": u.collider.get_meta("door")}
	elif u and u.collider.has_meta("lift"):
		use = {"lift": u.collider.get_meta("lift")}
	elif u and u.collider.has_meta("zip"):
		use = {"zip": u.collider.get_meta("zip")}
	elif u and u.collider.has_meta("bench"):
		use = {"bench": true}
	elif u and u.collider.has_meta("coffee"):
		use = {"coffee": true}
	elif u and u.collider.has_meta("supply"):
		use = {"supply": u.collider.get_meta("supply")}
	elif u and u.collider.has_meta("mate"):
		use = {"mate": u.collider.get_meta("mate")}
		_mate_at = u.position
		if _free_end(use.mate):
			use.end = use.mate
	elif u and u.collider.has_meta("rack"):
		use = {"rack": u.collider.get_meta("rack")}
	elif u and u.collider.has_meta("pane"):
		use = {"pane": u.collider.get_meta("pane")}
	elif u and u.collider.has_meta("cart"):
		use = {"cart": u.collider.get_meta("cart"), "kind": u.collider.get_meta("kind")}
	elif u and u.collider.has_meta("weldkit"):
		use = {"weld": u.collider.get_meta("weldkit")}
	elif u and u.collider.has_meta("part") and u.collider.collision_layer == Yard.USE_LAYER:
		use = {"slot": u.collider.get_meta("part")}
	elif u and u.collider.has_meta("part") and u.collider.collision_layer == 2 << Plan.WELD:
		use = {"weld": u.collider.get_meta("part")}
	# Auf der Platte des Aufzugs reicht die Taste, außer man schaut gerade etwas anderes zum Benutzen an.
	if player.on_lift >= 0 and not (use.has("slot") or ["bench", "coffee", "zip", "rack", "pane", "weld", "cart", "end", "deco", "spot"].any(func(k: String) -> bool: return use.has(k))):
		use.lift = player.on_lift
	if weld >= 0:
		_set_target(-1)
		_chain = false
		return
	if site.busy(player.pid) or player.rifle:      # beide Hände voll
		_set_target(-1)
		_chain = false
		return
	# Angefangene Schnitte und Schrauben festhalten, solange gedrückt ist
	if (held or _chain) and working and tool != Plan.HAMMER and target >= 0 and site.is_open(target) and site.act(target) == tool:
		var spot: Vector3 = views[target].cut_spot(player.cam.global_position).pos if tool == Plan.SAW else views[target].screw_spot().origin
		var to := spot - player.cam.global_position
		if to.length() < HOLD and to.normalized().dot(-player.cam.global_basis.z) > 0.80:
			return
	var h := _ray(1 | (2 << tool))
	if h and h.collider.has_meta("part") and h.collider.collision_layer == (2 << tool):
		_hit = h.position
		_normal = h.normal
		_set_target(h.collider.get_meta("part"))
		return
	# Sitzt dicht davor schon ein anderes Teil, zielt man beim Sägen hindurch. Die Schnittlinie leuchtet dann auch hindurch.
	if tool == Plan.SAW and h and h.collider.has_meta("part"):
		var far: float = h.position.distance_to(player.cam.global_position)
		var behind := _ray(2 << tool)
		if behind and behind.collider.has_meta("part") and behind.position.distance_to(player.cam.global_position) - far < COVER:
			_hit = behind.position
			_normal = behind.normal
			_set_target(behind.collider.get_meta("part"))
			return
	_set_target(-1)
	h = _ray(1 | 2 | 4 | 8)
	if h and h.collider.has_meta("part") and h.collider.collision_layer > 1:
		other = h.collider.get_meta("part")
		if _by_hand <= 0.0 and not held and not _chain and beat > BEAT and site.act(other) >= 0 and site.has(player.pid, "ta"):
			select(site.act(other), false)


func _set_target(id: int) -> void:
	if id == target:
		return
	if target >= 0:
		views[target].set_highlight(false)
		views[target].screw = -1
	target = id
	screw = -1
	cut = {}
	if target >= 0:
		views[target].set_highlight(true)


# --- Arbeiten ---

func _process(delta: float) -> void:
	stats.time += delta
	beat += delta
	_swing += delta
	whack += delta
	_press += delta
	_by_hand -= delta
	too_far = false
	_swap = move_toward(_swap, 0.0, delta * 4.5)
	swapping = move_toward(swapping, 0.0, delta / SWAP)
	_series -= delta
	_spark.light_energy = move_toward(_spark.light_energy, 0.0, delta * 14.0)
	var near := player.global_position.distance_to(World.DEPOT) < 6.0
	if near:
		stats.supply += delta
	if near != _at_depot:
		_at_depot = near
		if near:
			stats.trips += 1
	if target >= 0 and (not site.is_open(target) or site.act(target) != tool):
		_set_target(-1)
	var sawing := false
	var driving := false
	_dot.visible = false
	if not player.can_act():
		held = false
	_weld(delta)
	if target >= 0 and swapping > 0.0 and tool == Plan.SAW:      # der Punkt zeigt sich schon beim Ziehen der Säge
		cut = views[target].cut_spot(player.cam.global_position)
	if target >= 0 and swapping <= 0.0:
		match tool:
			Plan.HAMMER:
				if _buffer and beat >= BEAT:
					_strike(false)
				elif held and engaged() and _press > 0.3 and beat >= BEAT * 1.15:
					_strike(false)
			Plan.SAW:
				sawing = _do_saw(delta)
			Plan.SCREW:
				driving = _do_screw(delta)
	working = sawing or driving
	if _chain and (_grab < 0 or not site.is_open(_grab) or site.act(_grab) != Plan.SCREW):
		_chain = false
	if _chain and not driving:
		_chain_left -= delta
		_chain = _chain_left > 0.0
	if not sawing:
		_last_cut = Vector3.INF
		_speed = 0.0
	if not working and weld < 0:
		accuracy = 0.0
	_saw_sound(sawing)
	sounds.running = Sounds.loop_of(tool, tier()) if working else ""
	sounds.gauge = gauge if driving else 0.5
	_dust[1].emitting = sawing
	_carry(delta)
	_move_tool(delta, sawing, driving)


# --- Schweißen ---

## Das Set neben dem eingesetzten Teil in die Hand nehmen
func take_kit(id: int) -> void:
	if site.busy(player.pid) or player.rifle or not site.is_open(id) or site.act(id) != Plan.WELD:
		sounds.play("deny")
		return
	stop_weld()
	weld = id
	weld_at = {}
	accuracy = 0.0
	player.welding = true
	views[id].show_kit(false)
	sounds.play("take_steel", 1.3, -5.0)


## Das Set zurückstellen. Was geschweißt ist, bleibt.
func stop_weld() -> void:
	if weld < 0:
		return
	views[weld].show_kit(true)
	weld = -1
	weld_at = {}
	held = false
	player.welding = false
	player.arc = false
	player.seam = []


func _weld(delta: float) -> void:
	if weld < 0:
		return
	_zap -= delta
	if not site.is_open(weld) or site.act(weld) != Plan.WELD:       # fertig: das Set verschwindet, sobald der letzte Punkt aufgeblitzt ist
		if _zap <= 0.0:
			stop_weld()
		return
	var eye := player.cam.global_position
	if site.busy(player.pid) or player.rifle or player.stun > 0.0 or eye.distance_to(views[weld].global_position) > WELD_AWAY:
		stop_weld()
		return
	if _zap > 0.0:
		return
	var burning := false
	var going: bool = player.arc and held and weld_at.get("seam", -1) >= 0
	var last: int = weld_at.get("seam", -1)
	weld_at = views[weld].aim_seam(eye, -player.cam.global_basis.z, last if going and site.turns(weld)[last] < 1.0 else -1)
	if weld_at.seam >= 0:
		_dot.visible = true
		_dot.global_position = weld_at.pos + weld_at.normal * 0.012
		too_far = eye.distance_to(weld_at.pos) > HOLD
		if held and player.can_act() and not too_far:
			burning = _draw_seam(delta)
	accuracy = accuracy if burning else 0.0
	player.arc = burning
	player.seam_done = weld_at.get("at", 0.0)
	if burning:
		player.seam = [weld_at.pos, weld_at.normal, weld_at.along] as Array[Vector3]


const WELD_AWAY := 5.0          ## geht man weiter weg, steht das Set wieder am Teil

## Der Brenner brennt, solange das Fadenkreuz dicht an der Spitze der Naht ist. Je gleichmäßiger man ihr folgt, desto schneller geht es.
func _draw_seam(delta: float) -> bool:
	var ease_ := 2.0 if site.has(player.pid, "wn") else 1.0
	if weld_at.miss > 0.13 * ease_ or weld_at.lead < -0.12 * ease_ or weld_at.lead > 0.30 * ease_:
		return false
	var good := clampf(1.0 - (absf(weld_at.lead - 0.01) + weld_at.miss * 0.5 - 0.035 * ease_) / 0.12, 0.0, 1.0)
	accuracy = lerpf(accuracy, good, 1.0 - exp(-delta * 6.0))
	_slack += delta
	stats.work += delta
	if _slack >= 1.0 / 30.0:
		var part := weld
		site.weld(player.pid, part, weld_at.seam, _slack, accuracy)
		_slack = 0.0
		if site.is_open(part) and site.turns(part)[weld_at.seam] >= 1.0:
			sounds.play("weld_done")
	return true


## Jeder Zug des Sägeblatts klingt einzeln, genau an den Umkehrpunkten der Bewegung.
func _saw_sound(sawing: bool) -> void:
	var half := floori(_stroke / PI + 0.5) if sawing else -1
	if half != _saw_half and sawing and tier(Plan.SAW) < 2:
		sounds.play(Sounds.stroke_of(tier(Plan.SAW), half % 2 == 0))
	_saw_half = half


func _do_saw(delta: float) -> bool:
	cut = views[target].cut_spot(player.cam.global_position)
	_dot.visible = true
	_dot.global_position = cut.pos + cut.normal * 0.012
	if not held or not engaged():
		return false
	var to: Vector3 = cut.pos - player.cam.global_position
	too_far = to.length() > HOLD
	if too_far:
		return false
	if not site.supplied(player.pid, tool, target):
		_complain()
		held = false
		return false
	if _last_cut != Vector3.INF and delta > 0.0:
		_speed = lerpf(_speed, minf(_last_cut.distance_to(cut.pos) / delta, 3.0), 1.0 - exp(-delta * 6.0))
	_last_cut = cut.pos
	var off := (-player.cam.global_basis.z).angle_to(to)
	var miss := off * to.length()
	accuracy = lerpf(accuracy, clampf(1.0 - (miss - slackness()) / 0.22, 0.0, 1.0), 1.0 - exp(-delta * 12.0))
	_report(delta, accuracy)
	_stroke += delta * 9.5
	_dust[1].global_transform = Transform3D(_up_basis(cut.normal), cut.pos)
	return true


## So weit darf man neben dem Punkt liegen, ohne Tempo zu verlieren. Schnelle Schnitte verzeihen mehr.
func slackness() -> float:
	return (0.09 + 0.12 * _speed) * (2.0 if site.has(player.pid, "sl") else 1.0)


func _do_screw(delta: float) -> bool:
	if _chain and _grab != target:       # die Reihe endet mit dem Bauteil, das nächste braucht einen neuen Klick
		_chain = false
	if screw < 0 or not (working or _chain):
		screw = _pick_screw()
	elif site.block_done(target, player.pid, screw):
		if _snapped == _screw:           # perfekt: weiter mit der nächstgelegenen
			var next := site.near_screw(target, site.screw_at(target, screw))
			screw = next if _in_reach(next) else _pick_screw()
		else:                            # ohne gutes Timing: erst loslassen, dann die nächste
			stats.misses += 1
			_grab = -1
			_chain = false
			screw = _pick_screw()
	if screw < 0:
		return false
	views[target].screw = screw
	gauge = site.screw_fraction(target, player.pid, screw)
	_screw = Vector2i(target, site.block(target, player.pid, screw).x)
	var per := site.screw_points(target, player.pid, screw)
	var long := ZONE_SECONDS * (1.3 if site.has(player.pid, "dg") else 1.0)
	zone.x = ZONE_END - clampf(long * site.rate(player.pid, tool) * site._bits(player.pid, maxi(1, site.plan.parts[target].screws.size())) / maxf(per, 0.1), 0.17, 0.5)
	if not engaged() or not (held or _chain):
		return false
	too_far = views[target].screw_spot().origin.distance_to(player.cam.global_position) > HOLD
	if too_far:
		return false
	if not site.supplied(player.pid, tool):
		_complain()
		held = false
		_chain = false
		return false
	_report(delta, 0.0)
	_spin += delta * 13.0 * site.rate(player.pid, tool)
	return true


## Die offene Schraube, die man anschaut, sonst die nächste daneben, die man von hier aus erreicht
func _pick_screw() -> int:
	var t := site.turns(target)
	var best := -1
	var least := INF
	for i in t.size():
		if t[i] < 1.0 and _in_reach(i):
			var far := site.screw_at(target, i).distance_to(_hit)
			if far < least:
				least = far
				best = i
	return best if best >= 0 else site.near_screw(target, player.cam.global_position)


func _in_reach(i: int) -> bool:
	return i >= 0 and site.screw_at(target, i).distance_to(player.cam.global_position) < HOLD - 0.06


## Arbeit in Häppchen melden, damit später im Netz nicht jedes Bild ein Paket wird
func _report(delta: float, quality: float) -> void:
	_slack += delta
	stats.work += delta
	var slice := 1.0 / 30.0
	if _slack >= slice:
		site.work(player.pid, target, tool, _slack, quality, screw if tool == Plan.SCREW else -1)
		_slack = 0.0


func _carry(delta: float) -> void:
	_fetch -= delta
	if _fetch > 0.0 or not (take_held or back_held):
		return
	if use.has("mate") and back_held:
		_fetch = 0.09
		if site.give(player.pid, use.mate, tool) > 0:
			sounds.take(tool, 0.6)
			if player.toss <= 0.0:
				player.toss = Player.TOSS
			gave.emit()
		return
	if use.has("thing") and site.field.things.has(use.thing):
		_fetch = 0.055
		var got := 0
		# Für das Werkzeug in der Hand. Wer eine Kiste trägt, lädt alles um, was da ist.
		var order := [tool, (tool + 1) % 3, (tool + 2) % 3] if site.field.hauling(player.pid) >= 0 else [tool]
		for i: int in order:
			if got == 0:
				got = site.field.unload(player.pid, use.thing, i) if take_held else site.field.fill(player.pid, use.thing, i)
				if got > 0:
					sounds.take(i, 0.5)
		return
	if not use.has("supply"):
		return
	_fetch = 0.055 if site.field.hauling(player.pid) < 0 else 0.03
	var m: int = use.supply
	var n := site.take(player.pid, m) if take_held else site.put_back(player.pid, m)
	if n > 0:
		sounds.take(m, clampf(1.0 - site.space(player.pid) / 60.0, 0.0, 1.0))
		fetched.emit(m)


## Trägt dieser Mitspieler Stahl, dessen anderes Ende noch frei ist?
func _free_end(pid: int) -> bool:
	return not site.busy(player.pid) and site.holds(pid) > Site.GLASS and not site.paired(pid) and _mate_at.distance_to(player.cam.global_position) < 3.2


## F, oder links an der Einbaustelle. Mit einem Stück in den Händen setzt F es ein oder legt es ab, mit leeren Händen nimmt es eines.
func _glass_pressed() -> bool:
	if site.carrying(player.pid) >= 0 and (use.has("lift") or use.has("door")):       # mit dem Träger im Arm auf der Draisine oder dem Aufzug mitfahren
		return false
	if site.carrying(player.pid) >= 0:
		var kind := site.holds(player.pid)
		if use.has("slot"):
			sounds.play(("screw_tight" if kind == Site.GLASS else "fit_steel") if site.pane_set(player.pid, use.slot) else "deny")
		else:
			_put_piece()
		return true
	if use.has("end"):
		sounds.play(Panes.sound(site.holds(use.end), true) if site.pane_join(player.pid, use.end) else "deny")
	elif use.has("cart"):
		var kind := site.field.on_cart(use.cart, use.kind)
		sounds.play(Panes.sound(kind, true) if site.field.unstow(player.pid, use.cart, kind) else "deny")
	elif use.has("rack"):
		sounds.play(Panes.sound(use.rack, true) if site.pane_take(player.pid, use.rack) else "deny")
	elif use.has("pane"):
		var kind: int = site.panes[use.pane].kind if site.panes.has(use.pane) else Site.GLASS
		sounds.play(Panes.sound(kind, true) if site.pane_lift(player.pid, use.pane) else "deny")
	else:
		return false
	return true


## Was man trägt abstellen: am Fadenkreuz, sonst dicht vor den Füßen. In der Luft oder an einer Kante fällt sie.
func _let_go_pane() -> void:
	var turn := Basis(Vector3.UP, player.yaw)
	var feet := player.global_position
	var clack := Panes.sound(site.holds(player.pid), false)
	var h := _ray(1)
	if h and h.normal.y > 0.7 and player.is_on_floor():
		if site.pane_drop(player.pid, Transform3D(turn, h.position)):
			sounds.play(clack)
		return
	var ahead := feet - turn.z * 0.7
	var blocked := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP, ahead - turn.z * 0.15 + Vector3.UP, 1))
	var land := Panes.landing(get_world_3d(), (feet if blocked else ahead) + Vector3.UP)
	var fall := Panes.drop_height(feet.y, land.y)
	if site.pane_drop(player.pid, Transform3D(turn, land), fall) and fall <= 0.0:
		sounds.play(clack)


## Gibt es an der angesehenen Stelle etwas zu tun? Sonst ist F für das gewählte Gerät da.
func can_use() -> bool:
	if site.carrying(player.pid) >= 0 or weld >= 0 or player.bearing:
		return true
	return ["bench", "coffee", "lift", "door", "zip", "rack", "pane", "weld", "cart", "end", "deco", "spot"].any(func(k: String) -> bool: return use.has(k))


func use_pressed() -> void:
	if weld >= 0:
		stop_weld()
		sounds.play("set_steel", 1.3, -8.0)
		return
	if use.has("weld") and site.carrying(player.pid) < 0:
		take_kit(use.weld)
		return
	if (player.bearing or not site.busy(player.pid)) and deco.act(use):
		return
	if _glass_pressed():
		return
	if use.has("bench"):
		bench_used.emit()
	elif use.has("coffee"):
		if site.busy(player.pid) or player.sip > 0.0:
			sounds.play("deny")
		else:
			coffee_used.emit()
	elif use.has("lift"):
		site.field.call_lift(player.pid, use.lift)
		sounds.play("bench")
	elif use.has("door"):
		site.field.swing(player.pid, use.door)
		sounds.play("take_wood", 0.7)
	elif use.has("zip"):
		if site.busy(player.pid):
			sounds.play("deny")
		else:
			player.ride(site.field.zip, use.zip)
			sounds.play("swap")


# --- Bewegung der Werkzeuge ---

## Was die Figur gerade sichtbar tut, für Mitspieler: -1 oder das arbeitende Werkzeug
func action() -> int:
	if tool == Plan.HAMMER:
		if whack < 0.7:
			return tool
		return tool if target >= 0 and _swing < BEAT * 1.6 else -1
	return tool if working else -1


func tier(i := tool) -> int:
	return maxi(_tiers[i], 0)


## Wo gearbeitet wird: Stelle, Normale und Richtung, damit Mitspieler das Werkzeug genau dort sehen
func spot() -> Array[Vector3]:
	if whack < 0.7 and tool == Plan.HAMMER:
		return [whack_at, _whack_to, _up_basis(_whack_to).x]
	if action() < 0 or target < 0:
		return []
	match tool:
		Plan.HAMMER: return [_hit, _normal, _up_basis(_normal).x]
		Plan.SAW: return [cut.pos, cut.normal, cut.along]
	var s := views[target].screw_spot()
	return [s.origin, s.basis.y, s.basis.x]


const SHOULDER := Vector3(0.27, -0.33, 0.10)     ## vom Auge aus


func _rest_pose(tool: int) -> Transform3D:
	var c := player.cam.global_transform
	var off := Vector3(cos(player._bob) * 0.006, sin(player._bob * 2.0) * 0.006 - 0.30 * _swap * _swap - 0.42 * smoothstep(0.0, 1.0, 1.0 - absf(swapping * 2.0 - 1.0)) - 0.45 * player.lying, 0)
	var t := tier(tool)
	if t > 1:            # elektrische Werkzeuge liegen am Griff in der Hand
		var hold := Basis(Vector3.UP, 0.14) * Basis(Vector3.RIGHT, 0.10) * ToolPose.carried(tool, t)
		var at: Vector3 = [Vector3(0.27, -0.27, -0.44), Vector3(0.24, -0.20, -0.50), Vector3(0.25, -0.25, -0.50)][tool]
		if tool == Plan.HAMMER and t >= 3:
			at = Vector3(0.27, -0.24, -0.34)
		return c * Transform3D(hold, at + off - hold * ToolModels.grip(tool, t)[0])
	match tool:
		Plan.HAMMER:
			return c * Transform3D(Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.BACK, 0.10) * Basis(Vector3.UP, -1.25), Vector3(0.29, -0.13, -0.56) + off)
		Plan.SAW:
			return c * Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.35) * Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, 0.25), Vector3(0.17, -0.22, -0.52) + off)
	return c * Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, 1.85), Vector3(0.21, -0.17, -0.74) + off)


## Das Werkzeug arbeitet direkt an der Stelle, der Arm fährt dafür aus. So sieht man auch in der Höhe, was passiert.
func _move_tool(delta: float, sawing: bool, driving: bool) -> void:
	var shown := _from if swapping > 0.5 else tool
	var goal := _rest_pose(shown)
	var size := 1.0
	var quick := 16.0
	var eye := player.cam.global_position
	var side := player.cam.global_basis.x
	var away := 0.0
	if tool == Plan.HAMMER and target >= 0 and site.supplied(player.pid, tool, target) and (_swing < BEAT * 1.6 or held):
		away = eye.distance_to(_hit)
		size = 1.12 + 0.18 * away       # weiter weg etwas größer, damit man es noch gut sieht
		quick = 40.0
		goal = ToolPose.hammer(tier(), _hit, _normal, eye, side, _swing, size)
	elif tool == Plan.HAMMER and whack < 0.55:
		away = eye.distance_to(whack_at)
		size = 1.12 + 0.18 * away
		quick = 40.0
		goal = ToolPose.hammer(tier(), whack_at, _whack_to, eye, side, whack, size)
	elif sawing:
		away = eye.distance_to(cut.pos)
		size = 1.12 + 0.18 * away
		quick = 26.0
		goal = ToolPose.saw(tier(), cut.pos, cut.normal, cut.along, eye, _stroke, size, cut.through)
	elif driving:
		var s := views[target].screw_spot()
		away = eye.distance_to(s.origin)
		size = 1.12 + 0.18 * away
		quick = 34.0
		goal = ToolPose.screw(tier(), s.origin, s.basis.y, eye, side, _spin, size)
	goal.basis = goal.basis.orthonormalized()
	if swapping > 0.0:                # Wegstecken und Ziehen laufen ohne Verzögerung
		quick = 60.0
	ToolPose.run(_models[tool], tool, tier(), _stroke, _spin, minf(_swing, whack))
	# Bei weiter Arbeit lehnt man sich ein wenig vor.
	player.lean = lerpf(player.lean, clampf((away - 1.1) * 0.10, 0.0, 0.16), 1.0 - exp(-delta * 7.0))
	if not _posed:
		_pose = goal
		_posed = true
	var k := 1.0 - exp(-delta * quick)
	var cam_now := player.cam.global_transform
	if size == 1.0:      # in der Hand: erst mit der Kamera mitnehmen, dann nur den Rest ausgleichen
		_pose = cam_now * _last_cam.affine_inverse() * _pose
	_last_cam = cam_now
	_pose.origin = _pose.origin.lerp(goal.origin, k)
	if driving and tier() < 2:
		_pose.basis = goal.basis
	else:
		_pose.basis = Basis(_pose.basis.orthonormalized().get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), k))
	_size = lerpf(_size, size, k)
	var full := player.welding or player.rifle or player.loaded or player.hauling or player.pushing or player.bearing or player.hanging() or player.unroll >= 0.0 or site.busy(player.pid)      # das Glas halten die Arme in panes.gd
	if full:
		_swap = 1.0
	for i in 3:
		_models[i].visible = i == shown and not full
	_arm.visible = not full
	_models[shown].global_transform = Transform3D(_pose.basis.scaled(Vector3.ONE * _size), _pose.origin)
	var g := ToolModels.grip(shown, tier(shown))
	player.shade.tool = shown
	player.hand = _models[shown].global_transform * g[0]
	_arm.pose(cam_now * SHOULDER, player.hand, _pose.basis * g[1], cam_now.basis * Vector3(0.7, -1.0, 0.1), lerpf(1.0, _size, 0.5), ToolPose.twist(tool, tier(), _spin) if driving else 0.0)
