extends Node3D
## Ground pulse anchored to the start of the windup. Only the advancing edge
## hits, once. Jumping over it or breaking line of sight avoids the hit.
const Rules := preload("res://game/modes/survival_rules.gd")
var boss: Rifleman
var player: Node3D
var warning := false
var _time := 0.0
var _cooldown := 0.0
var _casting := false
var _crossed := false
var _boundary: MeshInstance3D
var _pulse: MeshInstance3D

func setup(actor: Rifleman, target: Node3D) -> void:
	boss = actor
	player = target
	top_level = true
	_boundary = _ring(Color("ff8133"), 0.015)
	_pulse = _ring(Color("fff3ac"), 0.034)
	visible = false

func _ring(color: Color, width: float) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.outer_radius = 1.0
	mesh.inner_radius = 1.0 - width
	mesh.rings = 48
	mesh.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.45
	mesh.material = mat
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	return ring

func _clear_path() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.4,
		player.global_position + Vector3.UP * 0.4, 1)
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _finish() -> void:
	if _casting:
		boss.ai_enabled = true
	_casting = false
	warning = false
	visible = false
	_cooldown = Rules.TUNE.shock_cooldown

func _physics_process(dt: float) -> void:
	if not is_instance_valid(boss) or not is_instance_valid(player):
		queue_free()
		return
	if boss.is_dead() or not player.health.damageable.alive:
		_finish()
		queue_free()
		return
	var cfg := Rules.TUNE
	var step := dt * boss.local_time.scale
	_cooldown -= step
	if boss.mode != Rifleman.Mode.ALIVE:
		if _casting:
			_finish()
		return
	if not _casting:
		if _cooldown > 0.0 or not boss.ai_enabled or boss._melee_t > 0 or not boss.is_on_floor():
			return
		if boss.global_position.distance_to(player.global_position) > cfg.shock_radius:
			return
		global_position = boss.global_position + Vector3.UP * 0.055
		if not _clear_path():
			return
		reset_physics_interpolation()
		_time = 0.0
		_casting = true
		_crossed = false
		boss.ai_enabled = false
		visible = true
		_boundary.scale = Vector3.ONE * cfg.shock_radius
		Sfx.survival_cue(boss, global_position, &"shock_warning")
	var previous := _time
	_time += step
	warning = _time < cfg.shock_windup
	if warning:
		var progress := _time / cfg.shock_windup
		_pulse.scale = Vector3.ONE * lerpf(cfg.shock_radius, 0.15, progress)
		_pose(smoothstep(0.0, 0.64, progress), smoothstep(0.76, 1.0, progress))
		return
	if previous < cfg.shock_windup:
		Sfx.survival_cue(boss, global_position, &"shock_blast")
	var travel := _time - cfg.shock_windup
	var radius := cfg.shock_radius * clampf(travel / cfg.shock_travel, 0.0, 1.0)
	_pulse.scale = Vector3.ONE * maxf(0.1, radius)
	_pose(1.0 - smoothstep(0.0, cfg.shock_travel, travel), 1.0)
	var offset := player.global_position - global_position
	if previous < cfg.shock_windup + cfg.shock_travel and not _crossed and Vector2(offset.x, offset.z).length() <= radius:
		_crossed = true
		if absf(offset.y) <= cfg.shock_height and _clear_path():
			player.health.damageable.take_damage(cfg.shock_damage, {"source": "enemy", "shooter": boss,
				"enemy": boss.config.display_name, "point": player.global_position, "dir": offset.normalized()})
	if travel >= cfg.shock_travel:
		visible = false
	if travel >= cfg.shock_travel + cfg.shock_recovery:
		_finish()

## Solve both arms after locomotion, using the same joint constraints as the infected reach.
func _pose(weight: float, slam: float) -> void:
	var look := boss.look
	var axes := look._chest_axes()
	for arm: Vector3i in [look._trigger_arm, look._support_arm]:
		var shoulder := boss.skeleton.get_bone_global_pose(arm.x).origin
		var wrist := boss.skeleton.get_bone_global_pose(arm.z)
		var offset := Vector3(0.11 if arm == look._trigger_arm else -0.11, lerpf(0.59, -0.53, slam), -0.3)
		look._reach(arm, wrist.origin.lerp(shoulder + axes * offset, weight), wrist.basis.orthonormalized())
