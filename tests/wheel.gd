extends Node
## Bilder vom Auswahlrad mit verschieden vielen Geräten, ohne die 3D-Welt:
## godot --path . -- run=wheel counts=1,2,5,11

var game: Node


func _ready() -> void:
	var counts := "1,5,11,13"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("counts="):
			counts = a.trim_prefix("counts=")
	DirAccess.make_dir_recursive_absolute("res://shots")
	get_viewport().disable_3d = true
	game.get_node("Post").visible = false
	game.start.visible = false
	game.guide.visible = false
	var back := TextureRect.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var photo := "res://shots/_back.jpg"
	if FileAccess.file_exists(photo):
		back.texture = ImageTexture.create_from_image(Image.load_from_file(photo))
	var layer := CanvasLayer.new()
	layer.layer = -1
	layer.add_child(back)
	add_child(layer)
	var w: Wheel = game.wheel
	var all: Array = Gadgets.LIST.keys()
	for c in counts.split(","):
		var n := int(c)
		var some: Array[String] = []
		for i in n:
			some.append(all[i] if i < all.size() else "neu%d" % i)      # mehr als es gibt: Felder ohne eigenes Modell
		w._models.keys().map(func(id: String) -> void: w._models[id].pivot.visible = false)
		w.gadgets = Fake.new(some, game)
		var t := Time.get_ticks_usec()
		w.start()
		print("%d Geräte: Öffnen %.1f ms" % [n, (Time.get_ticks_usec() - t) / 1000.0])
		for i in 3:
			w.move(Vector2.from_angle(TAU * (4 if n > 4 else 0) / n - PI * 0.5) * 40.0)
		for i in 40:
			w._animate(1.0 / 60.0)
		w.queue_redraw()
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://shots/rad_%d.jpg" % n, 0.93)
		w.cancel()
	get_tree().quit()


class Fake extends Gadgets:
	var some: Array[String]

	func _init(list: Array[String], g: Node) -> void:
		some = list
		game = g
		current = list[0]

	func owned() -> Array[String]:
		return some
