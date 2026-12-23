class_name HazardKit
extends RefCounted
## Static helpers shared by the environment hazards: who owns a hitbox, killing with the environment:<type> tag,
## physical reactions on ragdolls (twitch / fling, respecting the target's LocalTime), pooled fx and positional sfx.

const SFX_DIR := &"hazards/"   ## sounds live in assets/audio/hazards/ (Sfx resolves "hazards/<name>")

static func damageable_of(target: Node) -> Damageable:
	if target == null or not is_instance_valid(target):
		return null
	var d: Variant = target.get("damageable")
	return d as Damageable if d is Damageable else null

## The character a hitbox belongs to (the Damageable's parent), or null.
static func owner_of(area: Area3D) -> Node:
	if area is Hitbox and (area as Hitbox).damageable != null:
		return (area as Hitbox).damageable.get_parent()
	return null

static func tags_for(target: Node, hazard_type: String, extra: Array = []) -> Array:
	var base: Array = []
	var lt: Variant = target.get("launch_tags")
	if lt is Array:
		base = (lt as Array).duplicate()
	return Launch.merge_tags(base, Launch.merge_tags(["environment:" + hazard_type], extra))

## Lethal environment hit (same info shape as the enemies' own hazard contact path). Returns true when it killed.
static func kill(target: Node, hazard_type: String, point: Vector3, dir: Vector3, extra_tags: Array = [], hazard_id := 0) -> bool:
	var d := damageable_of(target)
	if d == null or not d.alive:
		return false
	var info := {"source": "hazard", "environment": hazard_type, "point": point, "dir": dir, "impulse": 0.0,
			"tags": tags_for(target, hazard_type, extra_tags), "hazard_id": hazard_id}
	return d.take_damage(d.max_health * 10.0, info)

## Dynamic physics bodies of a character (ragdoll parts / physical bones).
static func bodies_of(target: Node) -> Array:
	var out: Array = []
	if target == null or not is_instance_valid(target):
		return out
	for n in target.find_children("*", "PhysicsBody3D", true, false):
		if n is RigidBody3D or n is PhysicalBone3D:
			out.append(n)
	return out

static func _time_scale(target: Node) -> float:
	var lt: Variant = target.get("local_time")
	return maxf((lt as LocalTime).scale, 0.05) if lt is LocalTime else 1.0

## Adds `dv` (true m/s) to every part, scaled by the target's own clock (per-entity slow motion stays intact).
static func push(target: Node, dv: Vector3, spin := 0.0) -> void:
	var s := _time_scale(target)
	for b in bodies_of(target):
		b.linear_velocity += dv * s
		if spin > 0.0:
			b.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin * s

## One bounded response per death instead of a chain of independent scene timers.
static func twitch(target: Node, duration := 0.8, strength := 2.2, source: Node3D = null,
		socket := Vector3.ZERO, point := Vector3.ZERO) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree() or target.has_node(^"ShockResponse"):
		return
	var bodies := bodies_of(target)
	if not bodies.is_empty():
		var response := preload("res://game/world/hazards/shock_response.gd").new()
		response.attach(target, bodies, source, socket, point, duration, strength)

## Pooled particles through FxDirector (no-op headless / fx off).
static func fx(tree: SceneTree, kind: String, pos: Vector3, normal := Vector3.UP, size := 1.0) -> void:
	if tree == null:
		return
	var fd := tree.root.get_node_or_null(^"FxDirector")
	if fd == null or not bool(fd.get("visuals")) or fd.get("pools") == null:
		return
	fd.pools.emit(kind, pos, normal, size)

static func sfx(source: Node3D, pos: Vector3, name: String, db := 0.0, pitch_var := 0.06) -> void:
	if source == null or not source.is_inside_tree():
		return
	Sfx.play_at(source, pos, StringName(String(SFX_DIR) + name), &"", pitch_var, db)

## Looping positional sound (hum, fan) on the SFX bus. Null when the file is missing.
static func loop_player(parent: Node3D, name: String, db := -6.0, unit := 4.0) -> AudioStreamPlayer3D:
	var path := "res://assets/audio/hazards/%s.ogg" % name
	if not ResourceLoader.exists(path):
		return null
	var s := (load(path) as AudioStream).duplicate()
	if "loop" in s:
		s.set("loop", true)
	var p := AudioStreamPlayer3D.new()
	p.name = "Loop_" + name
	p.stream = s
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = 40.0
	p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	p.autoplay = DisplayServer.get_name() != "headless"
	parent.add_child(p)
	return p

static func noise(tree: SceneTree, pos: Vector3, loudness: float) -> void:
	var ev := tree.root.get_node_or_null(^"Events") if tree else null
	if ev:
		ev.noise_made.emit(pos, loudness)

## The victim's body language comes from game/enemies/hazard_pose.gd. New traps borrow the closest existing pose.
static func pose(target: Node, kind: String) -> void:
	if target is Rifleman and target.physical != null and target.physical.finish_left > 0.0:
		target.physical.finish_kind = kind

## Dismemberment and blood of an existing machine ("fan", "spikes", "roller") for a new one. The gore settings apply inside.
static func machine_gore(target: Node, info: Dictionary, kind: String, nip := Vector3.INF) -> void:
	pose(target, kind)
	if not target is Rifleman or not target.is_dead():
		return
	var copy := info.duplicate()
	copy["source"] = "hazard"
	copy["environment"] = "press" if kind == "roller" else kind
	if kind == "roller":
		copy["tags"] = Launch.merge_tags(info.get("tags", []), ["roller"])
	if nip.is_finite():
		copy["point"] = nip
	load("res://game/fx/gore_parts.gd").on_death(target, copy)
