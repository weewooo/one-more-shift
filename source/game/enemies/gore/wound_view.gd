class_name WoundView
extends Node
## Shows the wounds of one actor: holes in the skin, the inside behind them, stumps and loose limbs. Reads the model, never
## changes it. Below gore 0.75 nothing comes off and nothing opens to the bone, at 0 nothing shows at all.

const Shapes := preload("res://game/enemies/gore/wound_shapes.gd")
const Chunks := preload("res://game/fx/gore/gore_chunks.gd")
const Bleed := preload("res://game/fx/gore/gore_bleed.gd")
const HOLES := 6
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const FULL := 0.75
const WHOLE_LIMBS := Vector4(9, 9, -9, -9)
const WHOLE_HEAD := Vector4(0, 1, 0, 9)
## zone -> [upper bone, lower bone, end bone, extra length past the end, stump radius upper, stump radius lower]
const LIMBS := {
	&"arm_l": ["LeftArm", "LeftForeArm", "LeftHand", 0.17, 0.039, 0.034],
	&"arm_r": ["RightArm", "RightForeArm", "RightHand", 0.17, 0.039, 0.034],
	&"leg_l": ["LeftUpLeg", "LeftLeg", "LeftFoot", 0.10, 0.067, 0.047],
	&"leg_r": ["RightUpLeg", "RightLeg", "RightFoot", 0.10, 0.067, 0.047],
}
const PART_INDEX := {&"arm_l": 1, &"arm_r": 2, &"leg_l": 3, &"leg_r": 4, &"head": 5}

var host: Node3D
var sk: Skeleton3D
var body: MeshInstance3D
var frame := Transform3D.IDENTITY
var holes: Array[Dictionary] = []
var limbs := WHOLE_LIMBS
var head := WHOLE_HEAD
var interior: MeshInstance3D
var stumps := {}
var _open := false
var _limp := false
var _todo: Array[Mesh] = []
var _seed := 0.0

static func attach(actor: Node3D, rig: Skeleton3D, mesh: MeshInstance3D) -> WoundView:
	var view := actor.get_node_or_null("WoundView") as WoundView
	if view != null or rig == null or mesh == null:
		return view
	view = WoundView.new()
	view.name = "WoundView"
	view.host = actor
	view.sk = rig
	view.body = mesh
	view.frame = WoundSkin.rest_frame(actor, rig)
	view._seed = float(posmod(int(actor.get("equipment_seed")) if actor.get("equipment_seed") is int else hash(actor.position), 97)) * 0.37
	actor.add_child(view)
	return view

func _ready() -> void:
	set_physics_process(false)
	set_process(not _todo.is_empty())
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and settings.has_signal(&"changed"):
		settings.connect(&"changed", func(key: StringName, _v: Variant = null) -> void:
			if key == &"gore":
				_push())

## Build shared meshes and shaders ahead of the first hit.
func warm() -> void:
	_todo.assign([body.mesh] + _parts())
	set_process(true)
	WoundSkin.material_for(_active_material())
	WoundAnatomy.request(sk, frame, _fit())
	stump_mesh()
	Chunks.shape_mesh(Chunks.FLESH)
	Chunks.of(host)

## One mesh per frame, so neither a spawn nor the first hit carries the whole kit.
func _process(_dt: float) -> void:
	if _todo.is_empty():
		if WoundAnatomy.ready_for(sk, _fit()):
			WoundAnatomy.for_rig(sk, frame, _fit())
			set_process(false)
		return
	var mesh := _todo[0]
	WoundSkin.request(mesh, body.skin, sk, frame)
	if WoundSkin.finished(mesh):
		WoundSkin.mesh_for(mesh, body.skin, sk, frame)
		_todo.pop_front()

func _parts() -> Array:
	var own: Array = body.get_meta(&"infected_parts", [])
	return own if not own.is_empty() else preload("res://game/fx/gore_parts.gd").human_parts(host)

func _fit() -> float:
	return float(body.get_meta(&"wound_fit", 1.0))

func _active_material() -> Material:
	return body.material_override if body.material_override != null else body.get_active_material(0)

## Swap to the cuttable twin of the current mesh. False when this body cannot be cut.
func _cuttable() -> bool:
	if _open and WoundSkin._meshes.get(body.mesh) == body.mesh:
		return true
	var mesh := WoundSkin.mesh_for(body.mesh, body.skin, sk, frame)
	var material := WoundSkin.material_for(_active_material())
	if mesh == null or material == null:
		return false
	body.mesh = mesh
	body.material_override = material
	_open = true
	return true

## World position on a moving bone -> rest frame.
func to_rest(point: Vector3, bone: String) -> Vector3:
	var i := sk.find_bone(EnemyRig.P + bone)
	return frame * sk.get_bone_global_rest(i) * ((sk.global_transform * sk.get_bone_global_pose(i)).affine_inverse() * point)

func rest_dir(dir: Vector3, bone: String) -> Vector3:
	var i := sk.find_bone(EnemyRig.P + bone)
	var pose := (sk.global_basis * sk.get_bone_global_pose(i).basis).orthonormalized()
	return ((frame.basis * sk.get_bone_global_rest(i).basis).orthonormalized() * (pose.transposed() * dir)).normalized()

func from_rest(point: Vector3, bone: String) -> Vector3:
	var i := sk.find_bone(EnemyRig.P + bone)
	return sk.global_transform * sk.get_bone_global_pose(i) * (sk.get_bone_global_rest(i).affine_inverse() * (frame.affine_inverse() * point))

func joint(bone: String) -> Vector3:
	return frame * sk.get_bone_global_rest(sk.find_bone(EnemyRig.P + bone)).origin

## Position of the worst hole of a zone on the moving body, or INF.
func hole_point(zone: StringName) -> Vector3:
	var best := {}
	for h in holes:
		if h.zone == zone and (best.is_empty() or h.radius > best.radius):
			best = h
	return from_rest(best.at, best.bone) if not best.is_empty() else Vector3.INF

## event: zone, stage, kind, bone, point, dir and `share` (load over limit) from the model.
func wound(event: Dictionary) -> void:
	if not _cuttable():
		return
	var zone: StringName = event.zone
	var kind: StringName = event.kind
	var at := to_rest(event.point, event.bone)
	var dir := rest_dir(event.dir, event.bone)
	var radius: float = TUNE.zone_radius[zone] * float(TUNE.kind_radius.get(kind, 1.0)) \
			* (TUNE.radius_start + TUNE.radius_growth * minf(1.6, float(event.get("share", 0.5))))
	_add_hole(zone, String(event.bone), at, dir, minf(radius, TUNE.radius_cap[zone]), int(event.stage), kind)
	if event.has("exit"):
		var out := to_rest(event.exit, event.bone)
		_add_hole(zone, String(event.bone), out, -dir, minf(radius * TUNE.exit_scale, TUNE.radius_cap[zone]), int(event.stage), kind)
	if zone == &"head" and int(event.stage) == 3 and kind not in [&"burn", &"shock"]:
		_open_skull(at, float(event.get("share", 1.0)))
	_push()

func _add_hole(zone: StringName, bone: String, at: Vector3, dir: Vector3, radius: float, stage: int, kind: StringName) -> void:
	var look := 1 if kind == &"burn" else (2 if kind == &"shock" else 0)
	var slot := -1
	var nearest := INF
	for i in holes.size():
		var h := holes[i]
		var gap: float = (h.at as Vector3).distance_to(at)
		if h.zone == zone and h.look == look and gap < nearest and (gap < h.radius * TUNE.merge_reach or holes.size() >= HOLES):
			nearest = gap
			slot = i
	if slot >= 0:
		var h := holes[slot]
		h.at = (h.at as Vector3).lerp(at, 0.3)
		h.radius = minf(TUNE.radius_cap[zone], maxf(h.radius, radius) + radius * 0.16)
		h.stage = maxi(h.stage, stage)
		return
	var fresh := {"zone": zone, "bone": bone, "at": at, "dir": dir, "radius": radius, "stage": stage, "look": look}
	if holes.size() < HOLES:
		holes.append(fresh)
		return
	var smallest := 0
	for i in holes.size():
		if holes[i].radius < holes[smallest].radius:
			smallest = i
	holes[smallest] = fresh

## The side of the skull that was hit is gone, the brain stays. A hit below the eyes tears the jaw open instead.
func _open_skull(at: Vector3, share: float) -> void:
	var base := joint("Head")
	var centre := base + Vector3(0, (joint("HeadTop_End").y - base.y) * 0.62, -0.01)
	var out := at - centre
	if out.y < -0.085 or head != WHOLE_HEAD:
		return
	var n := (out.normalized() * 0.72 + Vector3.UP * 0.62).normalized()
	head = Vector4(n.x, n.y, n.z, n.dot(centre) + lerpf(0.050, 0.014, clampf(share - 0.8, 0.0, 1.0)))

func cut_height(zone: StringName, low: bool) -> float:
	var l: Array = LIMBS[zone]
	var a := joint(l[1] if low else l[0])
	var b := joint(l[2] if low else l[1])
	return a.distance_to(b) * (0.20 if low else 0.40)

## Take a limb or the head off. Returns the loose piece, or null when it burst or the budget is full.
func sever(zone: StringName, low: bool, dir: Vector3, force: float, kind: StringName, keep_piece := true) -> RigidBody3D:
	if FxQuality.gore() < FULL or not _cuttable():
		return null
	var piece: RigidBody3D = null
	_retire(zone)
	set_physics_process(true)
	if zone == &"head":
		var y := joint("Head").y + 0.012
		var burst := kind not in [&"slice", &"blast"]
		if keep_piece and not burst:
			head = WHOLE_HEAD
			piece = _loose(zone, "Head", 0.0, 0.24, Vector4(0, 1, 0, y), WHOLE_LIMBS, dir, force)
		var at := sk.to_global(sk.get_bone_global_pose(sk.find_bone(EnemyRig.P + "Head")).origin) + Vector3.UP * 0.09
		head = Vector4(0, 1, 0, y)
		_stump(zone, "Head", 0.012, 0.047, kind)
		if keep_piece and burst:
			Chunks.burst_head(host, at, dir, force)
		elif keep_piece:
			Chunks.scatter(host, at, dir, force, [Chunks.FLESH, Chunks.FLESH, Chunks.SHARD])
	else:
		var l: Array = LIMBS[zone]
		var bone: String = l[1] if low else l[0]
		var length := cut_height(zone, low)
		var rest_cut := joint(bone).lerp(joint(l[2] if low else l[1]), 0.20 if low else 0.40)
		var next := limbs
		match zone:
			&"arm_l": next.x = absf(rest_cut.x)
			&"arm_r": next.y = absf(rest_cut.x)
			&"leg_l": next.z = rest_cut.y
			&"leg_r": next.w = rest_cut.y
		if keep_piece:
			var span := joint(bone).distance_to(joint(l[1])) + joint(l[1]).distance_to(joint(l[2])) + float(l[3])
			piece = _loose(zone, bone, length, span, WHOLE_HEAD, next, dir, force)
		limbs = next
		var stump := _stump(zone, bone, length, float(l[5] if low else l[4]), kind)
		if keep_piece:
			Chunks.scatter(host, stump.global_position, dir, force, [Chunks.FLESH, Chunks.FLESH, Chunks.SHARD])
	_push()
	return piece

## Hitboxes and ragdoll bones of a missing limb must neither stop bullets nor prop up the body.
func _retire(zone: StringName) -> void:
	for bone in gone_bones(zone):
		var box := sk.get_node_or_null("Hit" + bone + "/Hitbox") as Area3D
		if box != null:
			box.set_deferred(&"collision_layer", 0)
			box.remove_from_group(&"aim_target")
		var pb := _ragdoll_bone(bone)
		if pb != null:
			pb.set_deferred(&"collision_layer", 0)
			pb.set_deferred(&"collision_mask", 0)

static func gone_bones(zone: StringName) -> Array[String]:
	var out: Array[String] = []
	if zone == &"head":
		out.append("Head")
	else:
		out.assign((LIMBS[zone] as Array).slice(1, 3))
	return out

func _ragdoll_bone(bone: String) -> PhysicalBone3D:
	var physical := host.get("physical") as EnemyPhysical
	return physical.by_name.get(bone) as PhysicalBone3D if physical != null else null

## Every start of a full or partial simulation switches the limb collisions back on.
func _physics_process(_dt: float) -> void:
	var physical := host.get("physical") as EnemyPhysical
	var now := physical != null and physical.simulating
	if now and not _limp:
		retire_all()
	_limp = now

func retire_all() -> void:
	for zone: StringName in stumps:
		_retire(zone)

static var _stump_mesh: ArrayMesh

static func stump_mesh() -> ArrayMesh:
	if _stump_mesh != null:
		return _stump_mesh
	# Unit radius, +Y out of the body: ragged muscle crown, hanging shreds and a splintered bone.
	var s := Shapes.new()
	s.begin()
	s.smooth(true)
	s.blob(Vector3(0, -0.10, 0), Vector3(1.0, 0.42, 1.0), 9, 18, func(d: Vector3) -> Vector2:
		var a := atan2(d.x, d.z)
		return Vector2(1.0 + 0.10 * sin(a * 5.0 + 0.7) * sin(a * 3.0) + 0.13 * maxf(0.0, d.y) * sin(a * 7.0), lerpf(0.75, 1.0, maxf(0.0, d.y))))
	for i in 5:
		var a := TAU * i / 5.0 + 0.3 * sin(i * 4.1)
		var root := Vector3(sin(a), 0.02, cos(a)) * 0.84
		var hang := 0.30 + 0.42 * absf(sin(i * 2.3))
		s.tissue = Shapes.Tissue.MUSCLE if i % 3 else Shapes.Tissue.FAT
		s.tube([root - Vector3(0, 0.25, 0), root + Vector3(0, hang * 0.5, 0), root * 1.07 + Vector3(0, hang, 0)],
				[Vector2(0.30, 0.16), Vector2(0.21, 0.09), Vector2(0.03, 0.02)], 5)
	s.tissue = Shapes.Tissue.BONE
	s.smooth(false)
	var rows := []
	for k in 4:
		var row := []
		for i in 7:
			var a := TAU * i / 7.0
			var y: float = [-0.2, 0.75, 1.45 + 0.45 * sin(i * 2.6 + 0.4), 0.70][k]
			var r: float = [0.36, 0.31, 0.33, 0.14][k]
			row.append([Vector3(sin(a) * r + 0.06, y, cos(a) * r), 1.0 if k < 3 else 0.35, 0.0])
		rows.append(row)
	s.grid(rows)
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/fx/gore/chunk.gdshader")
	_stump_mesh = s.finish(m)
	return _stump_mesh

func _stump(zone: StringName, bone: String, along: float, radius: float, _kind: StringName) -> Node3D:
	if stumps.has(zone):
		stumps[zone].queue_free()
	var socket := BoneAttachment3D.new()
	socket.name = "Stump_" + zone
	socket.bone_name = EnemyRig.P + bone
	sk.add_child(socket)
	var cap := MeshInstance3D.new()
	cap.mesh = stump_mesh()
	cap.position = Vector3(0, along, 0)
	cap.scale = Vector3.ONE * radius * _fit()
	socket.add_child(cap)
	_track(cap)
	stumps[zone] = socket
	socket.force_update_transform()
	Bleed.spurt(host, cap)
	return cap

func _track(node: MeshInstance3D) -> void:
	node.add_to_group(&"gore_wounds")
	var gear: Variant = host.get("_gear_meshes")
	if gear is Array:
		# Fades out with the corpse.
		gear.append(node)

func _loose(zone: StringName, bone: String, from: float, to: float, head_cut: Vector4, limb_cut: Vector4, dir: Vector3, force: float) -> RigidBody3D:
	var parts := _parts()
	if parts.size() != 6 or not Chunks.room_for_piece(host):
		return null
	var mesh := WoundSkin.mesh_for(parts[PART_INDEX[zone]], body.skin, sk, frame)
	if mesh == null:
		return null
	var i := sk.find_bone(EnemyRig.P + bone)
	var rest := sk.get_bone_global_rest(i)
	var centre := Vector3(0, (from + to) * 0.5, 0)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = body.material_override
	piece.transform = Transform3D(Basis.IDENTITY, -centre) * rest.affine_inverse()
	_uniforms(piece, limb_cut, head_cut, float(1 + WoundModel.ZONES.find(zone)))
	var radius := 0.10 if zone == &"head" else (0.05 if zone in [&"arm_l", &"arm_r"] else 0.075)
	var cap := MeshInstance3D.new()
	cap.mesh = stump_mesh()
	cap.scale = Vector3.ONE * (0.045 if zone == &"head" else float(LIMBS[zone][4]) * 0.92)
	cap.basis = Basis(Vector3.RIGHT, PI).scaled(cap.scale)
	cap.position = Vector3(0, from, 0) - centre
	var pose := sk.global_transform * sk.get_bone_global_pose(i)
	var pb := _ragdoll_bone(bone)
	# A limb that leaves a moving ragdoll keeps its own momentum.
	var carried := pb.linear_velocity if pb != null and (host.physical as EnemyPhysical).simulating else Vector3.ZERO
	return Chunks.add_piece(host, piece, cap, pose * Transform3D(Basis.IDENTITY, centre), radius, to - from, dir, force, carried)

func _uniforms(node: GeometryInstance3D, limb_cut: Vector4, head_cut: Vector4, piece := 0.0) -> void:
	var level := FxQuality.gore()
	for i in HOLES:
		var a := Vector4.ZERO
		var b := Vector4.ZERO
		if i < holes.size() and level > 0.01:
			var h := holes[i]
			var stage := int(h.stage) if level >= FULL else mini(2, h.stage)
			a = Vector4(h.at.x, h.at.y, h.at.z, h.radius * lerpf(0.6, 1.0, clampf(level, 0.0, 1.0)))
			b = Vector4(h.dir.x, h.dir.y, h.dir.z, stage + 10.0 * h.look)
		node.set_instance_shader_parameter("wound_a%d" % i, a)
		node.set_instance_shader_parameter("wound_b%d" % i, b)
	node.set_instance_shader_parameter(&"wound_limbs", limb_cut)
	node.set_instance_shader_parameter(&"wound_head", head_cut)
	node.set_instance_shader_parameter(&"wound_mode", Vector4(piece, clampf(level * 1.4, 0.0, 1.0), 0.0, _seed))

func _push() -> void:
	if not _open or not is_instance_valid(body):
		return
	var full := FxQuality.gore() >= FULL
	var l := limbs if full else WHOLE_LIMBS
	var h := head if full else WHOLE_HEAD
	_uniforms(body, l, h)
	var deep := l != WHOLE_LIMBS or h != WHOLE_HEAD
	for hole in holes:
		deep = deep or (hole.stage >= 2 and hole.look == 0)
	if deep and interior == null:
		var kit := WoundAnatomy.for_rig(sk, frame, _fit())
		interior = MeshInstance3D.new()
		interior.name = "Inside"
		interior.mesh = kit.mesh
		interior.skin = kit.skin
		interior.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sk.add_child(interior)
		interior.skeleton = NodePath("..")
		_track(interior)
	if interior != null:
		interior.visible = deep and FxQuality.gore() > 0.01
		_uniforms(interior, l, h)
	for zone: StringName in stumps:
		stumps[zone].visible = full
