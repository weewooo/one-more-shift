class_name WallFan
extends EnvHazard
## Industrial exhaust fan (environment:fan), blade disc radius 1.05 m, axis +Z (blades face +Z), frame 2.5 x 2.5 m.
## Origin = fan centre: mount it in a wall opening with the frame flush to the wall. Running blades pull launched bodies
## and loose props in (suction cone in front), shred whoever reaches the disc and throw the remains back out.
## A prop hitting the disc (lashed barrel, crate) is batted back out with sparks; barrels then go off by their own rules.

const MODEL := "res://assets/models/hazards/wall_fan.glb"
const R := 1.05

@export var running := true
@export var spin_speed := 7.0             ## revolutions per second at full speed
@export var suction_range := 6.0          ## m in front of the disc
@export var suction_accel := 14.0         ## m/s^2 toward the hub on launched bodies / props in range
@export var throw_speed := 9.0            ## m/s the shredded body is thrown back out

var blades: Node3D
var _spin := 0.0          ## current rev/s
var _stall := 0.0
var _loop: AudioStreamPlayer3D
var _suck: Area3D

func _init() -> void:
	hazard_type = "fan"
	kill_zone_size = Vector3(2.1, 2.1, 0.6)
	kill_zone_offset = Vector3(0, 0, 0.1)
	feedback_radius = 2.2

func accepts_throw(origin: Vector3) -> bool:
	return super.accepts_throw(origin) and running and _spin >= spin_speed * 0.3

func _build() -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R
	cyl.height = 0.35
	cs.shape = cyl
	cs.rotation.x = PI * 0.5
	cs.position.z = 0.0
	add_child(cs)
	for s in [-1, 1]:   # frame bars (solid wall around the disc)
		add_box_shape(Vector3(2.5, 0.16, 0.2), Vector3(0, s * 1.18, -0.05))
		add_box_shape(Vector3(0.16, 2.5, 0.2), Vector3(s * 1.18, 0, -0.05))
	var model := instance_model(MODEL)
	if model:
		HazardMats.apply(model)
		blades = model.find_child("Blades", true, false) as Node3D
	_spin = spin_speed if running else 0.0
	_loop = HazardKit.loop_player(self, "hazard_fan_loop", -8.0, 5.0)
	_suck = Area3D.new()
	_suck.name = "Suction"
	_suck.collision_layer = 0
	_suck.collision_mask = 1 | 2 | 8
	_suck.monitorable = false
	var sc := CollisionShape3D.new()
	var sb := BoxShape3D.new()
	sb.size = Vector3(2.6, 2.6, suction_range)
	sc.shape = sb
	sc.position.z = suction_range * 0.5 + 0.1
	_suck.add_child(sc)
	add_child(_suck)

func _active_changed(v: bool) -> void:
	running = v
	if _loop:
		_loop.stream_paused = not v

func _process(dt: float) -> void:
	_stall = maxf(0.0, _stall - dt)
	var want := spin_speed if (running and active) else 0.0
	if _stall > 0.0:
		want *= 0.25
	_spin = move_toward(_spin, want, dt * (spin_speed * 2.0 if want > _spin else spin_speed * 0.6))
	if blades:
		blades.rotate_object_local(Vector3.FORWARD, TAU * _spin * dt)
	if _loop:
		_loop.pitch_scale = clampf(0.4 + 0.6 * _spin / maxf(spin_speed, 0.1), 0.4, 1.2)

func _physics_process(dt: float) -> void:
	if not active or _spin < spin_speed * 0.3:
		return
	super._physics_process(dt)
	_pull(dt)

## Suction: launched ragdoll parts and launched props in front drift toward the hub.
func _pull(dt: float) -> void:
	if _suck == null:
		return
	var hub := global_position
	var seen := {}
	for a in _suck.get_overlapping_areas():
		var t := HazardKit.owner_of(a)
		if t == null or seen.has(t) or not Launch.is_launched(t):
			continue
		seen[t] = true
		var dv := (hub - (a as Node3D).global_position).normalized() * suction_accel * dt
		HazardKit.push(t, dv)
	for b in _suck.get_overlapping_bodies():
		if b is LashableProp and (b as LashableProp).is_launched():
			var p := b as RigidBody3D
			var s := maxf((b as LashableProp).local_time.scale, 0.05)
			p.linear_velocity += (hub - p.global_position).normalized() * suction_accel * dt * s

## Props reaching the disc are batted back out (LashableProp calls on_impact on what it hits).
func on_impact(speed: float, _info: Dictionary) -> void:
	if not active or _spin < spin_speed * 0.3:
		return
	_stall = 0.3
	HazardKit.sfx(self, global_position, "hazard_fan_chop", -3.0)
	HazardKit.fx(get_tree(), "spark", global_position + global_basis.z * 0.3, global_basis.z, 1.0)
	for b in _suck.get_overlapping_bodies() if _suck else []:
		if b is LashableProp and b.global_position.distance_to(global_position) < R + 0.8:
			var p := b as LashableProp
			p.linear_velocity = (global_basis.z * maxf(speed * 0.6, 6.0) + Vector3(randf_range(-2, 2), 2.0, 0)) * p.local_time.scale

func _on_kill(target: Node, info: Dictionary) -> void:
	var p: Vector3 = info.get("point", global_position)
	_stall = 0.45
	HazardKit.sfx(self, p, "hazard_fan_chop", 2.0)
	HazardKit.fx(get_tree(), "spark", global_position + global_basis.z * 0.2, global_basis.z, 1.2)
	HazardKit.fx(get_tree(), "debris", p, global_basis.z, 0.5)
	var out := global_basis.z * throw_speed + Vector3(randf_range(-3, 3), randf_range(1, 4), 0)
	for b in HazardKit.bodies_of(target):
		b.linear_velocity = Vector3.ZERO
	HazardKit.push(target, out, 14.0)
	HazardKit.noise(get_tree(), p, 16.0)
