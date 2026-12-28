class_name ToolPose
extends RefCounted
## Wo ein Werkzeug beim Arbeiten liegt. Eigene Ansicht und Mitspieler benutzen dieselbe Rechnung.


const STEEP := 0.96             ## Neigung der Handsäge beim Längsschnitt


## Haltung ohne Arbeit, die Werkzeugspitze nach vorn (-z)
static func carried(tool: int, tier: int) -> Basis:
	match tool * 10 + mini(tier, 3):
		2, 3: return Basis(Vector3.UP, -PI * 0.5)
		12, 13: return Basis(Vector3.UP, PI * 0.5)
		22, 23: return Basis(Vector3.RIGHT, PI * 0.5)
	return Basis()


static func _down(at: Vector3, normal: Vector3, eye: Vector3, side: Vector3) -> Vector3:
	var d := (eye - at) - normal * (eye - at).dot(normal)
	return d.normalized() if d.length() > 0.05 else side


## swing ist die Zeit seit dem Schlag. eye bestimmt, wo der Stiel hinzeigt.
static func hammer(tier: int, hit: Vector3, normal: Vector3, eye: Vector3, side: Vector3, swing: float, size: float) -> Transform3D:
	var down := _down(hit, normal, eye, side)
	var b := Basis(normal, -down, normal.cross(-down))
	var lift := raised(swing)
	if tier > 1:       # elektrisch: gerade zurückfedern statt ausholen
		return Transform3D(b.scaled(Vector3.ONE * size), hit + normal * (ToolModels.FACE * size + lift * 0.09))
	b = Basis(b.z.normalized(), -lift * 0.95) * b
	return Transform3D(b.scaled(Vector3.ONE * size), hit + normal * (ToolModels.FACE * size + lift * 0.20) + (-down) * lift * 0.10)


## Nach dem Schlag ausholen, kurz vor dem nächsten schon wieder senken
static func raised(swing: float) -> float:
	var up := 1.0 - exp(-maxf(swing - 0.05, 0.0) * 9.0)
	return maxf(up - smoothstep(Worker.BEAT - 0.10, Worker.BEAT, swing) * 0.25, 0.0)


## through: Längsschnitt. Das Blatt steckt steil im Brett, die Zähne zeigen in Schnittrichtung und die Spitze kommt unten heraus.
static func saw(tier: int, at: Vector3, n: Vector3, along: Vector3, eye: Vector3, stroke: float, size: float, through := false) -> Transform3D:
	if through and tier < 2:
		var tip := -along * cos(STEEP) - n * sin(STEEP)
		var back := n * cos(STEEP) - along * sin(STEEP)
		return Transform3D(Basis(tip, back, tip.cross(back)).scaled(Vector3.ONE * size), at - tip * (0.15 + sin(stroke) * 0.08) * size)
	if not through and along.dot(eye - at) > 0.0:
		along = -along
	var b := Basis(along, n, along.cross(n))
	if tier > 1:
		return Transform3D(b.scaled(Vector3.ONE * size), at + n * (0.001 + 0.0012 * sin(stroke * 7.0)))
	return Transform3D((Basis(b.z, 0.22) * b).scaled(Vector3.ONE * size), at - along * (0.17 + sin(stroke) * 0.09) * size - n * 0.012)


static func screw(tier: int, at: Vector3, n: Vector3, eye: Vector3, side: Vector3, spin: float, size: float) -> Transform3D:
	var b := Worker._up_basis(n) * Basis(Vector3.UP, -spin)
	if tier > 1:       # nur der Bit dreht sich, der Griff zeigt zum Spieler
		var z := _down(at, n, eye, side)
		b = Basis(n.cross(z), n, z)
	return Transform3D(b.scaled(Vector3.ONE * size), at + n * 0.004)


## Was sich am elektrischen Werkzeug selbst bewegt
static func run(model: Node3D, tool: int, tier: int, stroke: float, spin: float) -> void:
	if tier < 2:
		return
	var s: Node3D = model.get_node("Spin")
	if tier == 4 and tool != Plan.SCREW:
		if tool == Plan.HAMMER:                 # Impulsringe drehen sich langsam
			s.rotation.x = Time.get_ticks_msec() * 0.002
		else:                                   # der Laser leuchtet nur beim Sägen
			var on: bool = model.get_meta("stroke", stroke) != stroke
			model.set_meta("stroke", stroke)
			s.rotation.y = stroke * 1.5
			s.scale.y = move_toward(s.scale.y, 1.0 if on else 0.04, 0.25)
		return
	if tool == Plan.SCREW:
		s.rotation.y = -spin
	elif tool == Plan.SAW and tier == 2:       # Hub der Stichsäge
		s.position.y = ToolModels.hub(tool, tier).y + 0.008 * sin(stroke * 6.0)
	elif tool == Plan.SAW:
		s.rotation.z = -stroke * 4.0
