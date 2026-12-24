extends Node3D
## Ground pulse anchored to the start of the windup. Only the advancing edge
## hits, once. Jumping over it or breaking line of sight avoids the hit.
## For two: the host starts it, both PCs show it, and each PC decides for its own player whether he jumped in time.
const Rules := preload("res://game/modes/survival_rules.gd")

signal began(at: Vector3)      ## the warning starts here
signal ended()
signal caught(dir: Vector3)   ## guest: the edge reached his player, the host takes the health

var boss: Rifleman
var player: Node3D            ## who is judged here: the player of this PC
var follows := false          ## guest: starts only when the host says so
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

func _clear_path(who: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.4,
		who.global_position + Vector3.UP * 0.4, 1)
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _finish() -> void:
	if _casting:
		if not follows:
			boss.ai_enabled = true
		ended.emit()
	_casting = false
	warning = false
	visible = false
	_cooldown = Rules.TUNE.shock_cooldown

func cast(at: Vector3) -> void:
	global_position = at
	reset_physics_interpolation()
	_time = 0.0
	_casting = true
	_crossed = false
	if not follows:
		boss.ai_enabled = false
	visible = true
	_boundary.scale = Vector3.ONE * Rules.TUNE.shock_radius
	Sfx.survival_cue(boss, global_position, &"shock_warning")
	began.emit(at)

func stop() -> void:
	if _casting:
		_finish()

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
		if follows or _cooldown > 0.0 or not boss.ai_enabled or boss._melee_t > 0 or not boss.is_on_floor():
			return
		var prey := NetShare.nearest(get_tree(), boss.global_position)
		if prey == null or boss.global_position.distance_to(prey.global_position) > cfg.shock_radius:
			return
		global_position = boss.global_position + Vector3.UP * 0.055
		if not _clear_path(prey):
			return
		cast(global_position)
	var previous := _time
	_time += step
	warning = _time < cfg.shock_windup
	if warning:
		_pulse.scale = Vector3.ONE * lerpf(cfg.shock_radius, 0.15, _time / cfg.shock_windup)
		_pose()
		return
	if previous < cfg.shock_windup:
		Sfx.survival_cue(boss, global_position, &"shock_blast")
	var travel := _time - cfg.shock_windup
	var radius := cfg.shock_radius * clampf(travel / cfg.shock_travel, 0.0, 1.0)
	_pulse.scale = Vector3.ONE * maxf(0.1, radius)
	_pose()
	var offset := player.global_position - global_position
	if previous < cfg.shock_windup + cfg.shock_travel and not _crossed and Vector2(offset.x, offset.z).length() <= radius:
		_crossed = true
		if absf(offset.y) <= cfg.shock_height and _clear_path(player) and not NetShare.down(player):
			if follows:
				caught.emit(offset.normalized())
			else:
				hurt(player, offset.normalized())
	if travel >= cfg.shock_travel:
		visible = false
	if travel >= cfg.shock_travel + cfg.shock_recovery:
		_finish()

func hurt(who: Node3D, dir: Vector3) -> void:
	who.health.damageable.take_damage(Rules.TUNE.shock_damage, {"source": "enemy", "shooter": boss,
		"enemy": boss.config.display_name, "point": who.global_position, "dir": dir})

## The keyed slam: both fists come down exactly when the wave starts.
func _pose() -> void:
	(boss.anim as InfectedAnim).slam(_time, Rules.TUNE.shock_windup)
