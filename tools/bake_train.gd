extends SceneTree
## Baut Lok und Wagen aus scripts/rolling_stock.gd und legt sie samt Fernstufen in models/train ab.
## godot --headless --path . -s tools/bake_train.gd

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(RollingStock.DIR)
	var all := RollingStock.meshes()
	for file: String in all:
		var m := Decor.lods((all[file] as MeshKit).mesh())
		var a := m.surface_get_arrays(0)
		print("%s: %d Ecken, %d Dreiecke, %s" % [file, a[Mesh.ARRAY_VERTEX].size(), a[Mesh.ARRAY_INDEX].size() / 3, m.get_aabb()])
		var err := ResourceSaver.save(m, RollingStock.DIR + file + ".res", ResourceSaver.FLAG_COMPRESS)
		if err:
			printerr("FEHLER: ", file, " ", error_string(err))
	quit()
