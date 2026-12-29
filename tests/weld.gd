extends Node
## Schweiß-Set ansehen, ohne Netz: godot --path . -- run=weld. Bilder landen in shots/.

var game: Node


func shot(name: String, frames := 30) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	im.save_jpg("res://shots/w_%s.jpg" % name, 0.9)


func _ready() -> void:
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("res://shots")
	Engine.max_fps = 60
	var p: Player = game.player
	p.jump_to(Vector3(6, 0, 28))
	var plate := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.6, 1.0, 0.02)
	plate.mesh = b
	plate.material_override = Mats.dark()
	plate.position = Vector3(6, 0.9, 26.4)
	game.add_child(plate)
	var k := Weld.kit()
	k.position = Vector3(5.0, 0, 27.0)
	k.rotation.y = 2.4
	game.add_child(k)
	var seam: Array[Vector3] = [Vector3(6, 1.1, 26.41), Vector3.BACK, Vector3.RIGHT]
	var all := []
	for i in 2:
		var r := Robot.new(Robot.COLORS[i + 1])
		game.add_child(r)
		r.position = Vector3(7.8 + i * 1.5, 0, 26.0 + i * 0.5)
		r.rotation.y = PI - 0.3 + i * 1.7
		var on := {}
		for u in Robot.VISIBLE:
			on[u] = i == 1 and u in ["v1", "il", "wt"]
		r.equip(on, [0, 0, 0])
		r.welding = true
		all.append(r)
	var front := MeshInstance3D.new()
	front.mesh = b
	front.material_override = Mats.dark()
	front.position = Vector3(8.6, 0.6, 26.5)
	front.rotation.y = PI * 0.5 - 0.0
	game.add_child(front)
	all[1].spot = [Vector3(8.612, 0.95, 26.45), Vector3.RIGHT, Vector3.UP] as Array[Vector3]
	all[1].rotation.y = PI * 0.5
	all[1].position = Vector3(9.3, 0, 26.5)
	all[1].arc = true
	get_tree().process_frame.connect(func() -> void:
		for r: Robot in all:
			r.animate(0.016))
	p.face(Vector3(6.0, 1.0, 26.4))
	p.welding = true
	await shot("ruhe", 60)
	p.pitch = -1.0
	await shot("unten")
	p.face(seam[0])
	p.seam = seam
	p.arc = true
	await shot("naht", 40)
	p.arc = false
	p.welding = false
	p.jump_to(Vector3(8.6, 0, 28.4))
	p.face(Vector3(8.6, 1.1, 26.2))
	await shot("figuren", 40)
	p.jump_to(Vector3(5.6, 0, 27.9))
	p.face(Vector3(5.0, 0.15, 27.0))
	await shot("set")
	get_tree().quit()
