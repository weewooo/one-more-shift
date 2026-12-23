class_name HazardTrigger
extends LashableProp
## Solid part of a trap that reacts to shots, kicks, the lash, thrown props and blasts. It never moves: `tripped` tells the
## owning TrapHazard. While disarmed it leaves the lashable group, so the hook and the boot ignore it.

signal tripped(info: Dictionary)

var box := Vector3.ONE
var armed := true: set = set_armed

func _ready() -> void:
	size = box
	super._ready()
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	contact_monitor = false
	continuous_cd = false
	mass = 400.0
	surface = &"metal"
	set_physics_process(false)
	set_armed(armed)

func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	cs.shape = shape
	add_child(cs)
	target_radius = minf(0.5, box.length() * 0.35)

func set_armed(v: bool) -> void:
	armed = v
	if not is_inside_tree():
		return
	if v:
		add_to_group(Launch.PROP_GROUP)
	elif is_in_group(Launch.PROP_GROUP):
		remove_from_group(Launch.PROP_GROUP)

func set_solid(v: bool) -> void:
	set_deferred(&"collision_layer", 1 if v else 0)

func _trip(info: Dictionary) -> void:
	if armed:
		tripped.emit(info)

func launch(_vel: Vector3, info: Dictionary = {}) -> void:
	_trip(info)

func suspend(_duration: float) -> void:
	pass

func on_impact(speed: float, info: Dictionary) -> void:
	if speed >= HIT_SPEED:
		_trip(info)

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if amount <= 0.0:
		return false
	super.apply_hit(amount, info)
	_trip(info)
	return false
