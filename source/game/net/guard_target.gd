extends Node3D
## A co-op guard as something kick, hook, magnet and hazards can grab. It has the same interface as a solo enemy (Launch
## contract: launch, suspend, is_launched, damageable, local_time), so the solo combat code runs unchanged on the host.
## On the guest it is a puppet: it follows the body stream, never moves or hurts anybody by itself, and only pretends to be
## launched for a moment so that the guest's own hook and boot can be shown at once.

signal launched(source: String)
signal hurt(info: Dictionary, lethal: bool)
signal stood_up

enum Mode { STAND, FLY, RISE, DEAD }
const HALF := 0.94                ## m from the soles to the middle of the body
const HISTORY := 32

## Host: ticks the current selection looks into the past (what the guest really saw). 0 = now.
static var rewind := 0

class Health extends Damageable:
	func take_damage(amount: float, info: Dictionary = {}) -> bool:
		var body := get_parent()
		if body.puppet or not body.fights.call():
			return false
		body.stamp(info)
		var before := health
		var dead := super.take_damage(amount, info)
		if health < before:
			body.hurt.emit(info, dead)
		return dead

class Flight extends RigidBody3D:
	var contacts: Array = []
	var before := Vector3.ZERO
	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		for i in state.get_contact_count():
			contacts.append([state.get_contact_collider_object(i), state.get_contact_local_normal(i), before])
		before = state.linear_velocity

var index := 0
var puppet := false
var cfg: Resource
var tuning: CombatTuning
var damageable: Health
var local_time: LocalTime
var flight: Flight
var target_radius := 0.45
var velocity := Vector3.ZERO
var launch_tags: Array = []
var mode := Mode.STAND
var age := 0.0
var actor := 0                    ## player slot that last touched this body
var fights := Callable()          ## () -> bool: the match runs
var acting := Callable()          ## () -> int: whose action is simulated right now
var others: Array = []            ## every guard target, for thrown bodies that hit someone
var floor_limit := -60.0
var seen_clock := 1.0             ## guest: slow motion factor from the stream
var seen_launched := false
var _touched_at := -100000
var _grounded := 0.0
var _floor := false
var _impact_at := -100
var _guess := 0.0
var _feet := Vector3.ZERO
var _from := Transform3D.IDENTITY
var _past := PackedVector3Array()

func _ready() -> void:
	tuning = load("res://game/data/default_combat.tres")
	damageable = Health.new()
	damageable.name = "Damageable"
	add_child(damageable)
	local_time = LocalTime.new()
	local_time.name = "LocalTime"
	add_child(local_time)
	flight = Flight.new()
	flight.name = "Flight"
	flight.top_level = true
	flight.collision_layer = 0
	flight.collision_mask = DummyRig.MASK_RAG & 1
	flight.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	flight.freeze = true
	flight.mass = 80.0
	flight.contact_monitor = true
	flight.max_contacts_reported = 6
	flight.continuous_cd = true
	flight.can_sleep = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = cfg.body_radius
	capsule.height = cfg.body_height
	shape.shape = capsule
	flight.add_child(shape)
	add_child(flight)
	var box := Hitbox.new()
	box.name = "Hitbox"
	box.damageable = damageable
	box.collision_layer = 0 if puppet else 2
	var copy := CollisionShape3D.new()
	copy.shape = capsule
	box.add_child(copy)
	flight.add_child(box)
	add_to_group(Launch.GROUP)
	place(global_position)

## Stand at `feet`. Also the reset for a new room.
func place(feet: Vector3) -> void:
	_feet = feet
	global_position = feet
	if flight != null and mode == Mode.STAND:
		flight.global_transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * HALF)

func reset(feet: Vector3, health: int, maximum: int) -> void:
	mode = Mode.STAND
	launch_tags = []
	_guess = 0.0
	_past.clear()
	seen_launched = false
	seen_clock = 1.0
	_freeze()
	local_time.clear_all()
	local_time.scale = 1.0
	damageable.max_health = maximum
	set_health(health)
	place(feet)
	flight.reset_physics_interpolation()

func set_health(value: int) -> void:
	damageable.health = value
	damageable.alive = value > 0
	if value <= 0 and mode != Mode.DEAD:
		mode = Mode.DEAD
		age = 0.0

# --- Launch contract ------------------------------------------------------------------------------

func can_be_targeted() -> bool:
	return damageable.alive

func is_launched() -> bool:
	if puppet:
		return seen_launched or _guess > 0.0
	return mode == Mode.FLY or (mode == Mode.DEAD and not flight.freeze)

func is_suspended() -> bool:
	return is_launched() and local_time.has_effect(&"suspend")

func aim_point() -> Vector3:
	if rewind > 0 and _past.size() > 0:
		return _past[maxi(0, _past.size() - 1 - rewind)]
	return flight.global_position

func flight_body() -> RigidBody3D:
	return flight

func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if puppet:
		_guess = cfg.predict_time
		return
	if not damageable.alive and mode != Mode.DEAD:
		return
	touch(info)
	launch_tags = Launch.merge_tags(launch_tags, info.get("tags", []))
	if mode != Mode.DEAD:
		mode = Mode.FLY
		age = 0.0
	_grounded = 0.0
	flight.collision_layer = DummyRig.LAYER_RAG
	flight.freeze = false
	flight.set_meta(&"lt_prev", local_time.scale)
	flight.linear_velocity = vel * local_time.scale
	flight.angular_velocity = Vector3.UP.cross(vel).normalized() * 3.5 * local_time.scale
	flight.contacts.clear()
	local_time.clear(&"suspend")
	launched.emit(str(info.get("source", "")))

func suspend(duration: float) -> void:
	if puppet or mode != Mode.FLY:
		return
	local_time.push(&"suspend", tuning.lash_hold_scale, duration)
	flight.linear_velocity += Launch.hold_impulse(flight.linear_velocity, local_time.scale, tuning)
	_grounded = 0.0

## The body of somebody killed while standing falls over instead of vanishing.
func drop(vel: Vector3) -> void:
	launch(vel, {"tags": launch_tags, "source": "drop"})

func touch(info: Dictionary) -> void:
	if str(info.get("source", "")) == "domino":
		actor = int(info["actor"])
	elif acting.is_valid():
		actor = acting.call()
	_touched_at = Engine.get_physics_frames()

## Tags of the flight and the player who caused it. Runs before anybody hears about the hit.
func stamp(info: Dictionary) -> void:
	info["tags"] = Launch.merge_tags(info.get("tags", []), launch_tags)
	if str(info.get("source", "")) in ["kick", "slide_kick", "lash"]:
		touch(info)
	elif not info.has("net_actor") and Engine.get_physics_frames() - _touched_at < cfg.credit_time * Engine.physics_ticks_per_second:
		info["net_actor"] = actor
	if not info.has("net_actor"):
		info["net_actor"] = acting.call() if acting.is_valid() else 0

# --- host simulation ------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if puppet:
		_guess = maxf(0.0, _guess - dt)
		if seen_launched:
			local_time.scale = seen_clock
		return
	match mode:
		Mode.STAND: place(_feet)
		Mode.RISE: _rise(dt)
		_:
			if not flight.freeze:
				_fly(dt)
			elif mode == Mode.DEAD:
				age += dt
	_past.append(flight.global_position)
	if _past.size() > HISTORY:
		_past.remove_at(0)

func _fly(dt: float) -> void:
	var alive := damageable.alive
	var held := alive and local_time.has_effect(&"suspend")
	local_time.sync_body(flight, tuning.ragdoll_gravity * (0.12 if held else 1.0), 0.0 if held else 0.05, 1.0 if held else 0.3)
	var hits := flight.contacts.duplicate()
	flight.contacts.clear()
	_floor = false
	for c: Array in hits:
		_contact(c)
	age += dt if mode == Mode.DEAD else dt * local_time.scale
	if flight.global_position.y < floor_limit:
		if damageable.alive:
			damageable.take_damage(damageable.max_health * 10.0, {"source": "fall", "environment": "fall", "point": flight.global_position, "tags": ["environment:fall"]})
		_freeze()
		return
	if mode != Mode.FLY:
		return
	_strike_others()
	if local_time.has_effect(&"line") or held:
		_grounded = 0.0
		age = minf(age, 1.0)
	elif _floor and flight.linear_velocity.length() < 3.0 * maxf(local_time.scale, 0.2):
		_grounded += dt
	else:
		_grounded = maxf(0.0, _grounded - dt * 0.5)
	if _grounded >= tuning.recover_delay or age >= tuning.launch_timeout:
		_begin_rise()

func _contact(c: Array) -> void:
	var other := c[0] as Node
	if not is_instance_valid(other) or mode == Mode.DEAD:
		return
	var n: Vector3 = c[1]
	var speed: float = absf((c[2] as Vector3).dot(n)) / maxf(local_time.scale, 0.05)
	var dir := (c[2] as Vector3).normalized()
	if other.is_in_group(&"hazard"):
		HazardKit.kill(self, str(other.get("hazard_type")), flight.global_position, dir, [], other.get_instance_id())
		return
	if absf(n.y) > 0.65:
		_floor = true
		return
	var now := Engine.get_physics_frames()
	if speed < tuning.impact_min_speed or now - _impact_at < 20:
		return
	_impact_at = now
	if other.has_method("on_impact"):
		other.call("on_impact", speed, {"tags": launch_tags, "dir": dir, "point": flight.global_position})
	damageable.take_damage((speed - tuning.impact_min_speed) * tuning.impact_damage_per_mps + 1.0,
		{"source": "impact", "environment": "wall", "dir": dir, "point": flight.global_position, "tags": ["environment:wall"]})

## A thrown body knocks over whoever it meets (CombatRules.throw_hits), same numbers as Launch.try_domino.
func _strike_others() -> void:
	if not Launch.can_chain(launch_tags):
		return
	var v := Launch.body_velocity(self)
	if v.length() < tuning.impact_min_speed:
		return
	for o: Node3D in others:
		if o == self or not o.damageable.alive or o.mode != Mode.STAND or o.aim_point().distance_to(flight.global_position) > 0.95:
			continue
		if (o.aim_point() - flight.global_position).dot(v) <= 0.0:
			continue
		var passed := Launch.merge_tags(launch_tags, ["dummy_collision"])
		launch_tags.append("domino_sent")
		var transfer := minf(v.length(), tuning.kick_speed)
		var info := {"source": "domino", "actor": actor, "net_actor": actor, "point": o.aim_point(), "dir": v.normalized(), "tags": passed}
		o.launch(v.normalized() * transfer * tuning.chain_launch_factor + Vector3.UP * Launch.response.secondary_lift, info)
		o.damageable.take_damage(maxf(0.0, transfer - tuning.impact_min_speed) * tuning.impact_damage_per_mps * Launch.response.secondary_damage, info)
		return

func _begin_rise() -> void:
	var from := flight.global_position
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.4, from + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	_feet = hit["position"] if not hit.is_empty() else from + Vector3.DOWN * HALF
	_from = flight.global_transform
	_freeze()
	mode = Mode.RISE
	age = 0.0

func _rise(dt: float) -> void:
	age += dt
	var k := smoothstep(0.0, 1.0, minf(1.0, age / cfg.rise_time))
	flight.global_transform = _from.interpolate_with(Transform3D(Basis.IDENTITY, _feet + Vector3.UP * HALF), k)
	if age >= cfg.rise_time:
		mode = Mode.STAND
		launch_tags = []
		local_time.clear_all()
		place(_feet)
		stood_up.emit()

func _freeze() -> void:
	flight.linear_velocity = Vector3.ZERO
	flight.angular_velocity = Vector3.ZERO
	flight.freeze = true
	flight.collision_layer = 0

## Something for the stream: flying, getting up or a fresh corpse.
func is_moving() -> bool:
	return mode == Mode.FLY or mode == Mode.RISE or (mode == Mode.DEAD and age < cfg.corpse_time)

func feet() -> Vector3:
	return flight.global_position + Vector3.DOWN * HALF
