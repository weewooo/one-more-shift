extends Node
## A small ring of moving emitters samples real severed pieces and falling bodies.
## Only the pooled surface stamps remain when an emitter expires.
const TRACKS := 5
const RAYS_PER_TICK := 2
const SAMPLE_AGES := [0.14, 0.32, 0.59, 0.97, 2.2]
const Profile := preload("res://game/fx/gore_profile.gd")
const PACK_AGES := [0.18, 0.60, 1.9]
const CLOSE_AGES := [0.08, 0.19, 0.36, 0.58, 0.94, 1.38, 2.4]
var _tracks: Array[Dictionary] = []
var _cursor := 0
var _decals: DecalPool

func setup(pool: DecalPool) -> void:
	_decals = pool
	set_physics_process(false)

func track(source: Node3D, velocity: Vector3, amount: float, mode_id: StringName = Profile.OFF) -> void:
	for existing in _tracks:
		if (existing.src as WeakRef).get_ref() == source:
			# Preserve age and next sample. Automatic fire must never postpone
			# settling indefinitely or occupy every emitter with one bone.
			existing.heading = velocity
			existing.amount = maxf(existing.amount, amount)
			return
	var ages := PACK_AGES if mode_id == Profile.ZOMBIE else CLOSE_AGES if mode_id == Profile.ARENA else SAMPLE_AGES
	var record := {"src": weakref(source), "heading": velocity, "amount": amount, "ages": ages, "mode": mode_id,
		"age": 0.0, "step": 0, "start": source.global_position}
	var cap := 3 if mode_id == Profile.ZOMBIE else TRACKS
	while _tracks.size() > cap:
		_tracks.pop_front()
	if _tracks.size() < cap:
		_tracks.append(record)
	else:
		_tracks[_cursor % cap] = record
		_cursor = (_cursor + 1) % cap
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	if not is_instance_valid(_decals) or _decals.max_count <= 0 or "decals" in FxPools.skip or FxQuality.gore() < 0.75:
		_tracks.clear()
	var budget := RAYS_PER_TICK
	var crowd_stamp := false
	for i in range(_tracks.size() - 1, -1, -1):
		var record := _tracks[i]
		var src := (record.src as WeakRef).get_ref() as Node3D
		if not src or not src.is_inside_tree() or src.is_queued_for_deletion():
			_tracks.remove_at(i)
			continue
		record.age += dt
		var pack: bool = record.mode == Profile.ZOMBIE
		if budget <= 0 or (pack and crowd_stamp) or record.age < record.ages[record.step]:
			continue
		var point := src.global_position
		var travel: Vector3 = point - record.start
		# A streamed world can shift by a full chunk between two samples.
		# Do not leave a streak aimed along that discontinuity.
		if travel.length_squared() > 144.0:
			travel = Vector3.ZERO
		record.start = point
		record.step += 1
		var settled: bool = record.step >= record.ages.size()
		if settled:
			_tracks.remove_at(i)
		elif travel.length_squared() < 0.025:
			continue
		budget -= 1
		crowd_stamp = crowd_stamp or pack
		var drift: Vector3 = travel if travel.length_squared() > 0.01 else record.heading
		_stamp(src, point, drift, record.amount, settled, record.mode)
	if _tracks.is_empty():
		set_physics_process(false)

func _stamp(source: Node3D, point: Vector3, drift: Vector3, amount: float, settled: bool, mode_id: StringName = Profile.OFF) -> void:
	var space := source.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.12, point + Vector3.DOWN * (0.65 if settled else 2.4), 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or not DecalPool.Liquid.holds(hit.collider):
		return
	var normal: Vector3 = hit.normal
	var axis := drift.slide(normal)
	var size := (0.68 if settled else 0.32) * clampf(amount, 0.65, 1.45)
	if mode_id == Profile.ARENA and settled:
		size *= 1.32
	elif mode_id == Profile.ZOMBIE:
		size *= 0.82
	if settled:
		# A pool grows below the resting body, never under an airborne piece.
		var flow := axis.normalized() if axis.length_squared() > 0.0001 else Vector3.RIGHT
		_decals.liquid.pool(hit.position, normal, size * 0.80)
		_decals.liquid.pool(hit.position + flow.cross(normal) * size * 0.65, normal, size * 0.52, 2.5)
	else:
		_decals.liquid.splash(hit.position, normal, size, axis.normalized() + Vector3.DOWN * 0.7)

## The wipe behind a body that drags itself along. It grows with the body, breaks at corners and gets thinner until the
## body crosses a puddle again. `track` is the caller's record of this body.
const WIPE_LENGTH := 2.6
const WIPE_METRES := 9.0          ## until the trail is dry

static func drag(source: Node3D, decals: DecalPool, track: Dictionary, travel: Vector3) -> void:
	if decals == null or decals.max_count < 8 or "decals" in FxPools.skip or FxQuality.gore() < 0.75:
		return
	var point := source.global_position + Vector3.UP * 0.2
	var hit := source.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 0.9, 1))
	if hit.is_empty() or not DecalPool.Liquid.holds(hit.collider) or travel.slide(hit.normal).length_squared() < 0.0001:
		track.erase("slot")
		return
	var left: float = float(track.get("left", WIPE_METRES)) - travel.length()
	if decals.liquid.wet_at(hit.position):
		left = WIPE_METRES
	track["left"] = left
	if left <= 0.0:
		return
	var from: Vector3 = track.get("from", hit.position - travel)
	var fresh: bool = not track.has("slot") or decals.liquid.recycled(track.stamp) or from.distance_to(hit.position) > WIPE_LENGTH \
			or (hit.position - from).normalized().dot(travel.normalized()) < 0.93
	if fresh:
		from = hit.position - travel.slide(hit.normal) * 1.15
		track["from"] = from
		track["stamp"] = decals.liquid.placed
	track["slot"] = decals.liquid.smear(from, hit.position, hit.normal, lerpf(0.14, 0.42, left / WIPE_METRES), -1 if fresh else int(track.slot))
