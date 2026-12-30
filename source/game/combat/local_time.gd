class_name LocalTime
extends Node
## Per-entity time factor (never Engine.time_scale). Effects stack by MIN: scale = lowest active effect, 1.0 when none.
## `scale` eases toward the target over `ease_time` (~0.1 s) so slow-mo starts/ends smoothly. Owners multiply their delta,
## velocities and animation speed by `scale`; rigid bodies go through `sync_body` (velocity rescale + gravity/damp scaling).
## Real (unscaled) time drives expiry, so a 1.2 s hold lasts 1.2 real seconds.

@export var ease_time := 0.1
var scale := 1.0
var _fx := {}   ## id -> {"scale": float, "left": float}   (left < 0 = until cleared)

## Add or refresh an effect. duration <= 0 means "until clear(id)".
func push(id: StringName, s: float, duration := 0.0) -> void:
	_fx[id] = {"scale": clampf(s, 0.02, 1.0), "left": duration if duration > 0.0 else -1.0}
	set_physics_process(true)

## Hit stop: this entity alone freezes at once (no easing in) for `duration` real seconds, then eases back out.
func hit_stop(s: float, duration: float) -> void:
	if duration <= 0.0:
		return
	push(&"hit_stop", s, maxf(duration, time_left(&"hit_stop")))
	scale = minf(scale, clampf(s, 0.02, 1.0))

func clear(id: StringName) -> void:
	_fx.erase(id)

func clear_all() -> void:
	_fx.clear()

func has_effect(id: StringName) -> bool:
	return _fx.has(id)

func is_slowed() -> bool:
	return target_scale() < 0.999

## Lowest active scale (what `scale` is easing toward).
func target_scale() -> float:
	var m := 1.0
	for k in _fx:
		m = minf(m, float(_fx[k]["scale"]))
	return m

## Seconds left of an effect (-1 = open ended, 0 = absent).
func time_left(id: StringName) -> float:
	return float(_fx[id]["left"]) if _fx.has(id) else 0.0

## Advance real time by `dt`: expire effects, ease `scale`.
func tick(dt: float) -> void:
	if _fx.is_empty() and scale == 1.0:
		return
	for k in _fx.keys():
		var e: Dictionary = _fx[k]
		if float(e["left"]) >= 0.0:
			e["left"] = float(e["left"]) - dt
			if float(e["left"]) <= 0.0:
				_fx.erase(k)
	scale = move_toward(scale, target_scale(), dt / maxf(ease_time, 0.001))

## A hall holds sixty loose things with a clock each. A clock without an effect stands still until the next push().
func _physics_process(dt: float) -> void:
	tick(dt)
	if _fx.is_empty() and scale == 1.0:
		set_physics_process(false)

## Scaled delta for an owner's own simulation.
func dt(real_dt: float) -> float:
	return real_dt * scale

## Keep a RigidBody3D consistent with this clock: on a scale change its velocities rescale (true motion is preserved),
## gravity follows scale^2 (a fall at scale s covers s^2 of the distance) and damping follows scale.
func sync_body(b: RigidBody3D, base_gravity := 1.0, base_lin_damp := 0.0, base_ang_damp := 0.0) -> void:
	var prev := float(b.get_meta(&"lt_prev", 1.0))
	if absf(scale - prev) > 0.0001:
		var r := scale / maxf(prev, 0.001)
		b.linear_velocity *= r
		b.angular_velocity *= r
		b.set_meta(&"lt_prev", scale)
	# Every write goes through to the physics server, so only real changes are written.
	if b.gravity_scale != base_gravity * scale * scale:
		b.gravity_scale = base_gravity * scale * scale
	if b.linear_damp != base_lin_damp * scale:
		b.linear_damp = base_lin_damp * scale
	if b.angular_damp != base_ang_damp * scale:
		b.angular_damp = base_ang_damp * scale
