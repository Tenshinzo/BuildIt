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
			if q[2]:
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
			check(m.parts.any(func(q: Array) -> bool: return q[2]) or act == Plan.HAMMER, name + " hat ein bewegliches Teil")
		print("%s: %d Teile, %d Dreiecke, %.0f x %.0f x %.0f mm" % [name, m.parts.size(), tris, all.size.x * 1000, all.size.y * 1000, all.size.z * 1000])
	Robot.part("Kopf")
	for piece: String in Robot.BONES.values() + ["Hand_links", "Guertel", "Helm", "Augen", "Mund", "Benommen", "Stern", "Oberarm_rechts", "Unterarm_rechts", "Faust",
			"Faust_Finger", "Tasche_klein", "Tasche_gross", "Weste", "Tragegestell", "Schuh", "Schuhschaft", "Sohle", "Sprintstreifen", "Stirnlampe", "Suchantenne"]:
		check(Robot._meshes.has(piece), "Figur.blend: Teil %s fehlt" % piece)
		if Robot._meshes.has(piece):
			var b: AABB = Robot._meshes[piece].get_aabb()
			check(b.size.length() < 1.0 and b.get_center().length() < 0.6, "Figur.blend: %s ist zu groß oder zu weit vom Gelenk" % piece)
	print("Modelle OK" if fails == 0 else "FEHLER: %d" % fails)
	quit(int(fails > 0))
