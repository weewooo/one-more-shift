extends RefCounted
## One additional skinned surface, using the existing kit-ID material.
## No accessory nodes. Switching to the severed mesh drops this surface too.
static var _sets := {}
var _binds := {}
var _st := SurfaceTool.new()

static func cut(role: StringName, seed_index: int) -> int:
	match role:
		&"heavy", &"sentinel": return 3
		&"rusher", &"flanker": return 0 if seed_index % 2 == 0 else 1
		&"marksman": return 1
		&"shotgunner", &"grenadier": return 2 + posmod(seed_index, 2)
		_: return posmod(seed_index, 4)

static func dress(original: ArrayMesh, body: MeshInstance3D, rig: Skeleton3D, style: int) -> ArrayMesh:
	if rig == null or body.skin == null:
		return original
	# Two base meshes x four cuts. No role, session or seed in the key.
	var key := Vector2i(int(original == preload("res://assets/characters/art02/masked_kit.res")), style)
	if not _sets.has(key):
		var maker := new()
		_sets[key] = maker._build(original, body.skin, rig, style)
	return _sets[key]

func _build(original: ArrayMesh, skin: Skin, rig: Skeleton3D, style: int) -> ArrayMesh:
	for i in skin.get_bind_count():
		var bone := String(skin.get_bind_name(i))
		if bone.is_empty() and skin.get_bind_bone(i) >= 0:
			bone = String(rig.get_bone_name(skin.get_bind_bone(i)))
		_binds[bone.replace(":", "_").trim_prefix("mixamorig_")] = i
	for name in ["Spine2", "Spine1", "Head", "LeftArm", "RightArm"]:
		if not _binds.has(name):
			return original
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_smooth_group(-1)
	_st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
	# Both human kits are authored in metres, T pose, towards -Z.
	var broad := style >= 2
	var collar_y := 1.49 if style == 1 else 1.465
	_pin("Spine2")
	_form(Vector3(0, collar_y, 0.028), Vector3(0.157 if broad else 0.132, 0.068 if style == 0 else 0.114, 0.148), 8, 0.83)
	if broad:
		# Tapered carriers, high yoke and asymmetric utility pouches.
		_form(Vector3(0, 1.334, 0.008), Vector3(0.214, 0.233, 0.156), 2, 0.92)
		_form(Vector3(0, 1.396, 0.01), Vector3(0.223, 0.046, 0.161), 9, 0.97)
		_form(Vector3(-0.141, 1.358, -0.119), Vector3(0.042, 0.115, 0.041), 7)
		_pin("Spine1")
		for i in 3:
			var p := Vector3((i - 1) * 0.093, 1.203, -0.137)
			_form(p, Vector3(0.049, 0.137, 0.055), 3)
			_form(p + Vector3(0, 0.034, -0.006), Vector3(0.05, 0.037, 0.057), 9)
	else:
		# Light scout with a sloped rig strap or a spotter with rain brim.
		_form(Vector3(0, 1.325, -0.135), Vector3(0.036, 0.4, 0.031), 3, 0.95, 0.78)
		_pin("Head")
		if style == 1:
			_form(Vector3(0, 1.708, -0.048), Vector3(0.18, 0.027, 0.207), 6, 0.79)
			_form(Vector3(0, 1.746, -0.035), Vector3(0.131, 0.086, 0.158), 6, 0.67)
		else:
			_form(Vector3(0, 1.71, -0.147), Vector3(0.124, 0.023, 0.093), 6)
	for side: int in [-1, 1]:
		_pin("RightArm" if side > 0 else "LeftArm")
		var sleeve := Vector3(side * 0.29, 1.41, 0.038)
		var radius := 0.101 if style == 3 else (0.092 if broad else 0.076)
		var span := 0.222 if broad else 0.14
		_form(sleeve, Vector3(radius, span, radius), 9 if style == 3 else 0, 0.81, side * PI * 0.5)
		_form(sleeve + Vector3.RIGHT * side * span * 0.34, Vector3(radius, 0.037, radius), 0, 1.0, side * PI * 0.5)
	_st.generate_normals()
	_st.generate_tangents()
	_st.index()
	var result := original.duplicate(false) as ArrayMesh
	_st.commit(result)
	return result

func _pin(name: String) -> void:
	_st.set_bones(PackedInt32Array([_binds[name], 0, 0, 0]))

## Faceted tapered octagonal garment. Vertex colours encode the same kit
## channels as the uniform atlas. Supply planar UVs per face for tangents.
func _form(at: Vector3, size: Vector3, channel: int, taper := 1.0, roll := 0.0) -> void:
	var basis := Basis(Vector3.BACK, roll)
	var bottom := at - basis.y * size.y * 0.5
	var top := at + basis.y * size.y * 0.5
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for i in 8:
		var theta := (i + 0.5) * TAU / 8.0
		var r := basis * Vector3(cos(theta) * size.x, 0, sin(theta) * size.z)
		lo.append(bottom + r)
		hi.append(top + r * taper)
	_st.set_color(Color(channel / 15.0, absf(at.x) / 0.9, 1.0 if at.x > 0 else 0.0))
	for i in 8:
		var j := (i + 1) % 8
		_tri(lo[i], lo[j], hi[j])
		_tri(lo[i], hi[j], hi[i])
		_tri(top, hi[i], hi[j])
		_tri(bottom, lo[j], lo[i])

func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	_st.set_uv(Vector2(0.24, 0.24))
	_st.add_vertex(a)
	_st.set_uv(Vector2(0.27, 0.24))
	_st.add_vertex(b)
	_st.set_uv(Vector2(0.25, 0.27))
	_st.add_vertex(c)
