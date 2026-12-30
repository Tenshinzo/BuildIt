extends SceneTree
## Sind die Modelle aus Blender vollständig und brauchbar? godot --headless --path . -s tests/models.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FEHLER  ", what)


func _init() -> void:
	for key: int in ToolModels.FILES:
		var act := key / 10
		var tier := key % 10
		var name: String = ToolModels.FILES[key]
		var m := ToolModels._load(key)
		check(not m.parts.is_empty(), name + " hat Teile")
		var all := AABB()
		var tris := 0
		for q: Array in m.parts:
			var x: Transform3D = q[1]
			if q[2] == "Spin":
				x.origin += m.spin
			var box: AABB = x * (q[0] as Mesh).get_aabb()
			all = box if all.size == Vector3.ZERO else all.merge(box)
			for s in q[0].get_surface_count():
				var a: Array = q[0].surface_get_arrays(s)
				tris += a[Mesh.ARRAY_INDEX].size() / 3
				check(q[0].surface_get_material(s) != null, name + " hat überall ein Material")
		var grip := ToolModels.grip(act, tier)
		check(grip[1].is_normalized() and all.grow(0.03).has_point(grip[0]), "%s: Griff %s liegt am Werkzeug %s" % [name, grip[0], all])
		match act:       # Wo das Werkzeug das Bauteil berührt
			Plan.HAMMER: check(absf(all.position.x + ToolModels.FACE) < 0.006, "%s: Schlagfläche bei %.3f statt %.3f" % [name, all.position.x, -ToolModels.FACE])
			Plan.SAW: check(all.position.x < 0.0 and all.end.x > 0.0 and all.position.y > -0.09 and all.position.y < 0.01, "%s: Sägeblatt am Ursprung" % name)
			Plan.SCREW: check(absf(all.position.y) < 0.006, "%s: Spitze bei %.3f statt 0" % [name, all.position.y])
		if tier > 1:
			check(m.parts.any(func(q: Array) -> bool: return q[2] != "") or act == Plan.HAMMER, name + " hat ein bewegliches Teil")
		print("%s: %d Teile, %d Dreiecke, %.0f x %.0f x %.0f mm" % [name, m.parts.size(), tris, all.size.x * 1000, all.size.y * 1000, all.size.z * 1000])
	var wanted := {
		Blend.FIGURE: Robot.BONES.values() + ["Hand_links", "Guertel", "Helm", "Augen", "Mund", "Benommen", "Stern", "Oberarm_rechts", "Unterarm_rechts", "Faust",
			"Faust_Finger", "Tasche_klein", "Tasche_gross", "Weste", "Tragegestell", "Schuh", "Schuhschaft", "Sohle", "Sprintstreifen", "Stirnlampe", "Suchantenne"],
		Blend.BENCH: ["Stufe1", "Stufe2", "Lochwand_Loecher", "Stufe3", "Bildschirm", "Matte_Raster", "Stufe4", "Stufe5", "Hologramm"],
		Blend.GEAR: ["Frachtrucksack", "Jetpack", "Flamme", "Zusatztanks", "Schwebeduesen", "Leitflossen", "Energiezelle", "Klettermanschette_links", "Klettermanschette_rechts",
			"Schwebekiste", "Kaffeebecher", "Haken", "Seilrolle", "Kletterfuss", "Schwebemodul", "Fussduese", "Funkgeraet", "Funklicht", "Schubsgewehr", "Kartenrolle", "Schweissset", "Schweissbrenner", "Visier"],
		Blend.SITE: ["Materialkiste", "Baustrahler", "Flutlichtmast", "Seilpfosten", "Aufzug_Plattform", "Aufzug_Rahmen", "Baustrahler_Glas", "Flutlichtmast_Glas", "Drohne", "Drohnenrotor", "Drohnenladung", "Auftragsmarke", "Spendenbox", "Kaffeetisch"],
		Blend.YARD: ["Lager_Stein", "Lager_Holz", "Lager_Schrauben", "Lager_Glas"] + Yard.SIGNS.values(),
	}
	for file: String in wanted:
		var far: float = {Blend.FIGURE: 1.0, Blend.GEAR: 1.9, Blend.SITE: 10.0, Blend.BENCH: 4.2, Blend.YARD: 3.2}[file]      # größte erlaubte Ausdehnung in Metern
		var have := Blend.parts(file)
		for piece: String in wanted[file]:
			check(have.has(piece), "%s.blend: Teil %s fehlt" % [file.get_file(), piece])
			if have.has(piece):
				var b: AABB = have[piece].get_aabb()
				check(b.size.length() < far and b.get_center().length() < far * 0.6, "%s.blend: %s ist zu groß oder zu weit vom Leerobjekt" % [file.get_file(), piece])
	print("Modelle OK" if fails == 0 else "FEHLER: %d" % fails)
	quit(int(fails > 0))
