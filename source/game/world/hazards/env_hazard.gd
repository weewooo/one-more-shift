class_name EnvHazard
extends StaticBody3D
## Base of every lethal environment piece (contract: docs/DECISIONS.md M3, README.md here). A body in group "hazard" with
## `hazard_type`: launched enemies / dummies that touch its collision die with tag environment:<hazard_type> (their own
## contact code). On top of that an optional kill zone (Area3D on the hitbox layer) catches launched targets whose ragdoll
## only grazes the hazard, and every kill of this type near the hazard plays the hazard's feedback (_on_kill).

signal hazard_kill(target: Node, info: Dictionary)

@export var hazard_type := "hazard"
@export var active := true: set = set_active
@export var kill_zone_size := Vector3.ZERO      ## zero = no extra zone (collision contact only)
@export var kill_zone_offset := Vector3.ZERO
@export var kills_unlaunched := false           ## also kill standing (not launched) targets in the zone
@export var feedback_radius := 3.0              ## kills reported by enemies within this distance count as ours

var kills := 0
var _zone: Area3D
var _recent := {}   ## target instance id -> physics frame of our feedback (no double feedback)

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()
	if kill_zone_size != Vector3.ZERO:
		_zone = Area3D.new()
		_zone.name = "KillZone"
		_zone.collision_layer = 0
		_zone.collision_mask = 2 | 16   # animated hitboxes and simulated ragdoll bones
		_zone.monitorable = false
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = kill_zone_size
		cs.shape = bs
		cs.position = kill_zone_offset
		_zone.add_child(cs)
		add_child(_zone)
	var ev := get_node_or_null(^"/root/Events")
	if ev:
		ev.killed.connect(_on_any_killed)
	set_active(active)

func set_active(v: bool) -> void:
	active = v
	if not is_inside_tree():
		return
	if v:
		add_to_group(&"hazard")
	elif is_in_group(&"hazard"):
		remove_from_group(&"hazard")
	if _zone:
		_zone.monitoring = v
	_active_changed(v)

## Override: react to switching on/off (lights, loops).
func _active_changed(_v: bool) -> void:
	pass

## Override: build meshes / shapes (called from _ready before the zone exists).
func _build() -> void:
	pass

## Override: extra tags for a kill happening now (e.g. press_timed).
func _kill_tags(_target: Node) -> Array:
	return []

## Override: feedback for a kill (fx, sound, physical reaction).
func _on_kill(_target: Node, _info: Dictionary) -> void:
	pass

func has_contacts() -> bool:
	return _zone != null and _zone.monitoring and (_zone.has_overlapping_areas() or _zone.has_overlapping_bodies())

func zone_targets() -> Array:
	var out: Array = []
	if not has_contacts():
		return out
	# Physical bones move even on ticks where distant animation and hitboxes are skipped.
	# Prefer a true collision shape centre over the animated joint pivot.
	var seen := {}
	for b in _zone.get_overlapping_bodies():
		if not b is PhysicalBone3D or not b.has_meta(&"hazard_target"):
			continue
		var t := b.get_meta(&"hazard_target") as Node
		var shape: CollisionShape3D = b.get_child(0) as CollisionShape3D if b.get_child_count() else null
		_add_contact(out, seen, t, shape.global_position if shape else b.global_position)
	var physical := seen.duplicate()
	for a in _zone.get_overlapping_areas():
		var t := HazardKit.owner_of(a)
		if physical.has(t):
			continue
		_add_contact(out, seen, t, a.global_position)
	return out

func _add_contact(out: Array, seen: Dictionary, t: Node, point: Vector3) -> void:
	if not is_instance_valid(t) or t.is_in_group(&"player"):
		return
	var health := HazardKit.damageable_of(t)
	if health == null or not health.alive:
		return
	if not seen.has(t):
		seen[t] = out.size()
		out.append([t, point])
	else:
		var entry: Array = out[seen[t]]
		var prev: Vector3 = entry[1]
		if point.distance_squared_to(_nearest_point(point)) < prev.distance_squared_to(_nearest_point(prev)):
			entry[1] = point

func _physics_process(_dt: float) -> void:
	if active:
		_scan_zone()

func _scan_zone() -> void:
	for e in zone_targets():
		var t: Node = e[0]
		if kills_unlaunched or Launch.is_launched(t):
			try_kill(t, e[1])

## Kills `target` with this hazard's tag (if alive). Returns true on a kill.
func try_kill(target: Node, point: Vector3, extra: Array = []) -> bool:
	if not active or not is_instance_valid(target) or target.is_in_group(&"player"):
		return false
	var dir := (point - global_position).normalized()
	return HazardKit.kill(target, hazard_type, point, dir, Launch.merge_tags(_kill_tags(target), extra), get_instance_id())

func _on_any_killed(target: Node, info: Dictionary) -> void:
	if not active or str(info.get("source", "")) != "hazard" or str(info.get("environment", "")) != hazard_type:
		return
	var mine := int(info.get("hazard_id", 0)) == get_instance_id()
	if not mine:
		if int(info.get("hazard_id", 0)) != 0 or not info.has("point"):
			return
		# Legacy contacts (e.g. the practice dummy) have no id. Only the nearest matching
		# active collider may claim them. Direct kills already carry the id before any event.
		var p: Vector3 = info["point"]
		var dist := p.distance_to(_nearest_point(p))
		if dist > feedback_radius or feedback_radius <= 0.0:
			return
		for body in get_tree().get_nodes_in_group(&"hazard"):
			var other := body.get_meta(&"hazard_owner", body) as EnvHazard
			if other == null or other == self or other.hazard_type != hazard_type or not other.active:
				continue
			if p.distance_to(other._nearest_point(p)) < dist:
				return
		info["hazard_id"] = get_instance_id()
		var extra := _kill_tags(target)   # enemy-side contact kill: add our situational tags to the same dict
		if not extra.is_empty():
			info["tags"] = Launch.merge_tags(info.get("tags", []), extra)
	var id := target.get_instance_id() if is_instance_valid(target) else 0
	var tick := Engine.get_physics_frames()
	if _recent.get(id, -1000) > tick - 30:
		return
	if _recent.size() >= 32:
		for key in _recent.keys():
			if tick - int(_recent[key]) >= 30:
				_recent.erase(key)
	_recent[id] = tick
	kills += 1
	_on_kill(target, info)
	hazard_kill.emit(target, info)

## Closest point of this hazard to `p` (override for long pieces); used to attribute enemy-reported kills.
func _nearest_point(_p: Vector3) -> Vector3:
	return global_position

## Shared helpers for subclasses -------------------------------------------------------------------------------------

func instance_model(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("hazard model missing: " + path)
		return null
	var n := ps.instantiate() as Node3D
	n.name = "Model"
	add_child(n)
	return n

func add_box_shape(size: Vector3, pos: Vector3, basis_ := Basis.IDENTITY) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.transform = Transform3D(basis_, pos)
	add_child(cs)
	return cs

func add_light(pos: Vector3, color: Color, energy: float, range_: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_
	l.shadow_enabled = false
	add_child(l)
	return l
