extends CharacterBody3D
## Arcade throw with a swept sphere. Flight and fuse use pausable physics time.
const Visual := preload("res://game/fx/grenade_visual.gd")
const FUSE := 1.55
const RADIUS := 0.105
const SPEED := 15.0
const GRAVITY := 17.0
const MAX_BOUNCES := 2
const BLAST_RADIUS := 5.5
const DAMAGE := 145.0
const SELF_DAMAGE := 32.0

signal finished()

## A mode may hand over its own numbers before the throw (GrenadeAbility.prepare).
var radius := BLAST_RADIUS
var damage := DAMAGE
var edge := 0.0
var push := 11.0
var on_blast := Callable()      ## (at) replaces the blast on solo enemies: co-op resolves it on the host
var remaining := FUSE
var bounces := 0
var _ended := false
var _resting := false
var _model: Node3D
var _tags: Array = []
var _surface_normal := Vector3.UP

func _init() -> void:
	top_level = true
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 1 | 8 | 16
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	var hull := CollisionShape3D.new()
	hull.shape = ball
	add_child(hull)

func release(player: CharacterBody3D, camera: Camera3D) -> void:
	add_collision_exception_with(player)
	_tags = Launch.merge_tags(Launch.player_tags(player), ["player_grenade"])
	global_position = camera.global_position
	var forward := -camera.global_basis.z
	var carry := player.velocity.limit_length(9.0) * 0.24
	velocity = forward * SPEED + Vector3.UP * 3.2 + carry
	# Sweep out from the eye. A player pressed against cover must not spawn through it.
	var hit := move_and_collide(camera.global_basis * Vector3(-0.15, -0.14, -0.58))
	reset_physics_interpolation()
	_model = Visual.attach(self)
	if hit != null:
		_rebound(hit)

## The same flight from a point and speed that came over the network.
func fly(at: Vector3, speed: Vector3) -> void:
	global_position = at
	velocity = speed
	reset_physics_interpolation()
	_model = Visual.attach(self)

func _physics_process(delta: float) -> void:
	if _ended:
		return
	var step := minf(remaining, delta)
	remaining = maxf(0.0, remaining - delta)
	if not _resting:
		velocity.y -= GRAVITY * step * 0.5
		var hit := move_and_collide(velocity * step)
		velocity.y -= GRAVITY * step * 0.5
		if hit != null:
			_rebound(hit)
	Visual.animate(_model, FUSE - remaining, remaining)
	if remaining <= 0.0:
		_detonate()

func _rebound(hit: KinematicCollision3D) -> void:
	var normal := hit.get_normal()
	_surface_normal = normal
	var approach := -velocity.dot(normal)
	var slide := velocity.slide(normal)
	if approach > 1.4 and bounces < MAX_BOUNCES:
		bounces += 1
		velocity = slide * 0.58 + normal * approach * (0.36 if bounces == 1 else 0.22)
		Visual.bounce(self, hit.get_position(), normal)
	else:
		_resting = normal.y > 0.65
		velocity = Vector3.ZERO if _resting else slide * 0.65

func _detonate() -> void:
	if _ended:
		return
	_ended = true
	set_physics_process(false)
	var pos := global_position
	var tuning := CombatTuning.new()
	tuning.explosion_radius = radius
	tuning.explosion_damage = damage
	tuning.explosion_edge = edge
	tuning.explosion_player_damage = SELF_DAMAGE
	tuning.explosion_launch_speed = push
	# Release the ability before a self-inflicted death can interrupt this same explosion.
	finished.emit()
	Visual.explode(get_tree().current_scene, pos, _surface_normal)
	if on_blast.is_valid():
		Sfx.play_at(self, pos, &"explosion", &"land", 0.08, 6.0)
		on_blast.call(pos)
	else:
		Explosion.detonate(self, pos, _tags, tuning, true)
	queue_free()

func cancel() -> void:
	if _ended:
		return
	_ended = true
	set_physics_process(false)
	hide()
	finished.emit()
	queue_free()
