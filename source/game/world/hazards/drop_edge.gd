class_name DropEdge
extends EnvHazard
## Drop / void edge (environment:void) for roof edges and shafts. Origin = middle of the railing gap at floor level, edge
## along X, the drop on the +Z side. The broken railing (two 1.6 m stubs, 1.6 m gap, amber strobe, hazard-striped edge)
## marks the spot; the lethal part is the invisible fall volume below floor level in front of the edge: a launched target
## that drops into it dies with environment:void. The railing itself is solid and harmless.

const MODEL := "res://assets/models/hazards/drop_edge.glb"

@export var show_railing := true
@export var drop_size := Vector3(6.0, 10.0, 8.0)   ## fall volume (x width, y depth below floor, z reach past the edge)
@export var drop_top := -0.6                       ## top of the fall volume relative to the floor

var _lamps: Array = []

func _init() -> void:
	hazard_type = "void"
	feedback_radius = 12.0

func _build() -> void:
	kill_zone_size = drop_size
	kill_zone_offset = Vector3(0, drop_top - drop_size.y * 0.5, drop_size.z * 0.5)
	if not show_railing:
		return
	var model := instance_model(MODEL)
	if model:
		_lamps = HazardMats.apply(model).get(&"emit_amber", [])
	for s in [-1, 1]:
		add_box_shape(Vector3(1.65, 1.12, 0.08), Vector3(s * 1.6, 0.56, -0.12))

func _active_changed(_v: bool) -> void:
	if is_in_group(&"hazard"):
		remove_from_group(&"hazard")   # railing is not lethal; only the fall volume kills

func _process(_dt: float) -> void:
	var on := fmod(Time.get_ticks_msec() * 0.001, 1.1) < 0.12
	for m in _lamps:
		(m as StandardMaterial3D).emission_energy_multiplier = 7.0 if on else 0.4

func _nearest_point(p: Vector3) -> Vector3:
	var l := to_local(p)
	var lo := kill_zone_offset - kill_zone_size * 0.5
	var hi := kill_zone_offset + kill_zone_size * 0.5
	return to_global(l.clamp(lo, hi))

func _on_kill(target: Node, info: Dictionary) -> void:
	HazardKit.sfx(self, info.get("point", global_position), "hazard_void_whoosh", 0.0)
	HazardKit.push(target, Vector3(0, -6.0, 0))
