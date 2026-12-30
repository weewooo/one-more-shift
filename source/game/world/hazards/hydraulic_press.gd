class_name HydraulicPress
extends EnvHazard
## Hydraulic stamping press (environment:press). Footprint 3.2 x 1.7 m, 5.7 m tall, opening along X, front toward +Z.
## Cycle: UP (wait `interval`) -> WARN (beacons + alarm, `warn_time`) -> STAMP (ram slams down in `stamp_time`) -> HOLD ->
## RETURN. Only the ram is lethal, and only while it is coming down / pressed: launched targets between ram and bed die
## with environment:press; one that arrived in the bed zone during WARN or STAMP also gets `press_timed` (skillshot).
## `auto_sense`: no idle cycle, it stamps as soon as a launched target lands on the bed (easier, for tight rooms).

enum Phase { UP, WARN, STAMP, HOLD, RETURN }
const MODEL := "res://assets/models/hazards/press.glb"
const BED_Y := 0.58
const RAM_UP_Y := 3.6

@export var interval := 2.2
@export var warn_time := 0.7
@export var stamp_time := 0.16
@export var hold_time := 0.4
@export var return_time := 1.3
@export var auto_sense := false
@export var phase_offset := 0.0       ## seconds, desync neighbouring presses

## The moving ram: a hazard body (group "hazard" only while lethal) with the hazard_type enemies read on contact.
class PressRam extends AnimatableBody3D:
	var hazard_type := "press"

var phase := Phase.UP
var ram: AnimatableBody3D
var _ram_mesh: Node3D
var _t := 0.0

## Strokes so far. The host's count leads, so the ram comes down at the same moment on both PCs.
var strokes := 0:
	set(v):
		var fresh := v != strokes
		strokes = v
		if fresh and NetShare.guest() and is_node_ready():
			_enter(Phase.WARN)
var _lamps: Array = []
var _light: OmniLight3D
var _bed: Area3D
var _arrived := {}     ## target id -> phase when it entered the bed zone

func _init() -> void:
	hazard_type = "press"
	feedback_radius = 2.5

func _build() -> void:
	# static frame: bed + columns + crown (never lethal: the body is kept out of group "hazard", see set_active)
	add_box_shape(Vector3(2.7, 0.58, 1.35), Vector3(0, 0.29, 0))
	for s in [-1, 1]:
		add_box_shape(Vector3(0.3, 4.0, 0.5), Vector3(s * 1.38, 2.15, 0))
	add_box_shape(Vector3(3.3, 0.55, 1.05), Vector3(0, 4.42, 0))
	var model := instance_model(MODEL)
	var em := {}
	if model:
		em = HazardMats.apply(model, {&"paint_yellow": &"steel"})   # yellow only in the stripes and the lamps
		_ram_mesh = model.find_child("Ram", true, false) as Node3D
	_lamps = em.get(&"emit_amber", [])
	ram = PressRam.new()
	ram.name = "Ram"
	ram.sync_to_physics = true
	ram.collision_layer = 1 | Player.PLATFORM_LAYER
	ram.collision_mask = 0
	add_child(ram)
	var rs := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(2.2, 0.62, 1.0)
	rs.shape = rb
	rs.position.y = 0.31
	ram.add_child(rs)
	ram.position.y = RAM_UP_Y
	ram.set_meta(&"hazard_owner", self)
	if _ram_mesh:   # mesh follows the body
		var b := _ram_mesh.transform.basis
		_ram_mesh.get_parent().remove_child(_ram_mesh)
		ram.add_child(_ram_mesh)
		_ram_mesh.transform = Transform3D(b, Vector3.ZERO)
	_light = add_light(Vector3(0, 4.9, 0.4), Color("ffd8a1"), 0.0, 5.0)
	_bed = Area3D.new()
	_bed.name = "BedZone"
	_bed.collision_layer = 0
	_bed.collision_mask = 2
	_bed.monitorable = false
	var bc := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(2.3, RAM_UP_Y - BED_Y, 1.3)
	bc.shape = bb
	bc.position.y = BED_Y + (RAM_UP_Y - BED_Y) * 0.5
	_bed.add_child(bc)
	add_child(_bed)
	_t = -phase_offset
	NetProp.bind(self, [&"strokes"])

## The frame is solid but harmless; the ram is the hazard body while it comes down.
func _active_changed(_v: bool) -> void:
	if is_in_group(&"hazard"):
		remove_from_group(&"hazard")
	_set_ram_lethal(phase == Phase.STAMP or phase == Phase.HOLD)

func _set_ram_lethal(on: bool) -> void:
	if ram == null:
		return
	if on and active:
		ram.add_to_group(&"hazard")
	elif ram.is_in_group(&"hazard"):
		ram.remove_from_group(&"hazard")

func ram_bottom() -> float:
	return ram.position.y if ram else RAM_UP_Y

func is_lethal() -> bool:
	return phase == Phase.STAMP or phase == Phase.HOLD

func _physics_process(dt: float) -> void:
	if not active:
		return
	_t += dt
	_track_arrivals()
	match phase:
		Phase.UP:
			if not NetShare.guest() and ((auto_sense and _launched_on_bed()) or (not auto_sense and _t >= interval)):
				strokes += 1
				_enter(Phase.WARN)
		Phase.WARN:
			if _t >= (warn_time * 0.3 if auto_sense else warn_time):
				_enter(Phase.STAMP)
		Phase.STAMP:
			var k := clampf(_t / stamp_time, 0.0, 1.0)
			ram.position.y = lerpf(RAM_UP_Y, BED_Y, k * k)
			_crush()
			if k >= 1.0:
				_enter(Phase.HOLD)
		Phase.HOLD:
			_crush()
			if _t >= hold_time:
				_enter(Phase.RETURN)
		Phase.RETURN:
			var k2 := clampf(_t / return_time, 0.0, 1.0)
			ram.position.y = lerpf(BED_Y, RAM_UP_Y, k2 * k2 * (3.0 - 2.0 * k2))
			if k2 >= 1.0:
				_enter(Phase.UP)

func _process(_dt: float) -> void:
	var on := phase == Phase.WARN or phase == Phase.STAMP
	var blink := on and fmod(Time.get_ticks_msec() * 0.001, 0.25) < 0.125
	for m in _lamps:
		(m as StandardMaterial3D).emission_energy_multiplier = 3.0 if blink else (0.6 if active else 0.0)
	if _light:
		_light.light_energy = 1.4 if blink else 0.0

func _enter(p: Phase) -> void:
	phase = p
	_t = 0.0
	_set_ram_lethal(is_lethal())
	var top := global_position + Vector3(0, 4.6, 0)
	match p:
		Phase.WARN:
			HazardKit.sfx(self, top, "hazard_press_alarm", -6.0, 0.0)
		Phase.STAMP:
			HazardKit.sfx(self, top, "hazard_press_hiss", -8.0)
		Phase.HOLD:
			var bed := global_position + Vector3(0, BED_Y, 0)
			HazardKit.sfx(self, bed, "hazard_press_slam", 0.0, 0.03)
			HazardKit.fx(get_tree(), "dust", bed + global_basis.z * 0.6, Vector3.UP, 1.4)
			HazardKit.noise(get_tree(), bed, 20.0)
		Phase.UP:
			_arrived.clear()

func _launched_on_bed() -> bool:
	for a in _bed.get_overlapping_areas():
		var t := HazardKit.owner_of(a)
		if t != null and Launch.is_launched(t) and HazardKit.damageable_of(t) != null and HazardKit.damageable_of(t).alive:
			return true
	return false

func _track_arrivals() -> void:
	if _bed == null:
		return
	for a in _bed.get_overlapping_areas():
		var t := HazardKit.owner_of(a)
		if t != null and not _arrived.has(t.get_instance_id()):
			_arrived[t.get_instance_id()] = phase

## Kill every launched (or any, with kills_unlaunched) target whose hitbox is under the ram's underside.
func _crush() -> void:
	var bottom := global_position.y + ram_bottom() + 0.05
	for a in _bed.get_overlapping_areas():
		var t := HazardKit.owner_of(a)
		if t == null or t.is_in_group(&"player"):
			continue
		if not (kills_unlaunched or Launch.is_launched(t)):
			continue
		if (a as Node3D).global_position.y <= bottom:
			try_kill(t, (a as Node3D).global_position)

func _kill_tags(target: Node) -> Array:
	if target == null or not is_instance_valid(target):
		return []
	var arr: Variant = _arrived.get(target.get_instance_id())
	if arr != null and (int(arr) == Phase.WARN or int(arr) == Phase.STAMP):
		return ["press_timed"]
	return []

func _nearest_point(p: Vector3) -> Vector3:
	var l := to_local(p)
	return to_global(l.clamp(Vector3(-1.2, BED_Y, -0.6), Vector3(1.2, RAM_UP_Y + 0.6, 0.6)))

func _on_kill(target: Node, info: Dictionary) -> void:
	var p: Vector3 = info.get("point", global_position)
	HazardKit.sfx(self, p, "hazard_impale", 0.0, 0.1)
	HazardKit.fx(get_tree(), "debris", p, Vector3.UP, 0.6)
	for b in HazardKit.bodies_of(target):   # flattened: kill vertical motion, squeeze out sideways
		var v: Vector3 = b.linear_velocity
		b.linear_velocity = Vector3(v.x * 0.3 + randf_range(-1.5, 1.5), minf(v.y, 0.0) * 0.2, v.z * 0.3 + randf_range(-1.5, 1.5))
