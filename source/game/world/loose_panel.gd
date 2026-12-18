class_name LoosePanel
extends Node3D
## Loose sheet-metal wall panel hinged at its top edge. A nearby explosion (group "hanging_fixtures" -> blast) makes it
## swing and rattle; a short spring simulation that switches itself off at rest.
@export var panel_size := Vector2(2.2, 1.5)
var _angle := 0.0
var _speed := 0.0
var _rattled := false

func _ready() -> void:
	add_to_group(&"hanging_fixtures")
	set_physics_process(false)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6c7378")
	mat.metallic = 0.75
	mat.roughness = 0.45
	var box := BoxMesh.new()
	box.size = Vector3(panel_size.x, panel_size.y, 0.035)
	box.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.position.y = -panel_size.y * 0.5
	add_child(mi)

func blast(origin: Vector3) -> void:
	var d := global_position.distance_to(origin)
	if d >= 22.0:
		return
	_speed += 2.6 * (1.0 - d / 22.0) * (1.0 if int(d * 7.0) % 2 == 0 else -0.8)
	if not _rattled:
		_rattled = true
		Sfx.play_at(self, global_position, &"panel_rattle", &"hit_body", 0.2, -14.0)
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	_speed -= (_angle * 38.0 + _speed * 1.6) * dt
	_angle += _speed * dt
	rotation.x = _angle
	if absf(_angle) + absf(_speed) < 0.004:
		_angle = 0.0
		_speed = 0.0
		rotation.x = 0.0
		_rattled = false
		set_physics_process(false)
