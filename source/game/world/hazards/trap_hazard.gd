class_name TrapHazard
extends EnvHazard
## Shared machine for the open-world kill props (README row: docs/OPEN_WORLD.md "Environmental kills").
## Origin = floor centre of the footprint, local +Z = lethal face. READY -> (WARN) -> (ACTIVE) -> COOLDOWN -> READY.
## Lamps tell the state: slow amber pulse = armed, fast blink = about to go off, dark = resetting.
## A body already in the zone when the trap re-arms has to leave first, so one throw never earns a delayed second kill.
## All motion is computed in local space: a chunk may be shifted at any time.

signal phase_changed(phase: int)
const NET_CALLS: Array[StringName] = [&"net_hit"]

enum Phase { READY, WARN, ACTIVE, COOLDOWN }
const KINDS: Array[StringName] = [&"transformer", &"gas_tank", &"rebar", &"saw_bench", &"furnace_mouth", &"live_puddle",
	&"meat_hooks", &"forklift", &"chipper", &"shop_window", &"car_alarm"]
const MODEL := "res://assets/models/hazards/%s.glb"
const BLAST_DAMAGE := 185.0          ## kills a full-health rifleman within about 3 m
static var _blast: CombatTuning

@export var cooldown := 2.0

var phase := Phase.READY
var phase_t := 0.0
var model: Node3D
var emissive := {}
var label := "TRAP"
var omni := false                    ## throws are welcome from every side, not only from +Z
## Co-op: shot and kick triggers change the area, so they stay off online until the encounter owner replicates this
## trap (sets `replicated`, sends sync_state() from the host and calls apply_sync() on the guest).
var replicated := false
var _forced := false
var _blasting := false
var _blocked := {}
var _pulse := randf() * TAU

static func models() -> Array[String]:
	var out: Array[String] = []
	for kind in KINDS:
		out.append(MODEL % kind)
	out.append("res://assets/models/sw_vehicle/utility_van.glb")   # body of the car alarm
	return out

func _enter_tree() -> void:
	replicated = NetShare.online()
	NetProp.bind(self, [&"net_state"], func() -> void: pass)

## Phase and values at the moment of the change, for the guest.
var net_state := PackedFloat32Array():
	set(v):
		net_state = v
		if NetShare.guest() and not v.is_empty():
			apply_sync(v)

func net_hit(amount: float, packed: Dictionary, who: Node) -> void:
	if has_method(&"apply_hit"):
		call(&"apply_hit", amount, NetProp.unpack(packed, who))

func _build() -> void:
	feedback_radius = 1.0
	model = instance_model(MODEL % hazard_type)
	if model:
		emissive = HazardMats.apply(model)

func piece(part: String) -> Node3D:
	return model.find_child(part, true, false) as Node3D if model else null

# --- contract used by the kick guide and the throw magnet ---------------------------------------------------------

func throw_label() -> String:
	return label

func accepts_throw(origin: Vector3) -> bool:
	return is_armed() and (omni or to_local(origin).z > 0.0)

## Front: a point just inside the zone, sideways free. Omni: the side of the zone that faces the thrower.
func throw_point(origin: Vector3) -> Vector3:
	var half := kill_zone_size * 0.5
	var p := to_local(origin) - kill_zone_offset
	if omni:
		var q := Vector3(clampf(p.x, -half.x * 0.7, half.x * 0.7), 0.0, clampf(p.z, -half.z * 0.7, half.z * 0.7))
		return to_global(kill_zone_offset + q)
	return to_global(kill_zone_offset + Vector3(clampf(p.x, -half.x * 0.6, half.x * 0.6), 0.0, half.z * 0.5))

func _nearest_point(p: Vector3) -> Vector3:
	var half := kill_zone_size * 0.5
	return to_global(to_local(p).clamp(kill_zone_offset - half, kill_zone_offset + half))

# --- state ---------------------------------------------------------------------------------------------------------

func is_armed() -> bool:
	return active and phase == Phase.READY

func enter(p: int) -> void:
	phase = p as Phase
	phase_t = 0.0
	_membership()
	_entered(p)
	phase_changed.emit(p)
	if NetShare.online() and NetShare.host():
		(func() -> void: net_state = sync_state()).call_deferred()

## Override: visuals / colliders for a new phase.
func _entered(_p: int) -> void:
	pass

## Override: per physics tick work, any phase.
func _tick(_dt: float) -> void:
	pass

## Override: false delays the reset (somebody stands where a collider comes back).
func _can_reset() -> bool:
	return true

func _active_changed(v: bool) -> void:
	_blocked.clear()
	if not v and phase != Phase.READY:
		phase = Phase.READY
		_entered(Phase.READY)
	phase_t = 0.0
	_membership()

## Only an armed trap is a lethal surface (and something the AI keeps away from).
func _membership() -> void:
	if is_armed():
		add_to_group(&"hazard")
	elif is_in_group(&"hazard"):
		remove_from_group(&"hazard")

func _physics_process(dt: float) -> void:
	if not active:
		return
	phase_t += dt
	if phase == Phase.COOLDOWN and phase_t >= cooldown and _can_reset():
		enter(Phase.READY)
	_tick(dt)
	if active and not _is_guest():
		_scan_zone()

func _scan_zone() -> void:
	if not has_contacts():
		_blocked.clear()
		return
	var inside := {}
	for e in zone_targets():
		var t: Node = e[0]
		var id := t.get_instance_id()
		if not is_armed():
			if Launch.is_launched(t):
				inside[id] = true
		elif _blocked.has(id):
			inside[id] = true
		elif (kills_unlaunched or Launch.is_launched(t)) and _may_kill(t):
			try_kill(t, e[1])
	_blocked = inside

## Override: extra condition for a contact kill (speed, direction).
func _may_kill(_target: Node) -> bool:
	return true

func try_kill(target: Node, point: Vector3, extra: Array = []) -> bool:
	if not _forced:
		if not is_armed() or not is_instance_valid(target) or _blocked.has(target.get_instance_id()):
			return false
		if not (kills_unlaunched or Launch.is_launched(target)) or not _may_kill(target):
			return false
		var reach := kill_zone_size * 0.5 + Vector3.ONE * 0.4
		var p := (to_local(point) - kill_zone_offset).abs()
		if p.x > reach.x or p.y > reach.y or p.z > reach.z:
			return false
	return super.try_kill(target, point, extra)

## Secondary victims of a running trap (arc chain, lunge, rocket): no launch and no armed state needed.
func force_kill(target: Node, point: Vector3, extra: Array = []) -> bool:
	_forced = true
	var ok := try_kill(target, point, extra)
	_forced = false
	return ok

func _on_any_killed(target: Node, info: Dictionary) -> void:
	if is_instance_valid(target) and target.is_in_group(&"player"):
		return
	if _blasting and str(info.get("source", "")) == "explosion":
		kills += 1
		hazard_kill.emit(target, info)
		return
	super._on_any_killed(target, info)

## Default end of a contact kill.
func _on_kill(_target: Node, _info: Dictionary) -> void:
	enter(Phase.COOLDOWN)

## Blast credited to this trap. Never called while a trigger can still fire, so chains cannot re-enter it.
func detonate(at: Vector3, tags: Array) -> void:
	_blasting = true
	if _blast == null:
		_blast = load("res://game/data/default_combat.tres").duplicate() as CombatTuning
		_blast.explosion_damage = BLAST_DAMAGE   # player damage and radius stay those of a red barrel
	Explosion.detonate(self, at, Launch.merge_tags(["environment:" + hazard_type], tags), _blast)
	_blasting = false
	HazardKit.noise(get_tree(), at, 30.0)

# --- helpers -------------------------------------------------------------------------------------------------------

func add_trigger(size_: Vector3, pos: Vector3, action: Callable) -> HazardTrigger:
	var t := HazardTrigger.new()
	t.name = "Trigger"
	t.box = size_
	t.position = pos
	t.tripped.connect(func(info: Dictionary) -> void:
		if is_armed() and not net_locked():
			action.call(info))
	add_child(t)
	return t

## Living characters around a world point, nearest first. Never the player, never props.
func victims_near(p: Vector3, radius: float, need_sight := false, skip: Node = null) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for t in Launch.targets(get_tree()):
		if t == skip or t.is_in_group(&"player") or t.is_in_group(Launch.PROP_GROUP):
			continue
		var d := HazardKit.damageable_of(t)
		if d == null or not d.alive or Launch.point_of(t).distance_to(p) > radius:
			continue
		if need_sight:
			var q := PhysicsRayQueryParameters3D.create(p, Launch.point_of(t), 1, [get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		out.append(t)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return Launch.point_of(a).distance_squared_to(p) < Launch.point_of(b).distance_squared_to(p))
	return out

## True when neither a player nor a living character is inside the local box: colliders may come back. Corpses do not count.
func people_clear(center: Vector3, size_: Vector3) -> bool:
	for g in [&"player", &"net_player", &"enemy", Launch.GROUP]:
		for n in get_tree().get_nodes_in_group(g):
			var health := HazardKit.damageable_of(n)
			if n is Node3D and (health == null or health.alive):
				var p := (to_local(Launch.point_of(n)) - center).abs()
				if p.x < size_.x * 0.5 + 0.5 and p.y < size_.y * 0.5 + 1.0 and p.z < size_.z * 0.5 + 0.5:
					return false
	return true

func player_distance() -> float:
	var best := INF
	for n in Launch.players(get_tree()):
		if n is Node3D:
			best = minf(best, (n as Node3D).global_position.distance_to(global_position))
	return best

static func reduced_flash() -> bool:
	return bool(FxQuality.read_setting(&"flash_reduction"))

func spark(p: Vector3, normal: Vector3, size_ := 1.0) -> void:
	if not reduced_flash():
		HazardKit.fx(get_tree(), "spark", p, normal, size_)

func _process(dt: float) -> void:
	_pulse += dt
	var amber := 0.0
	if active:
		match phase:
			Phase.READY: amber = 0.5 + 0.2 * sin(_pulse * 2.6)
			Phase.WARN: amber = 0.8 if reduced_flash() else (1.7 if fmod(_pulse, 0.2) < 0.1 else 0.4)
			Phase.ACTIVE: amber = 1.0
			Phase.COOLDOWN: amber = 0.0
	set_glow(&"emit_amber", amber)
	_animate(dt)

## Override: per frame visuals.
func _animate(_dt: float) -> void:
	pass

func set_glow(key: StringName, energy: float) -> void:
	for m in emissive.get(key, []):
		(m as StandardMaterial3D).emission_energy_multiplier = energy

# --- co-op ---------------------------------------------------------------------------------------------------------

func _net() -> Node:
	var n := get_node_or_null(^"/root/Net") if is_inside_tree() else null
	return n if n != null and bool(n.get("active")) else null

func net_locked() -> bool:
	return _net() != null and (not replicated or _is_guest())

func _is_guest() -> bool:
	var n := _net()
	return replicated and n != null and not n.is_host()

func sync_state() -> PackedFloat32Array:
	return PackedFloat32Array([phase, phase_t])

func apply_sync(state: PackedFloat32Array) -> void:
	if state.size() < 2:
		return
	if int(state[0]) != phase:
		enter(int(state[0]))
	phase_t = state[1]
