class_name Panes
extends Node3D
## Zeigt die losen Glasscheiben: abgestellt mit Kollision zum Aufheben, sonst in den Händen des Trägers.

const FRAGILE := 1.2           ## fällt man tiefer, zerbricht die Scheibe

var game: Node
var _views := {}               ## Nummer -> StaticBody3D

static var _mesh: Mesh
static var _mat: StandardMaterial3D


## Unterkante bei y = 0
static func mesh() -> Mesh:
	if _mesh == null:
		var m := MeshKit.new()
		m.box(Vector3(0, Plan.PANE.y * 0.5, 0), Plan.PANE, Basis(), 0.003)
		_mesh = m.mesh()
	return _mesh


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.62, 0.86, 0.84, 0.24)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.roughness = 0.05
		_mat.metallic_specular = 0.9
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.site.pane_changed.connect(_refresh)


func refresh_all() -> void:
	for id: int in _views.keys() + game.site.panes.keys():
		_refresh(id)


func _refresh(id: int) -> void:
	if not game.site.panes.has(id):
		if _views.has(id):
			_views[id].queue_free()
			_views.erase(id)
		return
	if not _views.has(id):
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Plan.PANE + Vector3(0, 0, 0.06)
		c.shape = s
		c.position.y = Plan.PANE.y * 0.5
		b.add_child(c)
		b.collision_mask = 0
		b.set_meta("pane", id)
		var m := MeshInstance3D.new()
		m.mesh = mesh()
		m.material_override = material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(m)
		add_child(b)
		_views[id] = b
	var pane: Dictionary = game.site.panes[id]
	_views[id].collision_layer = Yard.USE_LAYER if pane.by == 0 else 0
	if pane.by == 0:
		_views[id].global_transform = pane.at


func _process(_delta: float) -> void:
	for id: int in _views:
		var by: int = game.site.panes[id].by
		if by == game.player.pid:
			var c: Vector3 = game.player.cam.global_position
			_views[id].global_transform = Transform3D(Basis(Vector3.UP, game.player.yaw), c) * Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.12, -1.52, -0.72))
		elif by != 0 and game.net.mates.has(by):
			var m: Node3D = game.net.mates[by]
			_views[id].global_transform = m.global_transform * Transform3D(Basis(), Vector3(0, 0.25, -0.5))
