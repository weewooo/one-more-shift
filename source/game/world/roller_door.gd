class_name RollerDoor
extends StaticBody3D
## Roller door for a bonus route. Opened by the room goal (`open()`) or by a nearby explosion (`blast`).
## Named "Shutter" by the arena: child 1 is the visible slat box that rolls up.

signal opened

const BLAST_RANGE := 9.0
@export var size := Vector3(0.3, 4.0, 4.0)
var is_open := false
var _slats: MeshInstance3D

func _ready() -> void:
	add_to_group(&"hanging_fixtures")
	collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	_slats = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	_slats.mesh = bm
	add_child(_slats)

func blast(origin: Vector3) -> void:
	if global_position.distance_to(origin) < BLAST_RANGE:
		open("explosion")

func open(_cause := "goal") -> void:
	if is_open:
		return
	is_open = true
	Sfx.play_at(self, global_position, &"door_open", &"hit_body", 0.05, -4.0)
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(_slats, "position:y", size.y + 0.1, 0.75)
	tw.tween_callback(func() -> void:
		visible = false
		collision_layer = 0
		opened.emit())
