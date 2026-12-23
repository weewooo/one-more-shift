class_name ShopWindowHazard
extends TrapHazard
## Taped-up shop window (environment:shop_window), 3 x 0.5 m, dangerous from both sides. A launched body goes through it and
## dies in the shards, enemies right behind it get cut. Shots, a kick or a blast break it for free. After `cooldown` the
## roller shutter comes down, a new pane stands behind it and the shutter lifts.

const PANE := Vector3(2.6, 2.14, 0.1)
const MID := Vector3(0, 1.5, 0)
const MIN_SPEED := 3.5
var _pane_shape: CollisionShape3D
var _pane: Node3D
var _tape: Node3D
var _shards: Node3D
var _shutter: Node3D
var _closed := 0.0
var _closing := false

func _init() -> void:
	hazard_type = "shop_window"
	label = "GLASS"
	omni = true
	cooldown = 14.0
	kill_zone_size = Vector3(2.6, 2.3, 1.9)
	kill_zone_offset = MID

func throw_point(origin: Vector3) -> Vector3:
	var p := to_local(origin)
	return to_global(Vector3(clampf(p.x, -0.9, 0.9), 1.4, signf(p.z) * 0.1))

func _build() -> void:
	super._build()
	add_to_group(&"hanging_fixtures")   # Explosion.detonate calls blast()
	_pane = piece("Pane")
	_tape = piece("Tape")
	_shards = piece("Shards")
	_shutter = piece("Shutter")
	for n: Node3D in [_pane, _shards]:
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_shape(Vector3(2.8, 0.42, 0.34), Vector3(0, 0.21, 0))
	add_box_shape(Vector3(3.0, 0.35, 0.46), Vector3(0, 2.75, 0))
	for s in [-1, 1]:
		add_box_shape(Vector3(0.2, 2.75, 0.36), Vector3(s * 1.41, 1.375, 0))
	_pane_shape = add_box_shape(PANE, MID)
	_show(true)

func _show(whole: bool) -> void:
	if _pane:
		_pane.visible = whole
		_tape.visible = whole
		_shards.visible = not whole
	_pane_shape.set_deferred(&"disabled", not whole)

func _may_kill(target: Node) -> bool:
	var v := global_basis.inverse() * Launch.lash_velocity(target)
	var p := to_local(Launch.point_of(target as Node3D))
	return absf(v.z) >= MIN_SPEED and v.z * p.z < 0.6

func _on_kill(target: Node, info: Dictionary) -> void:
	var v := Launch.lash_velocity(target)
	shatter(v.normalized())
	HazardKit.machine_gore(target, info, "spikes")
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.85

func shatter(dir: Vector3) -> void:
	enter(Phase.COOLDOWN)
	_show(false)
	_closing = false
	var pool := GlassShards.get_pool(get_tree())
	if pool != null:
		pool.burst(to_global(MID), global_basis.x * 1.25, global_basis.y * 1.0, dir, 30)
	HazardKit.fx(get_tree(), "glass", to_global(MID), dir, 1.6)
	Sfx.play_at(self, to_global(MID), &"glass_break", &"hit_body", 0.06, 4.0)
	HazardKit.noise(get_tree(), to_global(MID), 22.0)
	for v in victims_near(to_global(MID), 1.9):
		if not Launch.is_launched(v):
			HazardKit.damageable_of(v).take_damage(12.0, {"source": "glass", "point": Launch.point_of(v), "dir": dir,
					"impulse": 0.0, "tags": ["environment:glass"]})

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if amount <= 0.0 or not is_armed() or net_locked():
		return false
	var p := (to_local(info.get("point", to_global(MID))) - MID).abs()
	if p.x > PANE.x * 0.5 or p.y > PANE.y * 0.5:
		return false
	shatter(info.get("dir", global_basis.z))
	return false

func blast(origin: Vector3) -> void:
	if is_armed() and not net_locked() and origin.distance_to(to_global(MID)) < 6.0:
		shatter((to_global(MID) - origin).normalized())

func _tick(dt: float) -> void:
	if phase == Phase.READY:
		if Input.is_action_just_pressed(&"kick") and not net_locked():
			_kicked()
	elif phase == Phase.COOLDOWN and phase_t >= cooldown - 2.4 and not _closing:
		if people_clear(MID, PANE):
			_closing = true
			_pane_shape.set_deferred(&"disabled", false)
			HazardKit.sfx(self, to_global(MID), "hazard_door_rip", -12.0)
		else:
			phase_t = cooldown - 2.4
	var down := _closing and phase == Phase.COOLDOWN and phase_t < cooldown - 0.9
	_closed = move_toward(_closed, float(down), dt / 0.8)
	if _closing and _closed >= 1.0 and _pane and not _pane.visible:
		_show(true)

func _kicked() -> void:
	var player := Launch.find_player(get_tree()) as Node3D
	var cam := get_viewport().get_camera_3d()
	if player == null or cam == null:
		return
	var p := to_local(player.global_position + Vector3.UP)
	var look := -cam.global_basis.z
	if absf(p.z) < 2.3 and absf(p.x) < 1.6 and absf(p.y - 1.2) < 1.2 and look.dot(global_basis.z) * p.z < -0.3 * absf(p.z):
		shatter(look)

func _animate(_dt: float) -> void:
	if _shutter:
		_shutter.visible = _closed > 0.01
		_shutter.scale.y = maxf(0.02, _closed)
