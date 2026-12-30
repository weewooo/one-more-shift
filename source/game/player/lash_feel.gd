class_name LashFeel
extends Node
## What the player feels of a body on his hook: weight in the camera, whoosh by speed, hum of the taut rope, the blows. Only
## presentation, only the local player. Child of the player. Camera parts follow motion_scale, shake_scale and tilt_scale.

const WHOOSH_FROM := 5.0       ## m/s
const WHOOSH_GAP := 0.24       ## s between two at full speed
const DRAG := Vector3(0.35, 0.0, 0.55)   ## deg of pitch and roll toward the way he moves, at 16 m/s. The aim itself stays put
const FREQ := 4.5
const TINT := Color(1.0, 0.78, 0.36)     ## the amber of the hook marker
const ALARM := Color(1.0, 0.36, 0.2)     ## he is about to be free

var lash: Lash
var player: CharacterBody3D
var rig: CameraRig
var grip: LashGrip
var _hum := SfxLoop.new()
var _rush := SfxLoop.new()
var _strain := SfxLoop.new()
var _edge: ShaderMaterial          ## overlay on whoever hangs
var _lit: Array[MeshInstance3D] = []
var _light := 0.0
var _creak := 0.0
var _whoosh := 0.0
var _peak := 0.0
var _drag := Vector3.ZERO

func _ready() -> void:
	name = "LashFeel"
	for row: Array in [[_hum, &"lash_hold_loop"], [_rush, &"ambience/amb_wind_detail"], [_strain, &"hook_strain_loop"]]:
		add_child(row[0])
		row[0].setup(row[1])
	lash.gripped.connect(_on_grip)
	lash.let_go.connect(_on_let_go)
	_edge = edge()
	set_process(false)

static func edge() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/player/held_edge.gdshader")
	mat.set_shader_parameter(&"tint", TINT)
	return mat

## Everything drawn on the caught one. His own materials stay as they are.
func _shine(on: Node3D) -> void:
	_dark()
	var meshes: Array = []
	if on is Rifleman:
		meshes = [(on as Rifleman)._mesh] + (on as Rifleman)._gear_meshes
	else:
		meshes = on.find_children("*", "MeshInstance3D", true, false)
	for mi: Variant in meshes:
		if is_instance_valid(mi) and mi is MeshInstance3D and (mi as MeshInstance3D).material_overlay == null:
			(mi as MeshInstance3D).material_overlay = _edge
			_lit.append(mi)

func _dark() -> void:
	for mi: Variant in _lit:
		if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay == _edge:
			(mi as MeshInstance3D).material_overlay = null
	_lit.clear()

func _on_grip(with: LashGrip) -> void:
	grip = with
	grip.slammed.connect(_on_slam)
	grip.struck.connect(_on_strike)
	_whoosh = 0.0
	_peak = 0.0
	_shine(grip.n)
	rig.impact(Vector3(0.45, 0.0, 0.0), 0.6, FREQ)
	rig.add_shake(0.08)
	Sfx.play_or(&"hook_lock", &"rope_creak", 0.05, -6.0)
	set_process(true)

func _on_let_go(target: Node3D, speed: float, freed: bool) -> void:
	if freed:
		Sfx.play_or(&"hook_escape", &"grapple_release", 0.04, -3.0)
		Sfx.play_or(&"rope_creak", &"grapple_attach", 0.05, -6.0)
		Sfx.play_at(target, Launch.point_of(target), &"lash_yank", &"grapple_release", 0.05, -7.0, 0.85)
		rig.add_shake(0.25)
		rig.impact(Vector3(0.9, 0.0, 0.5), 0.0, FREQ)
		HazardKit.fx(get_tree(), "dust", Launch.point_of(target), Vector3.UP, 0.5)
	elif speed > 8.0:
		var hard := clampf(speed / 26.0, 0.3, 1.0)
		rig.impact(Vector3(0.35, 0.0, 0.2) * hard, -0.8 * hard, FREQ)
		rig.add_shake(0.06)
		Sfx.play_or(&"hook_open", &"grapple_release", 0.05, -5.0)
		Sfx.play(&"sling_whip", 0.05, lerpf(-12.0, -4.0, hard))
	else:
		Sfx.play_or(&"hook_open", &"grapple_release", 0.05, -12.0)

func _on_slam(speed: float, at: Vector3, normal: Vector3) -> void:
	var hard := clampf((speed - 3.0) / 13.0, 0.0, 1.3)
	var near := 1.0 - smoothstep(6.0, 28.0, at.distance_to(rig.global_position)) * 0.6
	var ground := normal.y > 0.65
	rig.add_shake((0.4 if ground else 0.32) * hard * near)
	rig.impact(Vector3(-1.35 if ground else -0.5, 0.0, 0.0 if ground else 1.1) * hard * near, 0.0, FREQ)
	HazardKit.fx(get_tree(), "dust", at, normal, (1.5 if ground else 1.0) * hard)
	HazardKit.fx(get_tree(), "landing" if ground else "spark", at, normal, 0.8 * hard)
	var db := linear_to_db(clampf(hard, 0.15, 1.3))
	Sfx.play_at(player, at, &"hit_body", &"", 0.06, 4.0 + db, 0.85)
	Sfx.play_at(player, at, &"kick_impact", &"hit_body", 0.06, 4.0 + db, 0.8)
	Sfx.play_at(player, at, &"kick_body", &"hit_body", 0.05, (4.0 if ground else 0.0) + db, 0.85)

func _on_strike(victim: Node3D, speed: float) -> void:
	var hard := clampf((speed - 3.0) / 13.0, 0.0, 1.3)
	var at := Launch.point_of(victim)
	rig.add_shake(0.23 * hard)
	rig.impact(Vector3(-0.65, 0.0, 0.3) * hard, -0.8 * hard, FREQ)
	HazardKit.fx(get_tree(), "dust", at, at.direction_to(rig.global_position), 0.6)
	var db := linear_to_db(clampf(hard, 0.15, 1.3))
	Sfx.play_at(player, at, &"kick_impact", &"hit_body", 0.06, 4.0 + db, 0.95)
	Sfx.play_at(player, at, &"kick_body", &"hit_body", 0.05, -2.0 + db)

func _process(dt: float) -> void:
	if grip == null or lash.grip_now() != grip:
		grip = null
		_drag = Vector3.ZERO
		lash.haul = Vector3.ZERO
		_hum.set_state(false)
		_rush.set_state(false)
		_strain.set_state(false)
		_light = move_toward(_light, 0.0, dt / 0.18)
		_edge.set_shader_parameter(&"amount", _light)
		if _light <= 0.0:
			_dark()
			set_process(false)
		return
	var fast := grip.speed
	var rush := clampf((fast - WHOOSH_FROM) / 25.0, 0.0, 1.0)
	var fear := grip.strain()
	_hum.set_state(true, 0.9 + rush * 0.2 + fear * 0.45, lerpf(-20.0, -9.0, maxf(rush * 0.6, fear)))
	_strain.set_state(fear > 0.0, 0.9 + 0.35 * fear, lerpf(-14.0, -3.0, fear))
	_light = move_toward(_light, 1.0, dt / 0.1)
	_edge.set_shader_parameter(&"amount", _light)
	_edge.set_shader_parameter(&"tint", TINT.lerp(ALARM, fear * (0.5 + 0.5 * sin(grip.age * lerpf(20.0, 42.0, fear)))))
	_rush.set_state(rush > 0.01, 0.78 + 0.55 * rush, -26.0 + 24.0 * sqrt(rush))
	# One whoosh per stroke, not a carpet of them.
	_whoosh -= dt
	_peak = maxf(_peak - dt * 40.0, 0.0)
	if fast > 9.0 and _whoosh <= 0.0 and fast > _peak + 3.0:
		_whoosh = WHOOSH_GAP
		_peak = fast
		Sfx.play_at(player, Launch.point_of(grip.n), &"enemy_fly_whoosh", &"kick_whoosh", 0.08, lerpf(-14.0, 0.0, rush), 0.78 + 0.55 * rush)
	_creak -= dt * (1.0 + fear * 4.0)
	if _creak <= 0.0 and (rush > 0.4 or fear > 0.0):
		_creak = 0.55
		Sfx.play_or(&"rope_creak", &"grapple_attach", 0.12, lerpf(-20.0, -8.0, maxf(rush * 0.6, fear)))
	# The view leans a little toward the way he moves.
	var way := rig.camera.global_basis.inverse() * Launch.body_velocity(grip.n) / 16.0
	var weight := clampf(grip._mass() / 80.0, 0.12, 1.5)
	# The fist goes along with him, is pulled toward him and trembles at the end.
	var tug := Vector3(clampf(way.x, -1.2, 1.2), clampf(way.y, -1.0, 1.0), -clampf(grip.pull.length() / 220.0, 0.0, 1.0)) * minf(weight, 1.2)
	if fear > 0.0:
		tug += Vector3(sin(grip.age * 61.0), cos(grip.age * 53.0), 0.0) * 0.12 * fear
	var ease_ := 1.0 - exp(-dt / 0.055)
	lash.haul = lash.haul.lerp(tug * float(GameSettings.get_value(&"motion_scale")), ease_)
	var goal := Vector3(clampf(way.y, -1.0, 1.0) * DRAG.x, 0.0, -clampf(way.x, -1.0, 1.0) * DRAG.z) * weight
	if fear > 0.0:
		goal += Vector3(sin(grip.age * 47.0), sin(grip.age * 39.0), sin(grip.age * 53.0)) * 0.1 * fear
	var next := _drag.lerp(goal, 1.0 - exp(-14.0 * dt))
	rig.impact(next * dt * TAU * FREQ / exp(1.0), 0.0, FREQ)
	_drag = next
