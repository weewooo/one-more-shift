class_name CarAlarmHazard
extends TrapHazard
## Parked utility van of the streets (sw_vehicle) with fuel cans on the roof (environment:car_alarm), 2 x 4.5 m. A thrown body breaks on it; that, a shot, a
## kick or a blast starts the alarm. For `lure_time` s it wails and flashes and calls enemies over, the last second beeps
## fast, then it blows. The wreck burns out and is replaced after `cooldown` once no player is near.

const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")
const MID := Vector3(0, 1.0, 0)
@export var paint: StringName = &"car_c"      ## ChunkMats key, like every parked van
@export var lure_time := 5.0
@export var lure_range := 34.0
@export var fresh_distance := 18.0   ## no player this close when the car comes back
var _trigger: HazardTrigger
var _tags: Array = []
var _beep := 0.0
var _burn := 0.0
var _wreck := false
var _optics: Array[StandardMaterial3D] = []
var _horn: AudioStreamPlayer3D

func _init() -> void:
	hazard_type = "car_alarm"
	label = "WRECK"
	omni = true
	cooldown = 45.0
	kill_zone_size = Vector3(2.5, 2.3, 5.0)
	kill_zone_offset = Vector3(0, 1.15, 0)

func _build() -> void:
	super._build()
	add_box_shape(Vector3(1.72, 0.95, 3.2), Vector3(0, 1.375, -0.5))   # same cabin box as SwVehicle.place
	_park_van()
	_horn = HazardKit.loop_player(self, "hazard_car_alarm", 2.0, 9.0)
	if _horn:
		_horn.position = MID
		_horn.max_distance = lure_range + 16.0
		_horn.stream_paused = true
	_trigger = add_trigger(Vector3(1.76, 0.75, 4.4), Vector3(0, 0.6, 0), _on_trigger)

## The mesh is shared with all parked vans. Only its lamps get a private material, for the flashing.
func _park_van() -> void:
	if model == null or not Vehicle.available():
		push_warning("car alarm without a van: model not imported")
		return
	ChunkMats.warm()   # returns at once inside a built room
	for part in ["Shell", "SlidingDoor"]:
		var mi := MeshInstance3D.new()
		mi.name = part
		mi.mesh = Vehicle._parts[part]
		mi.set_surface_override_material(0, ChunkMats.get_mat(paint))
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src != null and src.resource_name == "Optics":
				var lamp := src.duplicate() as StandardMaterial3D
				lamp.emission = Color("ffd7a0")   # lamp_warm
				lamp.emission_energy_multiplier = 0.0
				lamp.emission_enabled = true
				mi.set_surface_override_material(i, lamp)
				_optics.append(lamp)
		model.add_child(mi)

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if amount > 0.0 and is_armed() and not net_locked():
		_on_trigger(info)
	return false

func _on_trigger(info: Dictionary) -> void:
	_start(info.get("tags", []))

func _on_kill(target: Node, info: Dictionary) -> void:
	var p: Vector3 = info.get("point", global_position)
	HazardKit.pose(target, "press")
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.3
	HazardKit.sfx(self, p, "hazard_press_slam", 0.0)
	Sfx.play_at(self, p, &"glass_break", &"hit_body", 0.06, 0.0)
	HazardKit.fx(get_tree(), "glass", p, Vector3.UP, 1.0)
	if phase == Phase.READY:
		_start(info.get("tags", []))

func _start(tags: Array) -> void:
	_tags = tags.filter(func(t: Variant) -> bool: return not str(t).begins_with("environment:"))
	enter(Phase.WARN)

func _entered(p: int) -> void:
	if _trigger == null:
		return
	_trigger.armed = p == Phase.READY and active
	_beep = 0.0
	if _horn:
		_horn.stream_paused = p != Phase.WARN
		_horn.pitch_scale = 1.0
		if p == Phase.WARN and DisplayServer.get_name() != "headless":
			_horn.play()
	if p == Phase.READY and _wreck:
		_paint(false)

func _tick(dt: float) -> void:
	if phase == Phase.WARN:
		_beep -= dt
		if _beep <= 0.0:
			var late := phase_t > lure_time - 1.3
			_beep = 0.2 if late else 0.62
			if _horn:   # the wail winds up before the blast
				_horn.pitch_scale = 1.45 if late else 1.0
			HazardKit.noise(get_tree(), to_global(MID), lure_range)
		if phase_t >= lure_time:
			enter(Phase.COOLDOWN)
			_paint(true)
			_burn = 5.0
			HazardKit.fx(get_tree(), "smoke_column", to_global(MID + Vector3.UP * 0.6), Vector3.UP, 1.0)
			detonate(to_global(MID + Vector3.UP * 0.5), Launch.merge_tags(_tags, ["alarm_bait"]))
	elif phase == Phase.COOLDOWN and _burn > 0.0:
		var before := _burn
		_burn -= dt
		if int(before * 9.0) != int(_burn * 9.0):
			FlamePuff.burst(self, to_global(Vector3(randf_range(-0.5, 0.5), 0.95, randf_range(-1.3, 1.2))), Vector3.UP, 0.8)

func _paint(burnt: bool) -> void:
	_wreck = burnt
	if model == null:
		return
	model.scale.y = 0.9 if burnt else 1.0
	var cans := piece("Cans")
	if cans:
		cans.visible = not burnt
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = load("res://game/world/hazards/burn_response.gd").soot() if burnt else null

func _can_reset() -> bool:
	return player_distance() > fresh_distance and people_clear(MID, Vector3(1.9, 1.6, 4.6))

func _animate(_dt: float) -> void:
	var red := 0.0
	if phase == Phase.WARN:
		red = 0.8 if reduced_flash() else (1.8 if fmod(_pulse, 0.4) < 0.2 else 0.3)
	elif phase == Phase.COOLDOWN or not active:
		red = 0.0
	for lamp in _optics:
		lamp.emission_energy_multiplier = red
