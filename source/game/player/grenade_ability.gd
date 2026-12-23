extends Node
## One throw per press. The ability owns the projectile so a room reset can cancel
## the fuse without granting another charge. A fresh run builds a fresh player.
const ACTION := &"grenade"
const COOLDOWN := 12.0
const TICK := 0.1
const Projectile := preload("res://game/combat/player_grenade.gd")

signal thrown()
signal cooldown_tick(remaining: float, total: float)

var player: CharacterBody3D
var camera: Camera3D
var damageable: Damageable
var projectile: Projectile
var supply := Callable()        ## (take: bool) -> bool. Set by a mode that counts grenades: no recharge there
var prepare := Callable()       ## (projectile) sets the numbers of that mode
var throw_phase := -1.0
const THROW_TIME := 0.30
const RELEASE := 0.48
var cooldown_left := 0.0
var _tick_t := 0.0
var _announced := false

func is_ready() -> bool:
	return cooldown_left <= 0.0 and not is_instance_valid(projectile) and (not supply.is_valid() or supply.call(false))

func try_throw() -> bool:
	if not is_inside_tree() or not can_process() or get_tree().paused or not is_ready():
		return false
	if not is_instance_valid(player) or not is_instance_valid(camera) or damageable == null or not damageable.alive:
		return false
	projectile = Projectile.new()
	projectile.name = "ThrownGrenade"
	if prepare.is_valid():
		prepare.call(projectile)
	add_child(projectile)
	projectile.finished.connect(_on_finished, CONNECT_ONE_SHOT)
	# Keep the world body inert until the hand opens. The fuse begins at release.
	projectile.set_physics_process(false)
	projectile.global_position = camera.global_position
	throw_phase = 0.0
	if supply.is_valid():
		supply.call(true)
	else:
		cooldown_left = COOLDOWN
	_announced = true
	_tick_t = 0.0
	thrown.emit()
	_emit_cooldown()
	var events := get_node_or_null("/root/Events")
	if events != null:
		events.grenade_thrown.emit()
	return true

func _on_finished() -> void:
	projectile = null

func _physics_process(delta: float) -> void:
	tick(delta)
	if InputSource.cmd_of(player).pressed(InputCmd.B.GRENADE):
		try_throw()

func tick(delta: float) -> void:
	if throw_phase >= 0.0:
		var old := throw_phase
		throw_phase += delta / THROW_TIME
		if old < RELEASE and throw_phase >= RELEASE and is_instance_valid(projectile):
			projectile.release(player, camera)
			projectile.set_physics_process(true)
		if throw_phase >= 1.0:
			throw_phase = -1.0
	if not _announced:
		_announced = true
		_emit_cooldown()
	if cooldown_left <= 0.0:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	_tick_t += delta
	if cooldown_left <= 0.0 or _tick_t >= TICK:
		_tick_t = 0.0 if cooldown_left <= 0.0 else fmod(_tick_t, TICK)
		_emit_cooldown()

func _emit_cooldown() -> void:
	cooldown_tick.emit(cooldown_left, COOLDOWN)
	var events := get_node_or_null("/root/Events") if is_inside_tree() else null
	if events != null:
		events.grenade_cooldown.emit(cooldown_left, COOLDOWN)

func interrupt() -> void:
	throw_phase = -1.0
	if is_instance_valid(projectile):
		projectile.cancel()
	projectile = null

func reset() -> void:
	interrupt()
	cooldown_left = 0.0
	_tick_t = 0.0
	_announced = true
	_emit_cooldown()

func rebase(shift: Vector3) -> void:
	if is_instance_valid(projectile):
		projectile.global_position -= shift
		projectile.reset_physics_interpolation()
