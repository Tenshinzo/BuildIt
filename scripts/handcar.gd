class_name Handcar
extends RefCounted
## Draisine: Bohlendeck auf Holzrahmen, Achslager mit Blattfedern, Speichenräder, Bock mit Messinglagern und Pumphebel.
## Gebaut wird nur beim Backen (tools/bake_craft.gd), Maße passend zur Kollision in gear.gd. Ursprung: Mitte des Gleises.

const AXLE := 0.70
const PIVOT := -0.45             ## hier steht der Bock
const LIFT := 0.80               ## Drehpunkt des Hebels über dem Deck


static func _wood(k: MeshKit, light := 21) -> void: k.tone = Craft.tone(Craft.WOOD, light)
static func _iron(k: MeshKit) -> void: k.tone = Craft.tone(Craft.DARK, 2)
static func _paint(k: MeshKit, c: int) -> void: k.tone = Craft.tone(Craft.CAST, c)


## Schlossschraube: flache Scheibe mit gewölbtem Kopf, zeigt nach up
static func _bolt(k: MeshKit, at: Vector3, up := Vector3.UP, r := 0.011) -> void:
	var old := k.xf
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	k.xf = old * Transform3D(Basis(x, up, x.cross(up)), at)
	k.lathe(Vector3.ZERO, [Vector2(r * 1.6, 0), Vector2(r * 1.6, 0.002), Vector2(r, 0.002), Vector2(r * 0.8, 0.006), Vector2(r * 0.35, 0.008), Vector2(0, 0.008)], 12)
	k.xf = old


static func _hex(k: MeshKit, at: Vector3, up: Vector3, r := 0.016) -> void:
	var old := k.xf
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	k.xf = old * Transform3D(Basis(x, up, x.cross(up)), at)
	StreetLamp._nut(k, Vector3.ZERO, r, r)
	k.xf = old


static func body(k: MeshKit) -> void:
	var top := Station.CAR_DECK
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Deck: Bohlen mit etwas ungleichen Enden und Fugen
	for i in 12:
		_wood(k, 21)
		var x := -1.552 + i * 0.2822
		var out := rng.randf_range(-0.006, 0.004)
		k.box(Vector3(x, top - 0.029 + rng.randf_range(-0.0015, 0.0015), out), Vector3(0.274, 0.058, 2.69), Basis(), 0.006, Vector2(i * 0.43, i * 0.97))
		_iron(k)
		for z: float in [-0.62, 0.62]:
			for s: float in [-0.075, 0.075]:
				_bolt(k, Vector3(x + s, top - 0.001, z + s * 0.25))
	# Stirnseiten: Eisenband um die Bohlen, Puffer aus Gummi, Zughaken
	for s: float in [-1.0, 1.0]:
		_iron(k)
		k.box(Vector3(s * 1.697, top - 0.029, 0), Vector3(0.010, 0.062, 2.70), Basis(), 0.002)
		for z: float in [-1.2, -0.62, -0.2, 0.2, 0.62, 1.2]:
			_bolt(k, Vector3(s * 1.702, top - 0.029, z), Vector3(s, 0, 0), 0.009)
		for z: float in [-0.62, 0.62]:
			var old := k.xf
			k.xf = Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3(s * 1.60, 0.785, z))
			_paint(k, 7)
			k.lathe(Vector3.ZERO, [Vector2(0.066, 0), Vector2(0.066, 0.012), Vector2(0.046, 0.018), Vector2(0.040, 0.05), Vector2(0.040, 0.055)], 20)
			k.tone = Craft.tone(Craft.RUBBER, 7)
			k.lathe(Vector3.ZERO, [Vector2(0.050, 0.05), Vector2(0.056, 0.058), Vector2(0.056, 0.082), Vector2(0.046, 0.092), Vector2(0, 0.095)], 20)
			k.xf = old
		_iron(k)
		k.box(Vector3(s * 1.605, 0.785, 0), Vector3(0.014, 0.12, 0.16), Basis(), 0.003)
		var hook := PackedVector3Array()
		for i in 13:
			var a := -0.4 + i * 0.36
			hook.append(Vector3(s * (1.655 + 0.034 * cos(a - PI * 0.5) + 0.02), 0.775 + 0.034 * sin(a - PI * 0.5), 0))
		k.tube(MeshKit.seg(Vector3(s * 1.60, 0.785, 0), hook[0]), 0.012, 10)
		k.tube(hook, 0.011, 10)
		for z: float in [-0.055, 0.055]:
			for y: float in [-0.04, 0.04]:
				_hex(k, Vector3(s * 1.612, 0.785 + y, z), Vector3(s, 0, 0), 0.010)
	# Rahmen unter dem Deck
	for z: float in [-0.62, 0.62]:
		_wood(k, 8)
		k.box(Vector3(0, 0.79, z), Vector3(3.2, 0.18, 0.14), Basis(), 0.010, Vector2(z, 0))
	for x: float in [-1.52, -0.45, 0.45, 1.52]:
		_wood(k, 8)
		k.box(Vector3(x, 0.79, 0), Vector3(0.12, 0.16, 1.10), Basis(), 0.010, Vector2(x, 1))
	# Achsen, Lager mit Federn
	for x: float in [-1.05, 1.05]:
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.tube(PackedVector3Array([Vector3(x, AXLE, -0.90), Vector3(x, AXLE, 0.90)]), 0.026, 16)
		for s: float in [-1.0, 1.0]:
			var z := s * 0.87
			_paint(k, 0)
			k.box(Vector3(x, AXLE, z), Vector3(0.13, 0.11, 0.085), Basis(), 0.014)
			var old := k.xf
			k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * s), Vector3(x, AXLE, z + s * 0.040))
			k.lathe(Vector3.ZERO, [Vector2(0.050, 0), Vector2(0.050, 0.010), Vector2(0.043, 0.016), Vector2(0.030, 0.019)], 20)
			k.tone = Craft.tone(Craft.BRASS, 3)
			k.lathe(Vector3.ZERO, [Vector2(0.030, 0.015), Vector2(0.029, 0.026), Vector2(0.020, 0.032), Vector2(0.0, 0.033)], 18)
			k.xf = old
			_iron(k)
			for q: float in [-1.0, 1.0]:                            # Führung links und rechts vom Lager
				k.box(Vector3(x + q * 0.082, 0.770, z), Vector3(0.022, 0.220, 0.070), Basis(), 0.004)
				k.box(Vector3(x + q * 0.125, 0.874, z), Vector3(0.10, 0.012, 0.075), Basis(), 0.003)
				_hex(k, Vector3(x + q * 0.145, 0.868, z), Vector3.DOWN, 0.010)
			k.box(Vector3(x, 0.655, z), Vector3(0.20, 0.014, 0.06), Basis(), 0.003)
			for i in 5:                                              # Blattfeder, oben kurz und unten lang
				var half := 0.30 - i * 0.050
				var leaf := []
				for j in 13:
					var u := j / 6.0 - 1.0
					leaf.append(Vector3(x + u * half, 0.782 + 0.0085 * i + 0.050 * pow(u * half / 0.30, 2.0), z + s * 0.066))
				for j in 12:
					var mid: Vector3 = (leaf[j] + leaf[j + 1]) * 0.5
					var d: Vector3 = leaf[j + 1] - leaf[j]
					k.box(mid, Vector3(d.length() + 0.003, 0.0075, 0.045), Basis(Vector3.BACK, atan2(d.y, d.x)), 0.0012)
			k.box(Vector3(x, 0.797, z + s * 0.066), Vector3(0.050, 0.062, 0.056), Basis(), 0.004)
			_hex(k, Vector3(x, 0.797, z + s * 0.094), Vector3(0, 0, s), 0.011)
			for q: float in [-1.0, 1.0]:                            # Federböcke
				k.box(Vector3(x + q * 0.30, 0.856, z + s * 0.066), Vector3(0.030, 0.052, 0.054), Basis(), 0.004)
				_hex(k, Vector3(x + q * 0.30, 0.846, z + s * 0.093), Vector3(0, 0, s), 0.008)
	# Bock für den Pumphebel: zwei gegossene Böcke mit Fuß, Rippe und Lagerdeckel
	_iron(k)
	k.box(Vector3(PIVOT, top + 0.006, 0), Vector3(0.56, 0.012, 0.52), Basis(), 0.003)
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.22, 0.0, 0.22]:
			_hex(k, Vector3(PIVOT + x, top + 0.012, z), Vector3.UP, 0.012)
	for s: float in [-1.0, 1.0]:
		var z := s * 0.16
		_paint(k, 0)
		k.box(Vector3(PIVOT, top + 0.024, z), Vector3(0.44, 0.024, 0.10), Basis(), 0.005)
		for q: float in [-1.0, 1.0]:                                # A-förmig
			var foot := Vector3(PIVOT + q * 0.165, top + 0.03, z)
			var head := Vector3(PIVOT + q * 0.030, top + LIFT - 0.03, z)
			var d := head - foot
			k.box((foot + head) * 0.5, Vector3(0.052, d.length() + 0.02, 0.040), Basis(Vector3.BACK, -atan2(d.x, d.y)), 0.008)
			k.box((foot + head) * 0.5 + Vector3(0, 0, s * 0.024), Vector3(0.018, d.length() - 0.04, 0.012), Basis(Vector3.BACK, -atan2(d.x, d.y)), 0.004)
			for x: float in [0.045, -0.03]:
				_hex(k, Vector3(foot.x + x * q, top + 0.036, z + s * 0.034), Vector3.UP, 0.009)
		k.box(Vector3(PIVOT, top + 0.33, z), Vector3(0.22, 0.045, 0.034), Basis(), 0.007)
		k.box(Vector3(PIVOT, top + LIFT - 0.02, z), Vector3(0.12, 0.085, 0.056), Basis(), 0.012)
		k.box(Vector3(PIVOT, top + LIFT + 0.040, z), Vector3(0.105, 0.040, 0.056), Basis(), 0.014)
		var old := k.xf
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * s), Vector3(PIVOT, top + LIFT, z + s * 0.026))
		k.tone = Craft.tone(Craft.BRASS, 3)
		k.lathe(Vector3.ZERO, [Vector2(0.034, 0), Vector2(0.034, 0.008), Vector2(0.024, 0.012), Vector2(0.024, 0.02), Vector2(0.0, 0.021)], 20)
		k.xf = old
		_iron(k)
		for q: float in [-1.0, 1.0]:
			_hex(k, Vector3(PIVOT + q * 0.042, top + LIFT + 0.060, z), Vector3.UP, 0.008)
	k.tube(PackedVector3Array([Vector3(PIVOT, top + 0.33, -0.16), Vector3(PIVOT, top + 0.33, 0.16)]), 0.014, 12)
	# Fußbremse
	_iron(k)
	k.tube(PackedVector3Array([Vector3(-1.02, top - 0.02, 0.42), Vector3(-1.05, top + 0.10, 0.42), Vector3(-1.12, top + 0.15, 0.42)]), 0.011, 10)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	k.box(Vector3(-1.135, top + 0.158, 0.42), Vector3(0.085, 0.016, 0.11), Basis(Vector3.BACK, -0.6), 0.004)
	# Ladekasten: je zwei Bretter, Eckwinkel, Bänder und ein lackiertes Schild
	for x: float in [0.75, 1.55]:
		for r in 2:
			_wood(k, 8)
			k.box(Vector3(x, top + 0.095 + r * 0.19, 0), Vector3(0.036, 0.186, 1.50), Basis(), 0.005, Vector2(r * 0.6 + x, r))
	for z: float in [-0.75, 0.75]:
		for r in 2:
			_wood(k, 8)
			k.box(Vector3(1.15, top + 0.095 + r * 0.19, z), Vector3(0.835, 0.186, 0.036), Basis(), 0.005, Vector2(r * 0.6 + z, r + 3))
	_iron(k)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(1.15 + sx * 0.4195, top + 0.19, sz * 0.7695)
			k.box(c + Vector3(-sx * 0.035, 0, 0), Vector3(0.078, 0.385, 0.004), Basis(), 0.001)
			k.box(c + Vector3(0, 0, -sz * 0.035), Vector3(0.004, 0.385, 0.078), Basis(), 0.001)
			for y: float in [-0.14, -0.05, 0.05, 0.14]:
				_bolt(k, c + Vector3(-sx * 0.045, y, sz * 0.002), Vector3(0, 0, sz), 0.007)
				_bolt(k, c + Vector3(sx * 0.002, y, -sz * 0.045), Vector3(sx, 0, 0), 0.007)
	for z: float in [-0.75, 0.75]:                                 # Oberkante mit Winkeleisen
		k.box(Vector3(1.15, top + 0.383, z), Vector3(0.84, 0.006, 0.044), Basis(), 0.001)
	for x: float in [0.75, 1.55]:
		k.box(Vector3(x, top + 0.383, 0), Vector3(0.044, 0.006, 1.46), Basis(), 0.001)
	for sz: float in [-1.0, 1.0]:                                  # Tragegriffe
		k.tube(PackedVector3Array([Vector3(1.05, top + 0.27, sz * 0.770), Vector3(1.055, top + 0.27, sz * 0.800), Vector3(1.075, top + 0.27, sz * 0.812), Vector3(1.225, top + 0.27, sz * 0.812), Vector3(1.245, top + 0.27, sz * 0.800), Vector3(1.25, top + 0.27, sz * 0.770)]), 0.009, 10)


## Speichenrad, Achse entlang y, der Spurkranz zeigt nach -y
static func wheel(k: MeshKit) -> void:
	_paint(k, 19)
	k.lathe(Vector3.ZERO, [Vector2(0.128, -0.026), Vector2(0.142, -0.030), Vector2(0.142, 0.028), Vector2(0.128, 0.024), Vector2(0.128, -0.026)], 40)
	k.lathe(Vector3.ZERO, [Vector2(0.030, -0.036), Vector2(0.044, -0.034), Vector2(0.046, 0.030), Vector2(0.040, 0.038), Vector2(0.028, 0.040)], 24)
	for i in 8:
		var b := Basis(Vector3.UP, TAU * i / 8.0)
		k.box(b * Vector3(0.087, 0, 0), Vector3(0.096, 0.020, 0.022), b, 0.006)
		k.box(b * Vector3(0.055, 0, 0), Vector3(0.030, 0.030, 0.030), b, 0.009)
		k.box(b * Vector3(0.122, 0, 0), Vector3(0.026, 0.026, 0.032), b, 0.009)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.140, -0.050), Vector2(0.186, -0.050), Vector2(0.190, -0.044), Vector2(0.186, -0.034), Vector2(0.172, -0.026), Vector2(0.169, 0.028), Vector2(0.166, 0.032), Vector2(0.140, 0.032)], 48)
	k.lathe(Vector3.ZERO, [Vector2(0.030, 0.034), Vector2(0.026, 0.048), Vector2(0.0, 0.050)], 20)


## Pumphebel, Ursprung ist der Drehpunkt
static func lever(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.LACQUER, 17)
	for s: float in [-1.0, 1.0]:                                   # läuft nach außen dünner zu
		var from := Vector3(s * 0.05, 0.0, 0)
		var tip := Vector3(s * 0.80, 0.04, 0)
		for z: float in [-0.015, 0.015]:
			var o := Vector3(0, 0, z)
			k.quad(from + o - Vector3(0, 0.045, 0), tip + o - Vector3(0, 0.025, 0), tip + o + Vector3(0, 0.025, 0), from + o + Vector3(0, 0.045, 0), Vector3(0, 0, signf(z)))
		for q: float in [-1.0, 1.0]:                                # Rippen oben und unten: Doppel-T
			var a := from + Vector3(0, q * 0.044, 0)
			var b := Vector3(s * 0.80, 0.04 + q * 0.024, 0)
			k.box((a + b) * 0.5, Vector3(a.distance_to(b), 0.012, 0.056), Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)), 0.003)
	k.box(Vector3.ZERO, Vector3(0.17, 0.125, 0.074), Basis(), 0.018)
	var old := k.xf
	k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	k.lathe(Vector3.ZERO, [Vector2(0.058, -0.050), Vector2(0.062, -0.044), Vector2(0.062, 0.044), Vector2(0.058, 0.050), Vector2(0.03, 0.050)], 24)
	k.lathe(Vector3.ZERO, [Vector2(0.03, -0.050), Vector2(0.058, -0.050)], 24)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.022, -0.19), Vector2(0.022, 0.19)], 20)
	k.xf = old
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.80, 0.04, 0)
		k.tone = Craft.tone(Craft.LACQUER, 17)
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c)
		k.lathe(Vector3.ZERO, [Vector2(0.020, -0.052), Vector2(0.036, -0.050), Vector2(0.036, 0.050), Vector2(0.020, 0.052)], 20)
		k.tone = Craft.tone(Craft.STEEL, 1)
		k.lathe(Vector3.ZERO, [Vector2(0.0, -0.440), Vector2(0.014, -0.438), Vector2(0.016, -0.430), Vector2(0.016, 0.430), Vector2(0.014, 0.438), Vector2(0.0, 0.440)], 16)
		for q: float in [-1.0, 1.0]:                                # gedrechselte Griffe mit Messingzwingen
			var g := func(r: float, y: float) -> Vector2: return Vector2(r, q * y)
			var pr := [g.call(0.019, 0.110), g.call(0.022, 0.125), g.call(0.0265, 0.200), g.call(0.0280, 0.270), g.call(0.0265, 0.340), g.call(0.022, 0.405), g.call(0.019, 0.418)]
			if q < 0.0:
				pr.reverse()
			k.tone = Craft.tone(Craft.WOOD, 8, 0.75)
			k.lathe(Vector3.ZERO, pr, 20)
			k.tone = Craft.tone(Craft.BRASS, 3)
			for y: float in [0.108, 0.418]:
				k.lathe(Vector3(0, q * y, 0), [Vector2(0.016, -0.009), Vector2(0.0235, -0.009), Vector2(0.0235, 0.009), Vector2(0.016, 0.009)], 20)
	k.xf = old
