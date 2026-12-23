class_name EnemyTrauma
extends RefCounted
## The wounds of one actor (docs/GORE.md). Rules in WoundModel, picture in WoundView. The only gameplay it touches: a hit
## that takes the head or too much of the body is lethal, and a torn-off arm or leg stays gone.
signal wounded(event: Dictionary)
signal severed(zone: StringName, event: Dictionary)

const Chunks := preload("res://game/fx/gore/gore_chunks.gd")
const Fallback := preload("res://game/enemies/gore/wound_fallback.gd")
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
var loads := {}
var model := WoundModel.new()
var view: WoundView
var fallback := true          ## simple stand-in behaviour until the AI worker takes over
var _actor: WeakRef
var _marks := {}              ## zone -> bone of the last hit, for wound_point

func stage(zone: StringName) -> int:
	return model.stage(zone)

func is_severed(zone: StringName) -> bool:
	return model.is_severed(zone)

func gait() -> StringName:
	if is_severed(&"leg_l") or is_severed(&"leg_r"):
		return &"crawl"
	var left := stage(&"leg_l")
	var right := stage(&"leg_r")
	if maxi(left, right) < 2:
		return &"walk"
	return &"limp_l" if left >= right else &"limp_r"

func hands() -> int:
	return 2 - int(is_severed(&"arm_l")) - int(is_severed(&"arm_r"))

func can_hold_weapon() -> bool:
	return not is_severed(&"arm_r")

## Ragdoll bones that are gone (names without prefix). A partial simulation must leave them out.
func missing_bones() -> Array[String]:
	var out: Array[String] = []
	for zone: StringName in model.stages:
		if is_severed(zone):
			out.append_array(WoundView.gone_bones(zone))
	return out

func worst() -> StringName:
	var best := &""
	var peak := 0.0
	for zone in WoundModel.ZONES:
		var score := model.share(zone) + stage(zone)
		if stage(zone) >= 2 and not is_severed(zone) and score > peak:
			peak = score
			best = zone
	return best

func wound_point(zone: StringName) -> Vector3:
	var actor := _actor.get_ref() as Node3D if _actor != null else null
	if actor == null:
		return Vector3.INF
	var at := view.hole_point(zone) if view != null else Vector3.INF
	if at.is_finite():
		return at
	var bone := String(_marks.get(zone, "Head" if zone == &"head" else "Spine2"))
	return actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone(EnemyRig.P + bone)).origin)

## Works for any actor with `skeleton`, `_mesh` and `config`: Rifleman and the co-op husks. Safe to call again.
func attach(actor: Node3D) -> void:
	if _actor != null or actor.get("skeleton") == null or actor.get("_mesh") == null:
		return
	_actor = weakref(actor)
	var cfg: EnemyConfig = actor.config
	model.setup(cfg.trauma_threshold, cfg.max_health, cfg.weapon == &"claws")
	view = WoundView.attach(actor, actor.skeleton, actor._mesh)
	if view != null and FxQuality.gore() > 0.01 and DisplayServer.get_name() != "headless":
		view.warm()

static func key_for(bone: String) -> StringName:
	var region := EnemyLook.region_of(bone)
	if region == &"legs":
		return &"leg_l" if bone.begins_with("Left") else &"leg_r"
	return region

func advance(bone: String, load_value: float, limit: float) -> int:
	if bone.is_empty() or load_value <= 0.0 or limit <= 0.0:
		return 0
	var key := key_for(bone)
	var before := float(loads.get(key, 0.0))
	var total := minf(limit, before + minf(load_value, limit * 0.5))
	loads[key] = total
	return 3 if total >= limit else (2 if before > 0 else 1)

## The entry point is supplied by the weapon ray. Intersect the actual animated
## sphere or Y-capsule in its own frame, including both hemispherical ends.
## Using the far root avoids a second physics query and hitting the next actor.
static func exit_distance(p: Vector3, d: Vector3, radius: float, half_axis: float) -> float:
	var far := 0.0
	var radial := Vector2(p.x, p.z)
	var along := Vector2(d.x, d.z)
	var a := along.length_squared()
	if half_axis > 0.0 and a > 0.000001:
		var b := radial.dot(along)
		var det := b * b - a * (radial.length_squared() - radius * radius)
		if det >= 0.0:
			var side := (sqrt(det) - b) / a
			if absf(p.y + d.y * side) <= half_axis:
				far = maxf(far, side)
	for sign_y: float in [-1.0, 1.0]:
		var cap := p - Vector3.UP * sign_y * half_axis
		var b := cap.dot(d)
		var det := b * b - cap.length_squared() + radius * radius
		if det >= 0.0:
			var end := sqrt(det) - b
			if (cap.y + d.y * end) * sign_y >= 0.0:
				far = maxf(far, end)
	return far

static func mark_exit(info: Dictionary, shape: CollisionShape3D, site: Dictionary) -> void:
	if shape == null or not site.has("point") or not site.has("dir"):
		return
	var radius := 0.0
	var half_axis := 0.0
	if shape.shape is CapsuleShape3D:
		var capsule := shape.shape as CapsuleShape3D
		radius = capsule.radius
		half_axis = maxf(0.0, capsule.height * 0.5 - radius)
	elif shape.shape is SphereShape3D:
		radius = (shape.shape as SphereShape3D).radius
	else:
		return
	var point := shape.to_local(site.point)
	var direction: Vector3 = site.dir
	if direction.is_zero_approx() or not direction.is_finite() or not point.is_finite():
		return
	var axis := (shape.global_basis.inverse() * direction).normalized()
	var depth := exit_distance(point, axis, radius, half_axis)
	if depth > 0.002 and depth <= 2.0 * (radius + half_axis) + 0.01:
		info["exit_point"] = shape.to_global(point + axis * depth)

## One damage event. Pellets are grouped per zone. Protected hits (armour, helmet) leave no wound.
func record(info: Dictionary, actor: Rifleman, physical_bone: PhysicalBone3D = null) -> void:
	if info.get("armor", false) or info.get("helmet", false) or info.get("wound_done", 0) == actor.get_instance_id():
		return
	attach(actor)
	info["wound_done"] = actor.get_instance_id()
	var gun := info.get("weapon") as WeaponDef
	if gun == null:
		_record_plain(info, actor)
		return
	var site := ImpactFx.hit_site(info)
	var bone := String(site.get("hit_bone", info.get("hit_bone", ""))).trim_prefix(EnemyRig.P)
	if bone.is_empty() or not actor.physical.by_name.has(bone):
		return
	info["impact_bone"] = bone
	info["impact_region"] = EnemyLook.region_of(bone)
	var strength := gun.damage * gun.falloff_mult(float(info.get("distance", 0.0)))
	var limit := actor.config.trauma_threshold
	var hits: Dictionary = info.get("pellet_zones", {})
	var contacts: Dictionary = info.get("pellet_contacts", {})
	var collider: Node = physical_bone
	if collider == null:
		collider = actor.skeleton.get_node_or_null("Hit" + bone + "/Hitbox")
	if collider != null and collider.get_child_count() > 0:
		mark_exit(info, collider.get_child(0) as CollisionShape3D, site)
	var kind := WoundModel.kind_of(info)
	if contacts.is_empty():
		info["impact_stage"] = advance(bone, strength, limit)
		_apply(actor, info, bone, strength, kind, site)
		return
	# Each zone is sampled once, irrespective of how many pellets touched it.
	for zone in contacts:
		var part := String(contacts[zone].get("hit_bone", "")).trim_prefix(EnemyRig.P)
		if not actor.physical.by_name.has(part):
			continue
		var load_value := strength * int(hits.get(zone, 1))
		var step := advance(part, load_value, limit)
		if part == bone:
			info["impact_stage"] = step
		_apply(actor, info, part, load_value, kind, contacts[zone])

## Blasts, kicks, falls and traps carry no hit bone: the nearest limb takes it.
func _record_plain(info: Dictionary, actor: Rifleman) -> void:
	var kind := WoundModel.kind_of(info)
	var source := String(info.get("source", ""))
	if kind == &"crush" and source not in ["hazard", "impact", "prop"] and not source.contains("kick"):
		return
	var amount := TUNE.hazard_load * (1.0 if source == "hazard" else float(info.get("blast_falloff", 0.5)) if kind == &"blast" else TUNE.blunt_share)
	var point: Vector3 = info.get("point", actor.aim_point())
	_apply(actor, info, nearest_bone(actor.skeleton, point), amount, kind, {"point": point, "dir": info.get("dir", Vector3.ZERO)})

static func _segment(sk: Skeleton3D, part: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for bone: String in [part[0], part[1]]:
		out.append(sk.to_global(sk.get_bone_global_pose(sk.find_bone(EnemyRig.P + bone)).origin))
	return out

static func nearest_bone(sk: Skeleton3D, point: Vector3) -> String:
	var best := "Spine2"
	var gap := INF
	for part: Array in EnemyRig.PARTS:
		if part[0] == "Neck":
			continue
		var s := _segment(sk, part)
		var d := Geometry3D.get_closest_point_to_segment(point, s[0], s[1]).distance_to(point) - float(part[2])
		if d < gap:
			gap = d
			best = part[0]
	return best

func _apply(actor: Node3D, info: Dictionary, bone: String, load_value: float, kind: StringName, site: Dictionary) -> void:
	var event := model.hit(bone, load_value, kind)
	if event.is_empty():
		return
	var dir: Vector3 = site.get("dir", info.get("dir", Vector3.ZERO))
	if dir.is_zero_approx() or not dir.is_finite():
		dir = actor.global_basis.z
	dir = dir.normalized()
	var across := dir.dot(actor.global_basis.x)
	event["bone"] = bone
	event["dir"] = dir
	event["point"] = _surface(actor.skeleton, bone, site.get("point", info.get("point", actor.global_position + Vector3.UP)), dir)
	event["force"] = clampf(load_value / TUNE.full_force, 0.1, 1.0)
	var gun := info.get("weapon") as WeaponDef
	event["weapon"] = gun.id if gun != null else &""
	event["share"] = model.share(event.zone)
	event["side"] = 0.0 if absf(across) < 0.35 else -signf(across)
	if kind == &"puncture" and info.has("exit_point") and int(event.stage) >= 2:
		event["exit"] = info.exit_point
	_marks[event.zone] = bone
	if event.fatal and actor.get("damageable") is Damageable and actor.damageable.alive:
		# Damageable checks the remaining health right after this callback: the same hit kills, credit included.
		actor.damageable.health = 0.0
		info["lethal"] = true
	if event.severed:
		info["severed_zone"] = event.zone
	present(actor, event)

## Blasts and kicks report a point somewhere near the body. Pull it onto the limb so the hole lands on skin.
static func _surface(sk: Skeleton3D, bone: String, point: Vector3, dir: Vector3) -> Vector3:
	for part: Array in EnemyRig.PARTS:
		if part[0] != bone:
			continue
		var s := _segment(sk, part)
		var axis := Geometry3D.get_closest_point_to_segment(point, s[0], s[1])
		var reach := float(part[2]) + 0.03
		if point.distance_to(axis) > reach + 0.05 or point.distance_to(axis) < 0.02:
			return axis - dir.slide((s[1] - s[0]).normalized()).normalized() * reach
	return point

## Picture, signals and stand-in behaviour of one event. Replicas come in here too.
func present(actor: Node3D, event: Dictionary) -> void:
	if view != null and FxQuality.gore() > 0.01:
		if event.severed:
			view.sever(event.zone, bool(model.low.get(event.zone, false)), event.dir, float(event.force) * 1.3, event.kind)
		else:
			view.wound(event)
			_throw_bits(actor, event)
	wounded.emit(event)
	if event.severed:
		severed.emit(event.zone, event)
	if fallback:
		Fallback.react(actor, self, event)

func _throw_bits(actor: Node3D, event: Dictionary) -> void:
	if int(event.stage) < 3 or event.kind in [&"burn", &"shock"]:
		return
	var fresh := int(event.previous) < 3
	var bits := [Chunks.FLESH]
	match event.zone:
		&"head":
			bits = [Chunks.SHARD, Chunks.SHARD, Chunks.BRAIN, Chunks.FLESH] if fresh else [Chunks.BRAIN]
		&"torso":
			bits = [Chunks.FLESH, Chunks.FLESH, Chunks.RIB] if fresh else [Chunks.FLESH]
			if fresh and event.bone in ["Hips", "Spine"]:
				bits.append(Chunks.GUT)
	Chunks.scatter(actor, event.point, event.dir, event.force, bits)

## Take a limb directly: blasts and machines on a dying body.
func sever(actor: Node3D, zone: StringName, kind: StringName, dir: Vector3, force: float, low := false) -> bool:
	attach(actor)
	if not model.sever(zone, kind, low):
		return false
	present(actor, _event(zone, dir, force, {"kind": kind}))
	return true

## Host side of co-op crowds without bone hitboxes: `amount` damage arrived at `point`. The hole goes to the shared place of
## that zone, so host and client see the same body. Returns true when the wound kills.
func strike(actor: Node3D, point: Vector3, amount: float, kind: StringName) -> bool:
	attach(actor)
	var event := model.hit(nearest_bone(actor.skeleton, point), amount, kind)
	if event.is_empty():
		return model.fatal
	if event.severed:
		present(actor, _event(event.zone, actor.global_basis.z, 0.8, event))
	else:
		present(actor, _replica(actor, event.zone, event))
	return model.fatal

func _event(zone: StringName, dir: Vector3, force: float, more: Dictionary) -> Dictionary:
	var event := {"zone": zone, "stage": 3, "previous": 3, "kind": &"tear", "weapon": &"", "severed": true, "fatal": model.fatal, "bone": "",
			"dir": dir, "point": wound_point(zone), "force": clampf(force, 0.1, 1.2), "share": 1.0, "side": 0.0}
	event.merge(more, true)
	return event

func _replica(actor: Node3D, zone: StringName, more: Dictionary) -> Dictionary:
	var place := replica_site(int(actor.get("equipment_seed")), WoundModel.ZONES.find(zone))
	var bone: String = place.bone
	var sk: Skeleton3D = actor.skeleton
	var pose := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(EnemyRig.P + bone))
	var out: Vector3 = (actor.global_basis * (place.out as Vector3)).normalized()
	_marks[zone] = bone
	var event := _event(zone, -out, 0.5, more)
	event.merge({"severed": false, "bone": bone, "point": pose.origin + pose.basis.y.normalized() * float(place.along) + out * float(place.reach),
			"share": 0.35 * int(event.stage)}, true)
	return event

## Replica side: bring this body to the state the host sent. Hole positions follow from actor and zone.
func apply_code(actor: Node3D, code: int) -> void:
	if not WoundCode.valid(code):
		return
	attach(actor)
	var kind := WoundCode.kind_in(code)
	for i in WoundModel.ZONES.size():
		var zone := WoundModel.ZONES[i]
		var next := WoundCode.stage_in(code, i)
		var now := int(model.stages.get(zone, 0))
		if next <= now:
			continue
		if next == WoundModel.SEVERED:
			sever(actor, zone, kind, actor.global_basis.z, 0.8, WoundCode.low_in(code, i))
			continue
		model.stages[zone] = next
		model.kinds[zone] = kind
		present(actor, _replica(actor, zone, {"stage": next, "previous": now, "kind": kind}))

## Same hole on every machine. The first stage picks the place, later stages open it further.
static func replica_site(id: int, zone_index: int) -> Dictionary:
	var h := posmod(id * 7919 + zone_index * 104729, 1000) / 1000.0
	var turn := (h - 0.5) * 1.1
	var out := Vector3(sin(turn), 0.05, -cos(turn))
	if zone_index == 0:
		return {"bone": "Head", "along": 0.10 + 0.05 * h, "out": out + Vector3.UP * 0.4, "reach": 0.10}
	if zone_index == 1:
		return {"bone": "Spine" if h < 0.4 else "Spine2", "along": 0.08, "out": out, "reach": 0.15}
	var side := "Left" if zone_index % 2 == 0 else "Right"
	if zone_index < 4:
		return {"bone": side + ("Arm" if h < 0.5 else "ForeArm"), "along": 0.14, "out": out, "reach": 0.06}
	return {"bone": side + ("UpLeg" if h < 0.6 else "Leg"), "along": 0.22, "out": out, "reach": 0.085}
