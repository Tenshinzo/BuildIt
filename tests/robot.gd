extends Node
## Bilder der Figur in allen Haltungen: godot --path . -- run=robot

var game: Node


func _ready() -> void:
	game.menu.tips = false
	game._settings()
	game.hud.visible = false
	game.player.active = false
	game.worker.visible = false
	DirAccess.make_dir_recursive_absolute("res://shots")
	var p: Player = game.player
	p.global_position = Vector3(8.0, 0, 27.0)
	p.reset_physics_interpolation()
	p.face(Vector3(8.0, 0.75, 22.5))
	var all: Array[Robot] = []
	# Haltung, Tempo, Werkzeug, Drehung
	var poses := [["idle", 0.0, 0, 2.6], ["walk", 4.2, 1, 1.9], ["run", 6.9, 2, 1.5], ["jump", 3.0, 0, 2.3], ["stun", 0.0, 0, 2.7], ["hammer", 0.0, 0, 1.9], ["saw", 0.0, 1, 1.9], ["screw", 0.0, 2, 1.9]]
	for i in 8:
		var r := Robot.new(Robot.COLORS[i])
		game.add_child(r)
		r.position = Vector3(8.0 + (i % 4 - 1.5) * 1.25, 0, 23.4 if i < 4 else 21.4)
		if i >= 4:
			r.position.x += 0.55
			r.position.z = 24.6
		r.rotation.y = poses[i][3]
		r.velocity = Vector3(0, 0, -poses[i][1])
		r.tool = poses[i][2]
		r.grounded = poses[i][0] != "jump"
		r.stunned = poses[i][0] == "stun"
		r.position.y = 0.45 if poses[i][0] == "jump" else 0.0
		r.action = r.tool if i >= 5 else -1
		r.pitch = -0.35 if i >= 5 else 0.0
		all.append(r)
	for frame in 200:
		for r in all:
			r.swing = fmod(frame * 0.016, 0.72)
			r.animate(0.016)
		await get_tree().process_frame
		if frame in [120, 135, 150]:
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.resize(1600, int(1600.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
			im.save_jpg("res://shots/robot%d.jpg" % frame, 0.92)
	get_tree().quit()
