extends Node
## Echtes Selbst-Update der fertigen exe gegen einen lokalen Server, aufgerufen von tests/selfupdate.py

var game: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			game.updater.origin = a.trim_prefix("from=")
			game.updater.latest = game.updater.origin + "latest.json"
	print("selfupdate ", Updater.current(), " ", Updater.can_install())
	game.updater.start()
	await get_tree().create_timer(90.0).timeout
	get_tree().quit(1)
