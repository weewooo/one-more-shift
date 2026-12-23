class_name WoundAnatomy
extends RefCounted
## The inside of a body, built once per rig from its rest skeleton: muscle, ribs, spine, pelvis, limb bones, organs, skull
## with jaw and teeth, brain. One surface, one draw call, only shown on an actor with an open wound.
const Shapes := preload("res://game/enemies/gore/wound_shapes.gd")
const T := Shapes.Tissue
static var _cache := {}
static var _material: ShaderMaterial

var s := Shapes.new()
var index := {}
var joints := {}
var arrays := []
var frame: Transform3D
var fit := 1.0

static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://game/fx/gore/anatomy.gdshader")
	return _material

static func _key(rig: Skeleton3D, scale_: float) -> String:
	return "%s|%.2f" % [(rig.get_bone_global_rest(rig.find_bone(EnemyRig.P + "LeftHand")).origin * 1000.0).round(), scale_]

## Models the inside of this rig on a worker thread.
static func request(rig: Skeleton3D, rest: Transform3D, scale_ := 1.0) -> void:
	var key := _key(rig, scale_)
	if _cache.has(key):
		return
	var maker := new()
	maker.frame = rest
	maker.fit = scale_
	# The worker must not touch the scene tree: hand it the joints instead of the skeleton.
	for i in rig.get_bone_count():
		var bone := String(rig.get_bone_name(i)).trim_prefix(EnemyRig.P)
		maker.index[bone] = i
		maker.joints[bone] = rest * rig.get_bone_global_rest(i).origin
	var kit := {"maker": maker, "skin": rig.create_skin_from_rest_transforms()}
	kit["task"] = WorkerThreadPool.add_task(maker._build, false, "wound anatomy")
	_cache[key] = kit

static func ready_for(rig: Skeleton3D, scale_ := 1.0) -> bool:
	var kit: Dictionary = _cache.get(_key(rig, scale_), {})
	return kit.has("mesh") or (kit.has("task") and WorkerThreadPool.is_task_completed(kit.task))

## {mesh, skin} for this rig.
static func for_rig(rig: Skeleton3D, rest: Transform3D, scale_ := 1.0) -> Dictionary:
	request(rig, rest, scale_)
	var kit: Dictionary = _cache[_key(rig, scale_)]
	if not kit.has("mesh"):
		WorkerThreadPool.wait_for_task_completion(kit.task)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kit.maker.arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(0, material())
		kit["mesh"] = mesh
		kit.erase("maker")
	return kit

func joint(bone: String) -> Vector3:
	return joints[bone]

func _pin(bone: String, other := "") -> void:
	s.bones = PackedInt32Array([index[bone], index[other if not other.is_empty() else bone], 0, 0])
	s.zone = 1 + WoundModel.ZONES.find(WoundModel.zone_of(bone))

func _use(tissue: int, shade := 1.0, opens := false) -> void:
	s.tissue = tissue
	s.shade = shade
	s.opens = opens

func _build() -> void:
	s.to_mesh = frame.affine_inverse()
	s.begin(true)
	s.smooth(true)
	_torso()
	_head()
	for side in ["Left", "Right"]:
		_arm(side)
		_leg(side)
	s.st.generate_normals()
	s.st.index()
	arrays = s.st.commit_to_arrays()

func _torso() -> void:
	var hips := joint("Hips")
	var spine := joint("Spine")
	var chest := joint("Spine2")
	var neck := joint("Neck")
	# Muscle wall, opened by deep wounds.
	_use(T.MUSCLE, 1.0, true)
	_pin("Hips", "Spine")
	s.tube([hips + Vector3(0, -0.09, 0), hips + Vector3(0, -0.02, 0), hips.lerp(spine, 0.6), spine + Vector3(0, 0.02, 0)],
			[Vector2(0.095, 0.066) * fit, Vector2(0.128, 0.086) * fit, Vector2(0.116, 0.080) * fit, Vector2(0.112, 0.078) * fit], 16, 0.02)
	_pin("Spine", "Spine2")
	s.tube([spine - Vector3(0, 0.02, 0), spine.lerp(chest, 0.35), spine.lerp(chest, 0.7), chest + Vector3(0, 0.01, 0)],
			[Vector2(0.112, 0.078) * fit, Vector2(0.112, 0.080) * fit, Vector2(0.122, 0.088) * fit, Vector2(0.130, 0.092) * fit], 16, 0.02)
	_pin("Spine2")
	s.tube([chest - Vector3(0, 0.02, 0), chest.lerp(neck, 0.35), chest.lerp(neck, 0.7), neck - Vector3(0, 0.01, 0)],
			[Vector2(0.130, 0.092) * fit, Vector2(0.140, 0.090) * fit, Vector2(0.118, 0.072) * fit, Vector2(0.052, 0.050) * fit], 16, 0.02)
	# Dark cavity behind the ribs.
	_use(T.CAVITY)
	s.blob(chest.lerp(neck, 0.15), Vector3(0.094, 0.150, 0.056) * fit, 8, 12)
	# Rib cage: six chunky pairs from the spine to the breastbone, the lowest reach into the belly.
	s.smooth(false)
	_use(T.BONE)
	var back := Vector3(0, 0, 0.050 * fit)
	for i in 6:
		var y := lerpf(chest.y - 0.135, neck.y - 0.060, i / 5.0)
		var wide := (0.112 - 0.0052 * absf(i - 2.0) * absf(i - 2.0) * 0.6) * fit
		var z := chest.z
		for side: float in [-1.0, 1.0]:
			var path := []
			for k in 7:
				var a := PI * k / 6.0
				var sag := -0.036 * sin(a * 0.5)
				path.append(Vector3(side * wide * sin(a) + side * 0.012, y + sag + 0.03, z + cos(a) * 0.072 * fit))
			var r := []
			for k in 7:
				r.append(Vector2(0.0120, 0.0070))
			s.tube(path, r, 4)
	s.tube([Vector3(0, chest.y - 0.07, chest.z - 0.074 * fit), Vector3(0, chest.y + 0.02, chest.z - 0.078 * fit), Vector3(0, neck.y - 0.06, chest.z - 0.066 * fit)],
			[Vector2(0.014, 0.010), Vector2(0.021, 0.011), Vector2(0.029, 0.012)], 5)
	for side in ["Left", "Right"]:
		var tip := joint(side + "Arm")
		s.tube([Vector3(signf(tip.x) * 0.02, neck.y - 0.045, chest.z - 0.055 * fit), tip.lerp(neck, 0.45) + Vector3(0, -0.005, -0.035), tip + Vector3(-signf(tip.x) * 0.03, 0.012, 0)],
				[Vector2(0.013, 0.013), Vector2(0.010, 0.010), Vector2(0.013, 0.013)], 5)
	# Spine: a knobbed column.
	var column := [["Hips", "Spine", hips, spine], ["Spine", "Spine2", spine, chest], ["Spine2", "Spine2", chest, neck], ["Neck", "Head", neck, joint("Head") + Vector3(0, 0.03, 0)]]
	for part: Array in column:
		_pin(part[0], part[1])
		var path := []
		var r := []
		for k in 9:
			path.append((part[2] as Vector3).lerp(part[3], k / 8.0) + back * (0.35 if part[0] == "Neck" else 0.9))
			r.append(Vector2.ONE * (0.030 if k % 2 == 0 else 0.019))
		s.tube(path, r, 6)
	# Pelvis and bowels.
	_pin("Hips")
	for side: float in [-1.0, 1.0]:
		s.blob(hips + Vector3(side * 0.062, 0.004, 0.012), Vector3(0.052, 0.066, 0.036) * fit, 5, 7,
				func(d: Vector3) -> Vector2: return Vector2(1.0 + 0.22 * d.y - 0.25 * maxf(0.0, -d.z), 1.0))
	s.smooth(true)
	_pin("Spine")
	_use(T.CAVITY)
	s.blob(hips.lerp(chest, 0.42), Vector3(0.084, 0.100, 0.046) * fit, 6, 10)
	_use(T.GUT)
	var coil := []
	var thick := []
	for k in 30:
		var t := k / 29.0
		var row := t * 3.0
		var swing := sin(row * PI) * 0.066 * fit
		coil.append(Vector3(swing, lerpf(hips.y - 0.01, chest.y - 0.15, t), hips.z - (0.040 + 0.012 * cos(row * TAU)) * fit))
		thick.append(Vector2.ONE * (0.0245 + 0.003 * sin(k * 1.9)))
	s.tube(coil, thick, 7)

func _limb(bone: String, from: Vector3, to: Vector3, meat: Array, marrow: float, twin := 0.0) -> void:
	_pin(bone)
	_use(T.MUSCLE, 1.0, true)
	var path := []
	var r := []
	for k in meat.size():
		path.append(from.lerp(to, k / float(meat.size() - 1)))
		r.append(Vector2.ONE * float(meat[k]) * fit)
	s.tube(path, r, 11, 0.045)
	_use(T.BONE)
	s.smooth(false)
	var side := Vector3(0, 0, twin) if absf((to - from).normalized().y) < 0.7 else Vector3(twin, 0, 0)
	for n: float in ([-1.0, 1.0] if twin > 0.0 else [0.0]):
		var shaft := []
		var w := []
		for k in 7:
			var t := k / 6.0
			shaft.append(from.lerp(to, lerpf(-0.02, 1.0, t)) + side * n)
			w.append(Vector2.ONE * marrow * (1.0 + 0.75 * pow(absf(t * 2.0 - 1.0), 3.0)))
		s.tube(shaft, w, 6)
	s.smooth(true)

func _arm(side: String) -> void:
	var a := joint(side + "Arm")
	var b := joint(side + "ForeArm")
	var c := joint(side + "Hand")
	_limb(side + "Arm", a, b, [0.036, 0.040, 0.038, 0.034, 0.031], 0.0145)
	_limb(side + "ForeArm", b, c, [0.030, 0.034, 0.030, 0.024, 0.020], 0.0092, 0.0110)

func _leg(side: String) -> void:
	var a := joint(side + "UpLeg")
	var b := joint(side + "Leg")
	var c := joint(side + "Foot")
	_limb(side + "UpLeg", a, b, [0.066, 0.068, 0.061, 0.052, 0.044], 0.0200)
	_limb(side + "Leg", b, c, [0.042, 0.047, 0.042, 0.031, 0.025], 0.0140, 0.0150)

func _head() -> void:
	var base := joint("Head")
	var top := joint("HeadTop_End")
	var tall := top.y - base.y
	var k := clampf(tall / 0.20, 0.8, 1.25) * fit
	var c := Vector3(base.x, base.y + tall * 0.56, base.z - 0.010)
	_pin("Neck", "Head")
	_use(T.MUSCLE, 1.0, true)
	var neck := joint("Neck")
	s.tube([neck - Vector3(0, 0.03, 0), neck.lerp(base, 0.5), base + Vector3(0, 0.03, 0)],
			[Vector2(0.047, 0.047) * fit, Vector2(0.043, 0.045) * fit, Vector2(0.046, 0.050) * fit], 12, 0.03)
	_pin("Head")
	s.blob(c, Vector3(0.071, 0.098, 0.086) * k, 10, 14, func(d: Vector3) -> Vector2:
		return Vector2(1.0 - 0.20 * smoothstep(-0.35, -0.9, d.y), 1.0))
	_use(T.BONE)
	s.smooth(false)
	s.blob(c + Vector3(0, 0.010, 0) * k, Vector3(0.0665, 0.088, 0.081) * k, 12, 18, func(d: Vector3) -> Vector2:
		var socket := maxf(0.0, 1.0 - minf(d.distance_to(Vector3(0.40, -0.06, -0.91)), d.distance_to(Vector3(-0.40, -0.06, -0.91))) / 0.42)
		var nose := maxf(0.0, 1.0 - Vector2(d.x * 1.7, d.y + 0.40).length() / 0.22) if d.z < 0.0 else 0.0
		var cheek := maxf(0.0, 1.0 - minf(d.distance_to(Vector3(0.63, -0.36, -0.69)), d.distance_to(Vector3(-0.63, -0.36, -0.69))) / 0.35)
		var jaw := smoothstep(-0.48, -0.85, d.y)
		var hole := maxf(smoothstep(0.0, 0.45, socket), smoothstep(0.0, 0.4, nose))
		return Vector2(1.0 - 0.36 * hole + 0.075 * cheek - 0.17 * jaw, 1.0 - 0.90 * hole))
	# Eyes, teeth and lower jaw.
	for side: float in [-1.0, 1.0]:
		_use(T.BONE, 0.95)
		s.blob(c + Vector3(side * 0.028, 0.009, -0.046) * k, Vector3.ONE * 0.0125 * k, 7, 9)
		_use(T.BONE)
		s.tube([c + Vector3(side * 0.055, -0.018, 0.004) * k, c + Vector3(side * 0.053, -0.062, -0.006) * k, c + Vector3(side * 0.036, -0.088, -0.046) * k, c + Vector3(side * 0.004, -0.094, -0.074) * k],
				[Vector2(0.010, 0.016) * k, Vector2(0.011, 0.016) * k, Vector2(0.011, 0.013) * k, Vector2(0.012, 0.014) * k], 5)
	s.blob(c + Vector3(0, -0.045, -0.041) * k, Vector3(0.034, 0.023, 0.030) * k, 7, 10)
	s.smooth(false)
	for row in 2:
		for i in 10:
			var a := (i - 4.5) * 0.235
			var p := c + Vector3(sin(a) * 0.036, -0.0665 if row == 0 else -0.0785, -0.036 - cos(a) * 0.040) * k
			s.block(p, Vector3(0.0034, 0.0054, 0.0026) * k, Basis(Vector3.UP, -a))
	s.smooth(true)
	# Two halves of a folded brain.
	_use(T.BRAIN)
	for side: float in [-1.0, 1.0]:
		s.blob(c + Vector3(side * 0.0245, 0.034, 0.013) * k, Vector3(0.030, 0.042, 0.055) * k, 12, 16, func(d: Vector3) -> Vector2:
			return Vector2(1.0 + 0.055 * sin(d.z * 15.0 + d.y * 7.0) * sin(d.y * 13.0 + d.x * 6.0), 1.0))
