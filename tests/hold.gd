extends Node
## Prüft, ob das Werkzeug beim Laufen, Rennen und Drehen ruhig in der Hand liegt.
## godot --headless --fixed-fps 97 --path . -- run=hold

var game: Node


func _ready() -> void:
	process_priority = 100      # erst messen, wenn alles bewegt ist
	game.menu.tips = false
	game._settings()
	var p: Player = game.player
	var w: Worker = game.worker
	var bad := false
	for tool in 3:
		w.select(tool)
		p.global_position = Vector3(12.0, 0, 26.0)
		p.reset_physics_interpolation()
		p.yaw = 0.0
		p.auto_move = Vector2(0, -1.45)
		for i in 60:
			await get_tree().process_frame
		var last := Vector3.INF
		var worst := 0.0
		for i in 240:
			p.yaw += 0.02 * sin(i * 0.05)
			await get_tree().process_frame
			var node: Node3D = w._models[tool]
			var shown := node.get_global_transform_interpolated().origin if node.is_physics_interpolated_and_enabled() else node.global_position
			var at: Vector3 = p.cam.global_transform.affine_inverse() * shown
			if last != Vector3.INF:
				worst = maxf(worst, at.distance_to(last) / get_process_delta_time())
			last = at
		print("%s: bewegt sich in der Hand höchstens %.1f cm je Sekunde" % [Worker.NAMES[tool], worst * 100.0])
		bad = bad or worst > 0.12
	print("hold: FEHLER" if bad else "hold: OK")
	get_tree().quit(1 if bad else 0)
