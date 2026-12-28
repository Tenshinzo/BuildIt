class_name BodyShadow
extends Node3D
## Die eigene Figur, die man selbst nie sieht: Sie wirft nur den Schatten zum Werkzeug.

const LAYER := 2           ## eigene Ebene, damit die Stirnlampe sie auslässt

var player: Player
var robot := Robot.new()


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10      # nach Kamera und Werkzeug
	add_child(robot)
	robot.shadow_only(LAYER)


func _process(delta: float) -> void:
	var at := player.get_global_transform_interpolated().origin - Vector3(0, player._eye_lag, 0)
	global_transform = Transform3D(Basis(Vector3.UP, player.yaw), at)
	robot.velocity = global_basis.inverse() * player.velocity
	robot.grounded = player.is_on_floor()
	robot.stunned = player.stun > 0.0
	robot.pitch = player.pitch
	if player.hand != Vector3.INF:
		robot.grip_at = to_local(player.hand)
	robot.animate(delta)
