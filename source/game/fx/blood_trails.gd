extends Node
## A small ring of moving emitters samples real severed pieces and falling bodies.
## Only the pooled surface stamps remain when an emitter expires.
const TRACKS := 5
const RAYS_PER_TICK := 2
const SAMPLE_AGES := [0.14, 0.32, 0.59, 0.97, 1.46]
const Profile := preload("res://game/fx/gore_profile.gd")
const PACK_AGES := [0.18, 0.53, 1.08]
const CLOSE_AGES := [0.08, 0.19, 0.36, 0.58, 0.94, 1.38, 1.92]
const Flow := preload("res://game/fx/blood_flow.gd")
var _tracks: Array[Dictionary] = []
var _cursor := 0
var _decals: DecalPool
var _flow := Flow.new()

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
	if hit.is_empty() or FxSurface.of(hit.collider) == &"glass":
		return
	var normal: Vector3 = hit.normal
	var axis := drift.slide(normal)
	var size := (0.68 if settled else 0.32) * clampf(amount, 0.65, 1.45)
	if mode_id == Profile.ARENA and settled:
		size *= 1.32
	elif mode_id == Profile.ZOMBIE:
		size *= 0.82
	var mark := _decals.add("blood", hit.position + normal * 0.008, normal, size)
	if not mark:
		return
	_flow.cancel(mark)
	if axis.length_squared() > 0.0001:
		mark.basis = Basis.looking_at(axis, normal)
	if settled:
		# A dark pool blooms below the resting body, never under an airborne piece.
		mark.modulate = Color(mark.modulate * 0.82, 1.0)
		_flow.settle(mark, size, normal, _decals.placed)
	else:
		var length := clampf(1.65 + drift.length() * 0.24, 1.65, 2.8) if mode_id in [Profile.ENDLESS, Profile.PUSH, Profile.DAILY] else 1.65
		mark.size = Vector3(size * 0.58, 0.085, size * length)
		mark.texture_albedo = FxTextures.blood("cast", _decals.placed)

## One long wipe behind a body that drags itself along the floor.
static func smear(source: Node3D, decals: DecalPool, point: Vector3, travel: Vector3) -> void:
	if decals == null or decals.max_count < 8 or "decals" in FxPools.skip or FxQuality.gore() < 0.75:
		return
	var hit := source.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 0.9, 1))
	if hit.is_empty() or FxSurface.of(hit.collider) == &"glass" or travel.slide(hit.normal).length_squared() < 0.0001:
		return
	var mark := decals.add("blood", hit.position - travel * 0.5 + hit.normal * 0.008, hit.normal, 0.3)
	if mark != null:
		mark.basis = Basis.looking_at(-travel.slide(hit.normal), hit.normal)
		mark.size = Vector3(0.30, 0.085, travel.length() * 2.1)
		mark.texture_albedo = FxTextures.blood("cast", decals.placed)
