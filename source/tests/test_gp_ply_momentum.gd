extends RefCounted
## Headless logic (GP-PLY): lash/kick momentum is kept through the per-target slow motion, pass detection, anti-abuse
## re-lash limit, gamepad aim assist tracking, camera flinch/death math.

const LookMath := preload("res://game/player/look_math.gd")
const MOCK_SRC := "extends Node3D\nvar launched := false\nfunc is_launched() -> bool:\n\treturn launched\n"

func _mock() -> Node3D:
	var s := GDScript.new()
	s.source_code = MOCK_SRC
	s.reload()
	var n := Node3D.new()
	n.set_script(s)
	return n

func run() -> Array:
	var f: Array = []
	var t: CombatTuning = load("res://game/data/default_combat.tres")
	# --- carry: direction of the yank kept, speed capped, lift added
	var yank := Vector3(0.0, -2.0, 50.0)
	var carry := Launch.carry_velocity(yank, t.lash_carry_speed, t.lash_carry_lift)
	var flat_in := Vector3(yank.x, 0, yank.z).normalized()
	var flat_out := Vector3(carry.x, 0, carry.z).normalized()
	if flat_in.dot(flat_out) < 0.999:
		f.append("carry must keep the yank direction (dot %.3f)" % flat_in.dot(flat_out))
	if absf(Vector3(carry.x, 0, carry.z).length() - t.lash_carry_speed) > 0.3:
		f.append("carry speed %.2f, want ~%.1f" % [Vector3(carry.x, 0, carry.z).length(), t.lash_carry_speed])
	if t.lash_carry_speed < 4.0:
		f.append("carry speed %.1f too low: the target would just drop" % t.lash_carry_speed)
	var imp := Launch.hold_impulse(yank, 1.0, t)
	if not (yank + imp).is_equal_approx(carry):
		f.append("hold_impulse must land on carry_velocity")
	# slow motion world velocity: impulse at scale s gives s * carry
	var imp_s := Launch.hold_impulse(yank * 0.2, 0.2, t)
	if not (yank * 0.2 + imp_s).is_equal_approx(carry * 0.2):
		f.append("hold_impulse at scale 0.2 must give the scaled carry")
	# --- momentum preserved after release: LocalTime rescale with no damping returns the true carry velocity
	var lt := LocalTime.new()
	var b := RigidBody3D.new()
	b.linear_velocity = carry
	lt.push(&"suspend", 0.2, t.lash_hold_time)
	var min_speed := INF
	var steps := int((t.lash_hold_time + 0.5) / 0.01)
	for i in steps:
		lt.tick(0.01)
		lt.sync_body(b, 1.0, 0.0, 0.0)
		min_speed = minf(min_speed, b.linear_velocity.length())
	if lt.scale < 0.999:
		f.append("slow motion must end after the hold (scale %.2f)" % lt.scale)
	if min_speed > carry.length() * 0.3:
		f.append("hold must actually slow the visible motion (min %.2f)" % min_speed)
	if not b.linear_velocity.is_equal_approx(carry):
		f.append("momentum lost after release: %s, want %s" % [b.linear_velocity, carry])
	b.free()
	lt.free()
	# --- longer slow-mo window than before (1.2 s) and kick keeps flying longer
	if t.lash_hold_time <= 1.2:
		f.append("lash hold %.2f must be longer than 1.2 s" % t.lash_hold_time)
	if t.kick_slow_time < 0.8 or t.kick_up < 0.25:
		f.append("kick flight shortened")
	# --- pass detection (a prop leaves the slow motion there, an enemy only calms down)
	var eye := Vector3(0, 1.6, 0)
	var fwd := Vector3(0, 0, -1)
	if Launch.passed_player(eye + fwd * 3.0, eye, fwd, t.lash_pass_margin):
		f.append("3 m in front is not passed")
	if not Launch.passed_player(eye + Vector3(1.2, 0, 0.3), eye, fwd, t.lash_pass_margin):
		f.append("beside/behind the player counts as passed")
	# --- anti-abuse: a target can be lashed lash_max_per_flight times, then only after it stood up
	var lash := Lash.new()
	lash.tuning = t
	var m := _mock()
	m.set("launched", true)
	lash._flights[m.get_instance_id()] = t.lash_max_per_flight
	if lash.can_lash(m):
		f.append("re-lash beyond lash_max_per_flight must be refused while flying")
	m.set("launched", false)
	if not lash.can_lash(m):
		f.append("a target back on its feet must be lashable again")
	m.set("launched", true)
	lash._flights[m.get_instance_id()] = t.lash_max_per_flight - 1
	if not lash.can_lash(m):
		f.append("one re-yank per flight must stay possible")
	m.free()
	lash.free()
	if t.lash_cooldown < 0.8:
		f.append("lash cooldown %.2f too short (anti-abuse)" % t.lash_cooldown)
	# --- gamepad aim assist: friction wider than mouse, tracking only while steering and capped
	if AimAssist.friction_scale(3.0, 1.0, true) >= 1.0 or AimAssist.friction_scale(3.0, 1.0, false) != 1.0:
		f.append("pad friction cone must be wider than the mouse cone")
	if AimAssist.track_rate(Vector2(1.0, 0.0), 1.0, false) != Vector2.ZERO:
		f.append("no rotation magnetism without stick input")
	var tr := AimAssist.track_rate(Vector2(0.4, 0.0), 1.0, true)
	if tr.x <= 0.0 or tr.x >= 0.4:
		f.append("tracking must follow part of the target motion (%.3f)" % tr.x)
	if AimAssist.track_rate(Vector2(50.0, 0.0), 1.0, true).length() > deg_to_rad(AimAssist.PAD_TRACK_MAX_DEG) + 0.0001:
		f.append("tracking must be capped")
	# --- stick response curve
	if LookMath.pad_response(Vector2(0.5, 0), 2.0).x > 0.26 or LookMath.pad_response(Vector2(1, 0), 2.0).x < 0.999:
		f.append("pad curve: half deflection must be fine aim, full = full speed")
	if LookMath.pad_response(Vector2.ZERO, 2.0) != Vector2.ZERO:
		f.append("pad curve at rest")
	# --- flinch toward the source side, death fall reaches the floor
	var h: HealthTuning = load("res://game/player/default_health.tres")
	var right := LookMath.flinch_for(25.0, Vector3(1, 0, 0), h)
	if right.y >= 0.0 or right.x <= 0.0:
		f.append("hit from the right must yaw right and kick up: %s" % right)
	if rad_to_deg(LookMath.flinch_for(500.0, Vector3(1, 0, 0), h).y) < -h.flinch_max_deg - 0.01:
		f.append("flinch must be capped")
	var src: Variant = LookMath.damage_source({"dir": Vector3(0, 0, -1)}, Vector3.ZERO)
	if not (src is Vector3) or (src as Vector3).z <= 0.0:
		f.append("damage source from dir")
	if LookMath.death_curve(h.death_cam_time, h.death_cam_time) != Vector2.ONE or LookMath.death_curve(0.0, 1.0) != Vector2.ZERO:
		f.append("death curve endpoints")
	if h.death_cam_time > 1.1:
		f.append("death fall must finish before the UI summary (1.1 s)")
	return f
