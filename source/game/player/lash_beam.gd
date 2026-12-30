class_name LashBeam
extends RopeVisual
## The same physical hook stays on the moving target, then retracts to the wrist.
## Presentation timeline: wind-up (slack pull-back) -> cast to target -> crack (ripple + puff + shake) -> retract.
var camera: Camera3D
var target: Node3D
var end_point := Vector3.ZERO
var _returning := false
var _progress := 0.0
var _age := 0.0
var _cracked := false
var _bow := Vector3.ZERO
var _cast := -1.0   ## visible hook flight time, fixed on the first frame from the distance
var grip: LashGrip  ## set while the target is held: the rope is taut, trembles with the load and before he tears himself free

func finish() -> void:
	_returning = true

func _ready() -> void:
	super._ready()
	tapered = true

func _contact(hand: Vector3) -> Vector3:
	var center := Launch.point_of(target)
	if target is RigidBody3D:
		var ray := PhysicsRayQueryParameters3D.create(hand, center, WORLD_MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider") == target:
			return hit.position
	return center + center.direction_to(hand) * 0.14

func _process(dt: float) -> void:
	if not is_instance_valid(camera):
		queue_free()
		return
	_age += dt
	var hand := start_point(camera)
	if is_instance_valid(target) and not _returning:
		end_point = _contact(hand)
	if _returning:
		_progress += dt / 0.18
		if _progress >= 1.0:
			queue_free()
			return
	if _cast < 0.0:
		_cast = LashMotion.cast_time(hand.distance_to(end_point))
	var cast := LashMotion.cast_progress(_age, _cast)
	var landed := LashMotion.arrived(_age, _cast)
	var tip := end_point.lerp(hand, _progress * _progress)
	var span := hand.distance_to(tip)
	# tension curve: the rope trails loose behind the flying hook, snaps taut on the latch, sags again while reeling in
	var slack := 0.035
	if not landed:
		tip = LashMotion.cast_tip(hand, tip, cast)
		slack = LashMotion.TRAIL_SLACK * span * (1.0 - 0.6 * clampf(cast, 0.0, 1.0)) + 0.035
	elif _returning:
		slack = LashMotion.TRAIL_SLACK * span * minf(_progress * 3.0, 1.0) + 0.035
	var face := (hand - tip).normalized()
	var since := _age - (LashMotion.WIND_UP + _cast)
	wave_age = maxf(since, 0.0)
	wave_amp = LashMotion.wave_amp(since, hand.distance_to(tip), _fx_strength()) if landed and not _returning else 0.0
	if landed and not _cracked and not _returning:
		_cracked = true
		_live = false  # Remove cast slack on contact. The ripple carries the remaining movement.
		_crack(tip, face)
	if grip != null and landed and not _returning:
		var fear := grip.strain()
		slack = 0.0
		_live = false        # a straight line every frame, no strand that whips behind him
		wave_age = _age
		wave_amp = maxf(wave_amp, LashMotion.tremble(grip.speed, fear))
	show_rope(hand, tip, slack, face, not _returning and landed)
	if grip != null and landed and not _returning:
		_draw_taut(hand, _pts[SEGMENTS], grip)

## The rope under load: straight, bowed a little against the way he flies, stretched thin by the pull, humming.
func _draw_taut(a: Vector3, b: Vector3, held: LashGrip) -> void:
	var v := Launch.body_velocity(held.n)
	var span := a.distance_to(b)
	_bow = _bow.lerp((-v * 0.011 * clampf(span / 6.0, 0.4, 1.4)).limit_length(0.32), 1.0 - exp(-16.0 * get_process_delta_time()))
	var thin := lerpf(1.35, 0.8, clampf(held.pull.length() / 220.0, 0.0, 1.0))
	if _draw.size() != _pts.size():
		_draw.resize(_pts.size())
	for i in _pts.size():
		var f := float(i) / SEGMENTS
		_pts[i] = a.lerp(b, f) + _bow * sin(PI * f)
	LashMotion.apply_wave(_pts, _draw, wave_age, wave_amp)
	for i in SEGMENTS:
		_place(_segs[i], _draw[i], _draw[i + 1], LashMotion.taper((float(i) + 0.5) / SEGMENTS) * thin)

func _fx_strength() -> float:
	var s: Variant = _setting(&"motion_scale")
	return clampf(float(s) if s != null else 1.0, 0.0, 1.0)

func _setting(key: StringName) -> Variant:
	var gs := get_node_or_null("/root/GameSettings")
	return gs.get_value(key) if gs else null

## Impact beat: dust/spark puff, crack layer, tiny camera kick. All optional, all scaled by settings.
func _crack(pos: Vector3, normal: Vector3) -> void:
	if target == null:
		return
	var fx := get_node_or_null("/root/FxDirector")
	var scale_q := 1.0
	if fx and not fx.visuals:
		scale_q = 0.0
	elif fx and fx.get("quality") != null:
		scale_q = float(fx.quality.particle_scale)
	LashImpactPuff.spawn(get_tree().current_scene, pos, normal, scale_q)
	if Sfx.exists(&"lash_yank"):
		Sfx.play(&"lash_yank", 0.05, -3.0)
	var rig := camera.get_parent()
	if rig and rig.has_method("add_shake"):
		rig.add_shake(0.12 * _fx_strength())
