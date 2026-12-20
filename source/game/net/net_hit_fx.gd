extends RefCounted
## Presentation only. Damage, hit classification and score never depend on these
## approximated points. Each local match owns a fresh budget and two event keys.
const GoreProfile := preload("res://game/fx/gore_profile.gd")
const BURSTS := 12
const FINISHERS := 2
var _recent := PackedInt64Array()
var _last := [Vector3i(-1, -1, -1), Vector3i(-1, -1, -1)]

func admit(actor: int, key: Vector3i, lethal: bool, now: int) -> bool:
	if actor < 0 or actor > 1 or _last[actor] == key:
		return false
	_last[actor] = key
	while not _recent.is_empty() and now - _recent[0] >= 1000:
		_recent.remove_at(0)
	if _recent.size() >= BURSTS + (FINISHERS if lethal else 0):
		return false
	_recent.append(now)
	return true

static func region(bone: String) -> StringName:
	if bone == "Head":
		return &"head"
	if bone.ends_with("Arm"):
		return &"arm"
	if bone.ends_with("Leg"):
		return &"leg"
	return &"body"

static func recipient(mine: int, actor: int, has_guard: bool, guard_shot: bool) -> StringName:
	if guard_shot:
		return &"self" if actor == mine else &"player"
	if has_guard:
		return &"guard"
	return &"player" if actor == mine else &"self"

static func eligible(kind: StringName, visible_body: bool, clear_sight: bool, gore: float) -> bool:
	return kind in [&"player", &"guard"] and visible_body and clear_sight and gore > 0.01

static func pulse(lethal: bool, reduced: bool) -> float:
	return 0.0 if reduced else (0.65 if lethal else 0.32)

static func _remote(net: Node) -> RemotePlayer.Body:
	for slot: NetSlot in net.slots.values():
		if not slot.is_local:
			if slot.sim != null:
				return slot.sim.body
			if is_instance_valid(slot.remote):
				return slot.remote.body
	return null

static func _visible(camera: Camera3D, at: Vector3) -> bool:
	if not at.is_finite() or not camera.is_position_in_frustum(at):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, at, 1)
	ray.hit_from_inside = true
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

# The wire carries no impact coordinates. Pick the nearest part of the actual
# rendered pose to the observed aim, falling back to the torso on stale aim.
static func _contact(body: RemotePlayer.Body, origin: Vector3, aim: Vector3) -> Dictionary:
	var result := {"at": body.global_position + Vector3.UP * (0.78 if body.crouched else 1.15), "region": &"body"}
	var rig := body._sk
	if not is_instance_valid(rig):
		return result
	var best := 0.24
	for part in EnemyRig.PARTS:
		var bone: String = part[0]
		if bone in EnemyRig.HITBOX_SKIP:
			continue
		var first := rig.find_bone(EnemyRig.P + bone)
		var second := rig.find_bone(EnemyRig.P + String(part[1]))
		if first < 0 or second < 0:
			continue
		var start := rig.to_global(rig.get_bone_global_pose(first).origin)
		var end := rig.to_global(rig.get_bone_global_pose(second).origin)
		var pair := Geometry3D.get_closest_points_between_segments(origin, origin + aim * 80.0, start, end)
		var miss: float = pair[0].distance_to(pair[1]) - float(part[2])
		if miss < best:
			best = miss
			result.at = pair[1]
			result.region = region(bone)
	return result

func confirmed(context: Node, actor: int, key: Vector3i, lethal: bool, guard: RemotePlayer.Body = null, guard_shot := false) -> void:
	if not context.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var director := context.get_node_or_null("/root/FxDirector")
	if not is_instance_valid(director) or not director.visuals:
		return
	var gore := FxQuality.gore()
	if gore <= 0.01 or not admit(actor, key, lethal, Time.get_ticks_msec()):
		return
	# In a guard attack the packet actor is the victim. In a duel it is
	# the shooter. The first-person victim gets exactly one local cue.
	var mine: int = context.mine
	var kind := recipient(mine, actor, guard != null, guard_shot)
	if kind == &"self":
		var strength := pulse(lethal, bool(FxQuality.read_setting(&"flash_reduction")))
		if strength > 0.0 and is_instance_valid(director.screen):
			director.screen.hit_pulse(strength)
		return
	var camera := context.get_viewport().get_camera_3d()
	var other := _remote(context.net)
	var victim := guard if kind == &"guard" else other
	if not is_instance_valid(camera) or not is_instance_valid(victim) or not victim.is_visible_in_tree():
		return
	var origin := camera.global_position
	var aim := -camera.global_basis.z
	if guard_shot or actor != mine:
		var attacker := guard if guard_shot else other
		# An observer must never learn an occluded attacker's position
		# from the orientation of a spray on a visible partner.
		var center := victim.global_position + Vector3.UP * (0.78 if victim.crouched else 1.15)
		aim = origin.direction_to(center)
		if is_instance_valid(attacker) and attacker.is_visible_in_tree():
			var muzzle := attacker.global_position + Vector3.UP * (1.0 if attacker.crouched else 1.45)
			if _visible(camera, muzzle):
				origin = muzzle
				aim = origin.direction_to(center) if guard_shot else -(attacker.global_basis * Basis(Vector3.RIGHT, attacker.pitch)).z
	var hit := _contact(victim, origin, aim)
	var point: Vector3 = hit.at
	if not eligible(kind, victim.is_visible_in_tree(), _visible(camera, point), gore):
		return
	var normal := point.direction_to(origin)
	if normal.is_zero_approx():
		return
	GoreProfile.remote_hit(context, point, normal, lethal, hit.region == &"head", hit.region, kind)
