extends Node3D
## A burning corpse: soot overlay on its meshes and a few small flame bursts that follow the chest. Dies with the body.

static var _soot: StandardMaterial3D
var _target: Node3D
var _left := 2.2
var _next := 0.0

static func attach(target: Node, seconds := 2.2) -> void:
	if not is_instance_valid(target) or not target is Node3D or not target.is_inside_tree() or target.has_node(^"BurnResponse"):
		return
	var n: Node3D = load("res://game/world/hazards/burn_response.gd").new()
	n.name = "BurnResponse"
	n.set("_target", target)
	n.set("_left", seconds)
	target.add_child(n)

static func soot() -> StandardMaterial3D:
	if _soot == null:
		_soot = StandardMaterial3D.new()
		_soot.albedo_color = Color(0.018, 0.014, 0.012, 0.86)
		_soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_soot.roughness = 1.0
	return _soot

func _ready() -> void:
	for mi in _target.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = soot()

func _physics_process(dt: float) -> void:
	_left -= dt
	_next -= dt
	if _left <= 0.0 or not is_instance_valid(_target):
		queue_free()
		return
	if _next <= 0.0:
		_next = 0.16
		var p := Launch.point_of(_target) + Vector3(randf_range(-0.2, 0.2), randf_range(-0.15, 0.2), randf_range(-0.2, 0.2))
		FlamePuff.burst(self, p, Vector3.UP, 0.45 + 0.15 * _left)
