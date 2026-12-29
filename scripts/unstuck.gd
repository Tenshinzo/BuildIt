class_name Unstuck
extends RefCounted
## Findet freien Platz, wenn jemand im Bau feststeckt: die nächste freie Stelle oder, für den Knopf im Menü,
## stabilen Boden in der Umgebung. Rechnet nur mit der festen Welt (Ebene 1), nichts wird verändert.

const RADIUS := 0.28             ## wie der Körper in player.gd
const TALL := 1.70
const AROUND := 16


static func _shape(radius: float, height: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	return c


static func _hits(space: PhysicsDirectSpaceState3D, at: Vector3, radius: float, height: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape(radius, height)
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), at + Vector3.UP * height * 0.5)
	return not space.intersect_shape(q, 1).is_empty()


## Steckt etwas Festes tief im Körper? Etwas schmaler geprüft, damit bloßes Berühren nicht zählt.
static func inside(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	return _hits(space, feet + Vector3.UP * 0.15, 0.20, 1.35)


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## Alle Böden unter dieser Stelle, auf denen man aufrecht stehen kann, von oben nach unten
static func _floors(space: PhysicsDirectSpaceState3D, at: Vector3, up: float, down: float, flat: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var from := at + Vector3.UP * up
	for i in 6:
		var h := _ray(space, from, at + Vector3.DOWN * down)
		if not h:
			break
		from.y = h.position.y - 0.06
		if h.normal.y < flat:
			continue
		var lift: float = 0.03 + RADIUS * sqrt(maxf(0.0, 1.0 - h.normal.y * h.normal.y)) / h.normal.y      # auf Schrägen steht der flache Fuß mit der Kante auf
		var feet: Vector3 = h.position + Vector3.UP * lift
		if not _hits(space, feet, RADIUS, TALL):
			out.append(feet)
	return out


## Die nächste freie Stelle, an die man geschoben wird. INF, wenn rundherum alles zu ist.
static func nearest(space: PhysicsDirectSpaceState3D, feet: Vector3) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for ring in range(0, 13):
		var r := ring * 0.25
		if r > least:
			break
		for i in AROUND if ring else 1:
			var at := feet + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / AROUND) * r
			for f in _floors(space, at, 1.9, 4.0, 0.7):
				var cost := r + 0.8 * absf(f.y - feet.y) + (3.0 if feet.y - f.y > 1.9 else 0.0)
				if cost < least:
					least = cost
					best = f
	return best


## Stabiler Boden in der Umgebung: eben, rundherum tragfähig und nicht eingesperrt. INF, wenn es keinen gibt.
static func solid(space: PhysicsDirectSpaceState3D, feet: Vector3) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for ring in range(2, 21):
		var r := ring * 0.5
		if r > least:
			break
		for i in AROUND:
			var at := feet + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / AROUND) * r
			for f in _floors(space, at, 1.9, 40.0, 0.97):
				var cost := r + 0.6 * absf(f.y - feet.y)
				if cost < least and _firm(space, f):
					least = cost
					best = f
	return best


static func _firm(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	var open := 0
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		var h := _ray(space, feet + way * 0.5 + Vector3.UP * 0.3, feet + way * 0.5 + Vector3.DOWN * 0.15)
		if not h or absf(h.position.y - feet.y) > 0.1:
			return false
		var free := true
		for up: float in [0.45, 1.1, 1.6]:
			free = free and _ray(space, feet + Vector3.UP * up, feet + way * 1.3 + Vector3.UP * up).is_empty()
		open += int(free)
	return open >= 4
