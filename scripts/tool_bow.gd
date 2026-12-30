class_name ToolBow
extends RefCounted
## Stichsäge und Lasersäge: Gehäuse, Getriebekopf, Bügelgriff, Akku. Aus Blender bleiben Fußplatte und was sich bewegt.
## Gebraucht wird das nur beim Backen (tools/bake_craft.gd). Schnittpunkt im Ursprung, Vorschub nach +x.

const HANDLE := [
	[0.020, 0.0840, 0.0140, 0.0130], [0.0245, 0.1080, 0.0138, 0.0132], [0.0130, 0.1330, 0.0142, 0.0136], [-0.0130, 0.1475, 0.0155, 0.0146], [-0.0600, 0.1505, 0.0172, 0.0156],
	[-0.1020, 0.1485, 0.0164, 0.0152], [-0.1290, 0.1340, 0.0148, 0.0146], [-0.1370, 0.1110, 0.0146, 0.0146], [-0.1280, 0.0860, 0.0175, 0.0170],
]


static func _box(k: MeshKit, y: float, list: Array, soft: float) -> void:
	var rows := []
	for q: Array in list:
		rows.append([Vector3(q[0], y, 0), Vector3(0, q[1], 0), Vector3(0, 0, q[2])])
	ToolParts.loft(k, rows, soft, 48)


## Was beide Sägen gemeinsam haben. y: Mitte des Gehäuses, up: um so viel sitzt der Griff höher
static func _common(k: MeshKit, y: float, up: float, shell: int, pack: Vector3) -> void:
	k.tone = Craft.tone(Craft.SHELL, 5)
	_box(k, y, [[-0.1375, 0.0, 0.0], [-0.1375, 0.0260, 0.0245], [-0.1355, 0.0295, 0.0285], [-0.1290, 0.0318, 0.0308], [-0.0600, 0.0325, 0.0314], [-0.0360, 0.0318, 0.0306], [-0.0310, 0.0290, 0.0280]], 3.8)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	_box(k, y, [[-0.0990, 0.0322, 0.0311], [-0.0989, 0.0325, 0.0314], [-0.0983, 0.0325, 0.0314], [-0.0982, 0.0322, 0.0311]], 3.8)
	k.tone = Craft.tone(Craft.BRASS, 25)
	_box(k, y, [[-0.0335, 0.0290, 0.0280], [-0.0335, 0.0332, 0.0320], [-0.0325, 0.0342, 0.0330], [-0.0285, 0.0342, 0.0330], [-0.0275, 0.0332, 0.0320], [-0.0275, 0.0290, 0.0280]], 3.8)
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.SHELL, 5)          # Rahmen mit schrägen Lüftungsschlitzen
		k.box(Vector3(-0.1155, y, s * 0.0306), Vector3(0.0270, 0.0370, 0.0030), Basis(), 0.0012)
		k.tone = Craft.tone(Craft.RUBBER, 23)
		for i in 5:
			k.box(Vector3(-0.1155 + (i - 2) * 0.0048, y, s * 0.0320), Vector3(0.0024, 0.0290, 0.0010), Basis(Vector3.BACK, -0.18), 0.0004)
		for q: Vector2 in [Vector2(-0.0915, 0.0220), Vector2(-0.0915, -0.0220), Vector2(-0.0405, -0.0215)]:
			k.tone = Craft.tone(Craft.SHELL, 5)
			ToolParts.turned(k, Vector3(q.x, y + q.y, s * 0.0285), Vector3(0, 0, s), [Vector2(0.0050, 0.0), Vector2(0.0048, 0.0032), Vector2(0.0042, 0.0038), Vector2(0, 0.0038)], 18)
			ToolParts.screw(k, Vector3(q.x, y + q.y, s * 0.0322), Vector3(0, 0, s), 0.0026)
	# Bügelgriff wie bei der Kreissäge
	var was := k.xf
	k.xf = was * Transform3D(Basis(), Vector3(0, up, 0))
	k.tone = Craft.tone(Craft.SHELL, shell)
	ToolParts.sweep(k, HANDLE, 0.0, 0.0, 8.0, 56)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	ToolParts.sweep(k, HANDLE, 0.0, 0.2, 7.8, 56, 0.00035, 6.0, 0.00045)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	ToolParts.sweep(k, HANDLE, 0.0, 2.65, 5.45, 28, 0.0011)
	for i in 6:
		ToolParts.sweep(k, HANDLE, 0.0, 5.72 + i * 0.22, 5.84 + i * 0.22, 3, 0.0012)
	ToolParts.sweep(k, HANDLE, 0.0, 0.62, 0.78, 3, 0.0015)
	for s: float in [-1.0, 1.0]:
		for q: Vector2 in [Vector2(0.0235, 0.1130), Vector2(0.0080, 0.1385), Vector2(-0.1335, 0.0960)]:
			ToolParts.screw(k, Vector3(q.x, q.y, s * 0.0137), Vector3(0, 0, s), 0.0027)
	k.tone = Craft.tone(Craft.SHELL, 5 if shell == 9 else 7)          # Schalter
	var rows := []
	for q: Array in [[-0.0560, 0.1330, 0.0], [-0.0555, 0.1328, 0.0048], [-0.0500, 0.1305, 0.0064], [-0.0380, 0.1280, 0.0070], [-0.0250, 0.1290, 0.0064], [-0.0190, 0.1312, 0.0048], [-0.0185, 0.1315, 0.0]]:
		rows.append([Vector3(q[0], q[1], 0), Vector3(0, q[2], 0), Vector3(0, 0, q[2])])
	ToolParts.loft(k, rows, 3.0, 16)
	k.tone = Craft.tone(Craft.SHELL, 19)
	for s: float in [-1.0, 1.0]:
		ToolParts.turned(k, Vector3(-0.0060, 0.1440, 0), Vector3(0, 0, s), [Vector2(0.0050, 0.0), Vector2(0.0050, 0.0156), Vector2(0.0042, 0.0166), Vector2(0, 0.0168)], 18)
	k.xf = was
	# Akku mit Schiene
	k.tone = Craft.tone(Craft.SHELL, 7)
	k.box(Vector3(-0.1380, y + 0.002, 0), Vector3(0.0100, 0.0540, 0.0460), Basis(), 0.0020)
	k.xf = was * Transform3D(Basis(), pack)
	ToolSaw.battery(k, false)
	k.tone = Craft.tone(Craft.SHELL, 5)
	k.box(Vector3(-0.1180, 0.0990, -0.0300), Vector3(0.0420, 0.0044, 0.0500), Basis(), 0.0016)
	k.tone = Craft.tone(Craft.RUBBER, 23)
	for i in 5:
		k.box(Vector3(-0.1180 + (i - 2) * 0.0066, 0.1013, -0.0300), Vector3(0.0028, 0.0008, 0.0360), Basis(), 0.0003)
	k.xf = was


static func jigsaw(k: MeshKit) -> void:
	const Y := 0.062
	_common(k, Y, 0.0, 5, Vector3(-0.0420, 0.0120, 0.0300))
	# Getriebekopf aus Guss, gerippt und verschraubt
	k.tone = Craft.tone(Craft.DARK, 2)
	_box(k, Y, [[-0.0290, 0.0300, 0.0275], [-0.0270, 0.0325, 0.0295], [0.0060, 0.0322, 0.0290], [0.0200, 0.0295, 0.0262], [0.0290, 0.0245, 0.0215], [0.0335, 0.0180, 0.0155], [0.0345, 0.0130, 0.0110], [0.0345, 0.0, 0.0]], 3.4)
	for i in 5:
		var x := -0.0200 + i * 0.0062
		_box(k, Y, [[x, 0.0312, 0.0280], [x, 0.0330, 0.0300], [x + 0.0004, 0.0336, 0.0305], [x + 0.0020, 0.0336, 0.0305], [x + 0.0024, 0.0330, 0.0300], [x + 0.0024, 0.0312, 0.0280]], 3.4)
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.DARK, 2)
		k.box(Vector3(-0.0075, Y, s * 0.0300), Vector3(0.0270, 0.0250, 0.0040), Basis(), 0.0014)
		for q: Vector2 in [Vector2(-0.0175, -0.0090), Vector2(0.0025, -0.0090), Vector2(-0.0175, 0.0090), Vector2(0.0025, 0.0090)]:
			ToolParts.screw(k, Vector3(q.x, Y + q.y, s * 0.0320), Vector3(0, 0, s), 0.0022)
		# Pendelhub: Drehknopf mit Zeiger
		k.tone = Craft.tone(Craft.SHELL, 5)
		ToolParts.turned(k, Vector3(-0.0075, Y, s * 0.0318), Vector3(0, 0, s), [Vector2(0.0072, 0), Vector2(0.0072, 0.0022), Vector2(0.0064, 0.0030), Vector2(0, 0.0030)], 24)
		k.box(Vector3(-0.0075, Y, s * 0.0358), Vector3(0.0034, 0.0130, 0.0040), Basis(Vector3.BACK, 0.6), 0.0012)
	# Stellrad für die Hubzahl
	k.tone = Craft.tone(Craft.RUBBER, 7)
	ToolParts.turned(k, Vector3(0.0385, 0.0980, 0), Vector3.RIGHT, [Vector2(0.0, -0.004), Vector2(0.0066, -0.004), Vector2(0.0066, 0.0010), Vector2(0.0058, 0.0020), Vector2(0, 0.0022)], 12)
	# Sockel zur Fußplatte: Winkelverstellung mit Langloch
	k.tone = Craft.tone(Craft.DARK, 2)
	k.box(Vector3(-0.0640, 0.0180, 0), Vector3(0.0840, 0.0300, 0.0260), Basis(), 0.0030)
	for s: float in [-1.0, 1.0]:
		var fan := PackedVector2Array([Vector2(-0.0230, 0.0), Vector2(0.0230, 0.0)])
		for i in 13:
			var a := PI * i / 12
			fan.append(Vector2(cos(a) * 0.0220, 0.0030 + sin(a) * 0.0220))
		ToolParts.plate(k, fan, Transform3D(Basis(), Vector3(-0.0640, 0.0040, s * 0.0145)), 0.0015)
		k.tone = Craft.tone(Craft.RUBBER, 23)
		var slot := []
		for i in 11:
			var a := lerpf(0.5, PI - 0.5, i / 10.0)
			slot.append([Vector3(-0.0640 + cos(a) * 0.0160, 0.0070 + sin(a) * 0.0160, s * 0.0160), Vector3(cos(a), sin(a), 0) * (0.0018 if i > 0 and i < 10 else 0.0), Vector3(0, 0, 0.0004)])
		ToolParts.loft(k, slot, 5.0, 10)
		ToolParts.screw(k, Vector3(-0.0640, 0.0230, s * 0.0162), Vector3(0, 0, s), 0.0042)
		k.tone = Craft.tone(Craft.DARK, 2)
	# Führungsrolle hinter dem Blatt
	k.tone = Craft.tone(Craft.STEEL, 22)
	for s: float in [-1.0, 1.0]:
		ToolParts.loft(k, [[Vector3(-0.0150, 0.0330, s * 0.0052), Vector3(0.0040, 0, 0), Vector3(0, 0, 0.0011)], [Vector3(-0.0150, 0.0200, s * 0.0052), Vector3(0.0044, 0, 0), Vector3(0, 0, 0.0011)], [Vector3(-0.0135, 0.0100, s * 0.0052), Vector3(0.0052, 0, 0), Vector3(0, 0, 0.0011)], [Vector3(-0.0130, 0.0070, s * 0.0052), Vector3(0.0030, 0, 0), Vector3(0, 0, 0.0011)], [Vector3(-0.0130, 0.0065, s * 0.0052), Vector3.ZERO, Vector3.ZERO]], 4.0, 14)
		ToolParts.turned(k, Vector3(-0.0130, 0.0120, s * 0.0062), Vector3(0, 0, s), [Vector2(0.0022, 0), Vector2(0.0020, 0.0010), Vector2(0, 0.0013)], 12)
	k.tone = Craft.tone(Craft.BRASS, 25)
	ToolParts.turned(k, Vector3(-0.0130, 0.0120, 0), Vector3.BACK, [Vector2(0, -0.0040), Vector2(0.0068, -0.0040), Vector2(0.0072, -0.0034), Vector2(0.0072, -0.0012), Vector2(0.0060, -0.0008), Vector2(0.0060, 0.0008), Vector2(0.0072, 0.0012), Vector2(0.0072, 0.0034), Vector2(0.0068, 0.0040), Vector2(0, 0.0040)], 28)
	# Drahtbügel als Berührschutz und Blasdüse
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.tube(PackedVector3Array([Vector3(0.0230, 0.0420, -0.0130), Vector3(0.0260, 0.0220, -0.0130), Vector3(0.0265, 0.0130, -0.0120), Vector3(0.0268, 0.0100, -0.0080), Vector3(0.0268, 0.0100, 0.0080), Vector3(0.0265, 0.0130, 0.0120), Vector3(0.0260, 0.0220, 0.0130), Vector3(0.0230, 0.0420, 0.0130)]), 0.0013, 8)
	k.tone = Craft.tone(Craft.RUBBER, 7)
	ToolParts.turned(k, Vector3(-0.0180, 0.0350, 0.0140), Vector3(0.5, -0.8, -0.3), [Vector2(0.0040, 0), Vector2(0.0036, 0.0140), Vector2(0.0022, 0.0170), Vector2(0.0014, 0.0170)], 14)
	ToolParts.screw(k, Vector3(0.0000, 0.0034, 0.0290), Vector3.UP, 0.0026)
	ToolParts.screw(k, Vector3(0.0000, 0.0034, -0.0290), Vector3.UP, 0.0026)


## Spannfutter der Stichsäge, fährt mit dem Blatt
static func clamp(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0040, 0.0150), Vector2(0.0074, 0.0154), Vector2(0.0080, 0.0166), Vector2(0.0080, 0.0186), Vector2(0.0070, 0.0192), Vector2(0.0070, 0.0204), Vector2(0.0080, 0.0210), Vector2(0.0080, 0.0290), Vector2(0.0068, 0.0304), Vector2(0.0050, 0.0310)], 28)
	ToolParts.screw(k, Vector3(0.0078, 0.0250, 0), Vector3.RIGHT, 0.0022)
	k.tone = Craft.tone(Craft.LACQUER, 17)
	k.box(Vector3(0, 0.0230, 0.0110), Vector3(0.0042, 0.0050, 0.0080), Basis(), 0.0012)


static func laser(k: MeshKit) -> void:
	const Y := 0.0755
	_common(k, Y, 0.0150, 9, Vector3(-0.0470, 0.0220, 0.0300))
	# Laserkopf: weißes Gehäuse mit Kühlkörper und Leuchtfenster
	k.tone = Craft.tone(Craft.SHELL, 9)
	_box(k, 0.0810, [[-0.0290, 0.0250, 0.0265], [-0.0280, 0.0275, 0.0290], [-0.0240, 0.0285, 0.0300], [0.0220, 0.0285, 0.0300], [0.0310, 0.0265, 0.0280], [0.0365, 0.0220, 0.0235], [0.0385, 0.0160, 0.0180], [0.0385, 0.0, 0.0]], 4.2)
	k.tone = Craft.tone(Craft.DARK, 2)
	for i in 7:
		k.box(Vector3(0.0395, 0.0810 + (i - 3) * 0.0044, 0), Vector3(0.0060, 0.0018, 0.0300), Basis(), 0.0005)
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.SHELL, 23)
		k.box(Vector3(-0.0030, 0.0790, s * 0.0296), Vector3(0.0420, 0.0170, 0.0036), Basis(), 0.0014)
		k.tone = Craft.tone(Craft.GLOW, 13)
		k.box(Vector3(-0.0030, 0.0790, s * 0.0312), Vector3(0.0330, 0.0082, 0.0016), Basis(), 0.0005)
		k.tone = Craft.tone(Craft.SHELL, 23)
		for i in 3:
			k.box(Vector3(-0.0030 + (i - 1) * 0.0090, 0.0790, s * 0.0320), Vector3(0.0016, 0.0100, 0.0014), Basis(), 0.0004)
		for q: Vector2 in [Vector2(-0.0205, 0.1000), Vector2(0.0220, 0.1000), Vector2(0.0220, 0.0600), Vector2(-0.0205, 0.0600)]:
			ToolParts.screw(k, Vector3(q.x, q.y, s * 0.0292), Vector3(0, 0, s), 0.0024)
		# Füße mit Langloch und Rändelschraube, darunter Gleitschuhe
		for q: Array in [[0.0240, 0.0660], [-0.0940, 0.0560]]:
			var x: float = q[0]
			var top: float = q[1]
			k.tone = Craft.tone(Craft.DARK, 2)
			ToolParts.loft(k, [[Vector3(x, top + 0.003, s * 0.0262), Vector3(0.0070, 0, 0), Vector3(0, 0, 0.0036)], [Vector3(x, top - 0.002, s * 0.0268), Vector3(0.0092, 0, 0), Vector3(0, 0, 0.0042)], [Vector3(x - 0.001, top * 0.55, s * 0.0285), Vector3(0.0082, 0, 0), Vector3(0, 0, 0.0040)], [Vector3(x - 0.002, 0.0120, s * 0.0305), Vector3(0.0100, 0, 0), Vector3(0, 0, 0.0040)], [Vector3(x - 0.002, 0.0060, s * 0.0310), Vector3(0.0150, 0, 0), Vector3(0, 0, 0.0060)], [Vector3(x - 0.002, 0.0050, s * 0.0310), Vector3(0.0150, 0, 0), Vector3(0, 0, 0.0060)]], 5.0, 20)
			k.tone = Craft.tone(Craft.RUBBER, 23)
			ToolParts.loft(k, [[Vector3(x, top * 0.80, s * 0.0318), Vector3.ZERO, Vector3.ZERO], [Vector3(x, top * 0.78, s * 0.0318), Vector3(0.0022, 0, 0), Vector3(0, 0, 0.0010)], [Vector3(x - 0.001, top * 0.42, s * 0.0332), Vector3(0.0022, 0, 0), Vector3(0, 0, 0.0010)], [Vector3(x - 0.001, top * 0.40, s * 0.0332), Vector3.ZERO, Vector3.ZERO]], 4.0, 12)
			k.tone = Craft.tone(Craft.BRASS, 25)
			ToolParts.turned(k, Vector3(x, top * 0.60, s * 0.0322), Vector3(0, 0, s), [Vector2(0.0056, 0), Vector2(0.0056, 0.0012), Vector2(0.0062, 0.0018), Vector2(0.0062, 0.0050), Vector2(0.0054, 0.0058), Vector2(0, 0.0058)], 14)
	# Optik unter dem Kopf mit Kühlrippen
	k.tone = Craft.tone(Craft.DARK, 2)
	var pr: Array = [Vector2(0.0230, 0.0)]
	for i in 4:
		pr.append_array([Vector2(0.0225, 0.0010 + i * 0.0042), Vector2(0.0225, 0.0030 + i * 0.0042), Vector2(0.0185, 0.0032 + i * 0.0042), Vector2(0.0185, 0.0050 + i * 0.0042)])
	pr.append_array([Vector2(0.0190, 0.0190), Vector2(0.0150, 0.0230), Vector2(0.0130, 0.0236), Vector2(0.0120, 0.0220)])
	ToolParts.turned(k, Vector3(0, 0.0580, 0), Vector3.DOWN, pr, 44)
	k.tone = Craft.tone(Craft.GLOW, 13)
	ToolParts.turned(k, Vector3(0, 0.0580, 0), Vector3.DOWN, [Vector2(0.0188, 0.0076), Vector2(0.0192, 0.0078), Vector2(0.0192, 0.0092), Vector2(0.0188, 0.0094)], 44)
	ToolParts.turned(k, Vector3(0, 0.0580, 0), Vector3.DOWN, [Vector2(0.0122, 0.0224), Vector2(0, 0.0224)], 28)
	# Lichtleiter vom Gehäuse zum Kopf, in Schellen
	for s: float in [-1.0, 1.0]:
		k.tone = Craft.tone(Craft.RUBBER, 7)
		var p := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			p.append(Vector3(lerpf(-0.0700, 0.0080, t), 0.1060 + sin(t * PI) * 0.0110, s * (0.0190 + 0.0030 * sin(t * PI))))
		k.tube(p, 0.0032, 12)
		k.tone = Craft.tone(Craft.BRASS, 25)
		for i: int in [1, 7, 13]:
			ToolParts.turned(k, p[i], p[i + 1] - p[i], [Vector2(0.0030, -0.0030), Vector2(0.0044, -0.0028), Vector2(0.0046, 0.0), Vector2(0.0044, 0.0028), Vector2(0.0030, 0.0030)], 14)


## Fassung der drehenden Linse
static func lens(k: MeshKit) -> void:
	k.tone = Craft.tone(Craft.BRASS, 25)
	for i in 20:
		var a := TAU * i / 20
		k.box(Vector3(cos(a) * 0.0162, 0.0010, sin(a) * 0.0162), Vector3(0.0016, 0.0064, 0.0024), Basis(Vector3.UP, -a), 0.0005)
	k.tone = Craft.tone(Craft.DARK, 2)
	k.lathe(Vector3.ZERO, [Vector2(0.0060, -0.0060), Vector2(0.0090, -0.0058), Vector2(0.0110, -0.0040), Vector2(0.0120, -0.0026)], 32)
	k.tone = Craft.tone(Craft.STEEL, 1)
	k.lathe(Vector3.ZERO, [Vector2(0.0128, 0.0044), Vector2(0.0150, 0.0052), Vector2(0.0150, 0.0066), Vector2(0.0128, 0.0070)], 36)
