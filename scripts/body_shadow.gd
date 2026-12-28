class_name BodyShadow
extends Node3D
## Die eigene Figur: Sie wirft den Schatten, und beim Blick nach unten sieht man Beine, Schuhe und Gürtel.

const LAYER := 2           ## eigene Ebene, damit die Stirnlampe sie auslässt

var player: Player
var robot := Robot.new()
var tool := 0              ## setzt worker.gd


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10      # nach Kamera und Werkzeug
	add_child(robot)
	robot.first_person(LAYER)
	robot.position.z = 0.12     # etwas hinter den Augen, damit man die Füße sieht


func _process(delta: float) -> void:
	var at := player.get_global_transform_interpolated().origin - Vector3(0, player._eye_lag, 0)
	global_transform = Transform3D(Basis(Vector3.UP, player.yaw), at)
	robot.velocity = global_basis.inverse() * player.velocity
	robot.grounded = player.is_on_floor()
	robot.stunned = player.stun > 0.0
	robot.pitch = player.pitch
	robot.climbing = player.climbing > 0.0
	robot.tool = tool
	# Neue Bewegungen. set() übergeht, was die Figur noch nicht kennt.
	robot.set("jet", player.jet)
	robot.set("hover", player.hovering)
	robot.set("push", player.pushing)
	robot.set("hang", player.riding() and player.hook == Vector3.INF)
	robot.set("hook", player.hook)
	if player.site.players.has(player.pid):
		robot.wear(player.site, player.pid)
	if player.hand != Vector3.INF:
		robot.grip_at = robot.to_local(player.hand)
	robot.animate(delta)
