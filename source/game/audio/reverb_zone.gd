class_name ReverbZone
extends Area3D
## Place one per room (box shape) and set `preset` (hall | small | tunnel | outdoor, see AudioMix.REVERBS). While the
## player is inside, the shared reverb on the SFX bus crossfades to that preset. The room's default is "hall".

@export var preset: StringName = &"hall"
@export var size := Vector3(30, 12, 30)

func _ready() -> void:
	collision_layer = 0
	collision_mask = 4              ## player layer
	monitorable = false
	if get_child_count() == 0:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		add_child(cs)
	body_entered.connect(_on_enter)

func _on_enter(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	var d := get_node_or_null("/root/FxDirector")
	if d and d.get("mix") != null:
		d.mix.set_reverb(preset)
