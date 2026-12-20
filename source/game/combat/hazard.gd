class_name Hazard
extends EnvHazard
## Spike wall (API unchanged: `Hazard.new()`, `hazard_type`, `size`; spikes point along +Z, collision box = `size`).
## The carrier retracts after one capture. Fixed forged hooks hold the victim until normal
## corpse cleanup. Repeated throws during the reset hit an ordinary rigid surface.

const Profiles := preload("res://game/world/hazards/trap_profiles.gd")
const TILE := "res://assets/models/hazards/spike_tile.glb"
const TILE_DEPTH := 0.55   ## plate back to spike tips in the tile (m)

@export var size := Vector3(8.0, 3.2, 0.9)
@export_range(0.7, 1.0, 0.05) var cooldown := 0.85
var cooldown_left := 0.0
var _carrier: MultiMeshInstance3D
var _indicator: StandardMaterial3D
var _blocked := {}
static var _hooks: ArrayMesh

func _init() -> void:
	hazard_type = "spikes"

func accepts_throw(origin: Vector3) -> bool:
	return is_armed() and super.accepts_throw(origin)

func throw_point(origin: Vector3) -> Vector3:
	# Leave the lateral position open along long banks of spikes.
	var point := to_local(origin)
	var half := size * 0.46
	return to_global(Vector3(clampf(point.x, -half.x, half.x), 0.0, size.z * 0.5 + 0.1))

func _build() -> void:
	add_box_shape(size, Vector3.ZERO)
	if kill_zone_size == Vector3.ZERO:   # tips + a little air in front: grazing ragdolls still get skewered
		kill_zone_size = Vector3(size.x, size.y, 0.5)
		kill_zone_offset = Vector3(0, 0, size.z * 0.5)
	feedback_radius = 0.65
	var mesh := tile_mesh()
	if mesh == null:
		return
	var cols := maxi(1, roundi(size.x))
	var rows := maxi(1, roundi(size.y))
	var sx := size.x / cols
	var sy := size.y / rows
	var sz := size.z / TILE_DEPTH
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = cols * rows
	var i := 0
	for cx in cols:
		for ry in rows:
			var b := Basis.from_scale(Vector3(sx, sy, sz))
			if (cx + ry) % 2 == 1:
				b = Basis(Vector3.BACK, PI) * b
			var pos := Vector3((cx + 0.5) * sx - size.x * 0.5, (ry + 0.5) * sy - size.y * 0.5, -size.z * 0.5 + 0.05 * sz)
			multi.set_instance_transform(i, Transform3D(b, pos))
			i += 1
	_carrier = MultiMeshInstance3D.new()
	_carrier.name = "Spikes"
	_carrier.multimesh = multi
	add_child(_carrier)
	if _hooks == null:
		_hooks = Profiles.new().hook_tile()
	var fixed := MultiMeshInstance3D.new()
	fixed.name = "ForgedHooks"
	fixed.multimesh = MultiMesh.new()
	fixed.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	fixed.multimesh.mesh = _hooks
	fixed.multimesh.instance_count = cols * rows
	for k in multi.instance_count:
		fixed.multimesh.set_instance_transform(k, multi.get_instance_transform(k))
	add_child(fixed)
	var profile := Profiles.new()
	for side in [-1, 1]:
		profile.plate(Vector3(0, side * size.y * 0.47, -size.z * 0.29),
				Vector3(size.x * 0.94, 0.045, 0.046), &"emit_amber", 0.009)
	var rails := MeshInstance3D.new()
	rails.name = "ArmedRails"
	rails.mesh = profile.mesh()
	_indicator = HazardMats.get_mat(&"emit_amber").duplicate() as StandardMaterial3D
	rails.set_surface_override_material(0, _indicator)
	add_child(rails)

static var _tile: Mesh
static func tile_mesh() -> Mesh:
	if _tile == null:
		var ps := load(TILE) as PackedScene
		if ps == null:
			return null
		var root := ps.instantiate()
		var mis := root.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			_tile = HazardMats.baked((mis[0] as MeshInstance3D).mesh)
		root.free()
	return _tile

func is_armed() -> bool:
	return active and cooldown_left <= 0.0

func _active_changed(_enabled: bool) -> void:
	if _chevrons:
		_chevrons.visible = is_armed()
	if not is_armed() and is_in_group(&"hazard"):
		remove_from_group(&"hazard")
	if _indicator:
		_indicator.emission_energy_multiplier = 1.5 if is_armed() else 0.08

func _physics_process(dt: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - dt)
		var t := cooldown - cooldown_left
		var stroke := smoothstep(0.0, 0.11, t) * smoothstep(0.0, 0.16, cooldown_left)
		var travel := 0.77 * stroke
		if _carrier:
			_carrier.transform = Transform3D(Basis.from_scale(Vector3(1, 1, 1.0 - travel)),
					Vector3.FORWARD * size.z * 0.5 * travel)
		if is_armed():
			add_to_group(&"hazard")
			_active_changed(true)
			HazardKit.sfx(self, global_position, "hazard_press_hiss", -12.0, 0.02)
	if not active:
		_blocked.clear()
		return
	if not has_contacts():
		_blocked.clear()
		return
	# A body that hit the plate during the reset must first leave it. Waiting against a
	# retracting plate can never convert the previous throw into a delayed free kill.
	var still_touching := {}
	for entry in zone_targets():
		var t := entry[0] as Node
		var id := t.get_instance_id()
		if not is_armed() or _blocked.has(id):
			still_touching[id] = true
		elif kills_unlaunched or Launch.is_launched(t):
			try_kill(t, entry[1])
	_blocked = still_touching

func try_kill(target: Node, point: Vector3, extra: Array = []) -> bool:
	if not is_armed() or not is_instance_valid(target) or _blocked.has(target.get_instance_id()):
		return false
	if not (kills_unlaunched or Launch.is_launched(target)):
		return false
	var p := to_local(point)
	if p.z < -0.02 or p.z > size.z * 0.5 + 0.55:
		return false
	if absf(p.x) > size.x * 0.5 + 0.25 or absf(p.y) > size.y * 0.5 + 0.25:
		return false
	return super.try_kill(target, _tip(point), extra)

func _tip(point: Vector3) -> Vector3:
	var h := size * 0.5
	var p := to_local(point).clamp(-h, h)
	p.z = h.z
	return to_global(p)

func _nearest_point(p: Vector3) -> Vector3:
	var l := to_local(p)
	return to_global(l.clamp(-size * 0.5, size * 0.5))

func _on_kill(target: Node, info: Dictionary) -> void:
	cooldown_left = cooldown
	_active_changed(false)
	var p := _tip(info.get("point", global_position))
	var normal := global_basis.z.normalized()
	HazardKit.sfx(self, p, "hazard_impale" if FxQuality.gore() > 0.01 else "hazard_press_slam", -2.0)
	if not bool(FxQuality.read_setting(&"flash_reduction")):
		HazardKit.fx(get_tree(), "spark", p, normal, 0.6)
	if is_instance_valid(target) and target.has_method("pin_to_surface"):
		var local_hit := to_local(p)
		if not _catch(target, local_hit):
			# Some victims finish entering simulation after the damage signal.
			# Retry the attachment once, without replaying damage or feedback.
			_retry_catch.call_deferred(weakref(target), local_hit)
		return
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.15

func _retry_catch(victim: WeakRef, local_hit: Vector3) -> void:
	var actor := victim.get_ref() as Node
	if is_inside_tree() and is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion():
		_catch(actor, local_hit)

func _catch(actor: Node, local_hit: Vector3) -> bool:
	var point := to_global(local_hit)
	if not bool(actor.call("pin_to_surface", self, point, global_basis.z.normalized(), minf(size.z * 0.1, 0.07))):
		return false
	# A fixed keeper remains at the measured contact while the surrounding
	# tines retract. This visual part has no collider and dies with the victim.
	var keeper := MeshInstance3D.new()
	keeper.name = "CaughtBarb"
	var profile := Profiles.new()
	profile.shaft(Vector3.FORWARD * size.z * 0.94, Vector3.ZERO, 0.029, &"steel", 8)
	profile.shaft(Vector3.FORWARD * 0.024, Vector3.UP * 0.046, 0.018, &"galv", 6)
	keeper.mesh = profile.mesh()
	keeper.position = local_hit
	add_child(keeper)
	actor.tree_exiting.connect(keeper.queue_free, CONNECT_ONE_SHOT)
	return true
