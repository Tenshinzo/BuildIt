class_name ToolPose
extends RefCounted
## Wo ein Werkzeug beim Arbeiten liegt. Eigene Ansicht und Mitspieler benutzen dieselbe Rechnung.


## Griffmitte und Griffrichtung im Raum des Werkzeugs
static func grip(tool: int, tier: int) -> Array[Vector3]:
	match tool * 10 + tier:
		0, 1: return [Vector3(0, -0.20, 0), Vector3.UP]
		2: return [Vector3(0.150, -0.080, 0), Vector3(-0.16, 1.0, 0)]
		3: return [Vector3(0.375, 0, 0), Vector3.BACK]
		10: return [Vector3(-0.096, 0.062, 0), Vector3(-0.08, 1.0, 0)]
		11: return [Vector3(-0.13, 0.045, 0), Vector3.RIGHT]
		12: return [Vector3(-0.060, 0.150, 0), Vector3.RIGHT]
		13: return [Vector3(-0.060, 0.160, -0.012), Vector3(1.0, -0.12, 0)]
		22: return [Vector3(0, 0.172, 0.105), Vector3.BACK]
		23: return [Vector3(0, 0.150, 0.105), Vector3.BACK]
	return [Vector3(0, 0.215, 0), Vector3.UP]


## Haltung ohne Arbeit, die Werkzeugspitze nach vorn (-z)
static func carried(tool: int, tier: int) -> Basis:
	match tool * 10 + tier:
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


static func saw(tier: int, at: Vector3, n: Vector3, along: Vector3, eye: Vector3, stroke: float, size: float) -> Transform3D:
	if along.dot(eye - at) > 0.0:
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
	if tool == Plan.SCREW:
		s.rotation.y = -spin
	elif tool == Plan.SAW and tier == 2:
		s.position.y = 0.008 * sin(stroke * 6.0)
	elif tool == Plan.SAW:
		s.rotation.z = -stroke * 4.0
