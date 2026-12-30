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


## In der Hand, wenn gerade nichts zu tun ist, vom Auge aus
static func rest(tool: int, t: int) -> Transform3D:
	if t > 1:            # elektrische Werkzeuge liegen am Griff in der Hand
		var hold := Basis(Vector3.UP, 0.14) * Basis(Vector3.RIGHT, 0.10) * carried(tool, t)
		var at: Vector3 = [Vector3(0.27, -0.27, -0.44), Vector3(0.13, -0.19, -0.50), Vector3(0.25, -0.25, -0.50)][tool]
		if tool == Plan.SAW and t == 3:      # Kreissäge: etwas zur Seite gekippt, damit man Blatt und Haube sieht
			hold = Basis(Vector3.UP, 0.62) * Basis(Vector3.BACK, -0.34) * Basis(Vector3.RIGHT, 0.10) * carried(tool, t)
			at = Vector3(0.14, -0.15, -0.54)
		if tool == Plan.HAMMER and t >= 3:
			at = Vector3(0.27, -0.24, -0.34)
		return Transform3D(hold, at - hold * ToolModels.grip(tool, t)[0])
	match tool:
		Plan.HAMMER: return Transform3D(Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.BACK, 0.10) * Basis(Vector3.UP, -1.25), Vector3(0.29, -0.13, -0.56))
		Plan.SAW: return Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.35) * Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, 0.25), Vector3(0.17, -0.22, -0.52))
	return Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, 1.85), Vector3(0.08, -0.12, -0.74))


## Wohin der Stiel zeigt: auf Boden und Decke zum Auge, an der Wand nach unten und etwas nach rechts.
## Tief unten liegt er quer, sonst steckte er im Boden.
static func _handle(at: Vector3, normal: Vector3, eye: Vector3, side: Vector3) -> Vector3:
	var d := eye - at
	var wall := 1.0 - smoothstep(0.4, 0.8, absf(normal.y))
	d = d.lerp((Vector3.DOWN + side * 0.25).lerp(side, smoothstep(0.75, 1.15, d.y)), wall)
	return _along(d, normal, side)


## Richtung zum Auge entlang der Fläche
static func _down(at: Vector3, normal: Vector3, eye: Vector3, side: Vector3) -> Vector3:
	return _along(eye - at, normal, side)


static func _along(d: Vector3, normal: Vector3, side: Vector3) -> Vector3:
	d -= normal * d.dot(normal)
	return d.normalized() if d.length() > 0.05 else side


## swing ist die Zeit seit dem Schlag. eye bestimmt, wo der Stiel hinzeigt.
static func hammer(tier: int, hit: Vector3, normal: Vector3, eye: Vector3, side: Vector3, swing: float, size: float) -> Transform3D:
	var down := _handle(hit, normal, eye, side)
	var b := Basis(normal, -down, normal.cross(-down))
	if tier > 1:       # elektrisch: ruhig angesetzt, es stößt nur der Kopf, siehe push(). Dazu etwas Rückstoß
		var kick := 0.010 * (smoothstep(0.0, 0.05, swing) - smoothstep(0.20, 0.50, swing))
		return Transform3D(b.scaled(Vector3.ONE * size), hit + normal * (ToolModels.FACE * size + kick))
	var lift := raised(swing)
	b = Basis(b.z.normalized(), -lift * 0.95) * b
	return Transform3D(b.scaled(Vector3.ONE * size), hit + normal * (ToolModels.FACE * size + lift * 0.20) + (-down) * lift * 0.10)


## Wie weit der Kopf eines elektrischen Hammers ausgefahren ist, 1 berührt das Bauteil.
## Die Stöße liegen genau auf den Schlägen in power_hit und jack_hit, siehe tools/sound/bauen.py.
static func push(tier: int, swing: float) -> float:
	var gap := 0.048 if tier == 2 else 0.056
	var many := 4 if tier == 2 else 6
	var k := floori(maxf(swing, 0.0) / gap)
	var u := maxf(swing, 0.0) / gap - k
	if k >= many or k == many - 1 and u > 0.5:
		return 0.0
	return 0.5 + 0.5 * cos(u * TAU)


const TURN := 2.3               ## so weit dreht die Hand den Schraubendreher, dann greift sie nach
const REGRIP := 6.0             ## Vorschub von spin je Drehung der Hand

## [Drehung der Hand, Drehung der Klinge]
static func wrist(spin: float) -> Array[float]:
	var n := floorf(spin / REGRIP)
	var c := spin / REGRIP - n
	var ahead := smoothstep(0.0, 0.62, c)
	return [TURN * (ahead - smoothstep(0.66, 1.0, c) - 0.5), TURN * (n + ahead - 0.5)]


## Drehung der Hand um axis(): Handschrauber dreht sie, bei allen anderen bleibt sie ruhig.
static func twist(tool: int, tier: int, spin: float, b: Basis) -> float:
	return -wrist(spin)[0] * signf(axis(tool, tier, b).dot(b.y)) if tool == Plan.SCREW and tier < 2 else 0.0


## Griffrichtung im Raum von b, Daumen und Zeigefinger zeigen dorthin.
## Schraubendreher und Ratsche hält man steil nach unten wie einen Stab: Daumen oben. Sonst liegt der Zeigefinger zur Klinge hin.
static func axis(tool: int, tier: int, b: Basis) -> Vector3:
	var a := (b * ToolModels.grip(tool, tier)[1]).normalized()
	if tool == Plan.HAMMER and tier == 3 and b.x.y < -0.5:      # Presslufthammer an der Decke: Der Quergriff liegt andersherum
		return -a
	return -a if tool == Plan.SCREW and tier < 2 and a.y < -0.72 else a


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
	if not through and (along.y < 0.0 if absf(along.y) > 0.7 else along.dot(eye - at) > 0.0):      # vom Körper weg, an der Wand nach oben
		along = -along
	var b := Basis(along, n, along.cross(n))
	if tier > 1:
		return Transform3D(b.scaled(Vector3.ONE * size), at + n * (0.001 + (0.0012 * sin(stroke * 7.0) if tier < 4 else 0.0)))      # der Laser ruckelt nicht
	return Transform3D((Basis(b.z, 0.22) * b).scaled(Vector3.ONE * size), at - along * (0.17 + sin(stroke) * 0.09) * size - n * 0.012)


static func screw(tier: int, at: Vector3, n: Vector3, eye: Vector3, side: Vector3, spin: float, size: float) -> Transform3D:
	var b := Worker._up_basis(n) * Basis(Vector3.UP, -wrist(spin)[tier ^ 1] if tier < 2 else 0.0)      # die Ratsche geht mit der Hand zurück, der Schraubendreher bleibt stehen
	if tier > 1:       # nur der Bit dreht sich, der Griff zeigt zum Spieler
		var z := _handle(at, n, eye, side)
		b = Basis(n.cross(z), n, z)
	return Transform3D(b.scaled(Vector3.ONE * size), at + n * 0.004)


## Was sich am elektrischen Werkzeug selbst bewegt
static func run(model: Node3D, tool: int, tier: int, stroke: float, spin: float, swing := 9.0) -> void:
	var s: Node3D = model.get_node("Spin")
	if tool == Plan.SCREW and tier == 1:       # Ratsche: nur die Klinge dreht weiter, während der Griff zurückgeht
		var w := wrist(spin)
		s.rotation.y = w[0] - w[1]
	if tier < 2:
		return
	if tool == Plan.HAMMER:
		(model.get_node("Head") as Node3D).position.x = ToolModels.THROW[tier] * (1.0 - push(tier, swing))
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
