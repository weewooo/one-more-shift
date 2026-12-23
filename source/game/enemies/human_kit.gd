extends RefCounted
## Role gear as one additional skinned surface on the soldier mesh, using the existing kit-ID material.
## Original faceted pieces from blender/oms_enemies. Each role has his own outline: packs, hoods, pauldrons, capes.
## No accessory nodes. Switching to the severed mesh drops this surface too.
enum Cut { SCOUT, RADIO, FLANKER, BREACHER, GRENADIER, RUSHER, MARKSMAN, HEAVY, SENTINEL, SHIELD, BRUTE }
const GEAR := [
	preload("res://assets/characters/oms_gear/scout.res"), preload("res://assets/characters/oms_gear/radio.res"),
	preload("res://assets/characters/oms_gear/flanker.res"), preload("res://assets/characters/oms_gear/breacher.res"),
	preload("res://assets/characters/oms_gear/grenadier.res"), preload("res://assets/characters/oms_gear/rusher.res"),
	preload("res://assets/characters/oms_gear/marksman.res"), preload("res://assets/characters/oms_gear/heavy.res"),
	preload("res://assets/characters/oms_gear/sentinel.res"), preload("res://assets/characters/oms_gear/shield_bearer.res"),
	preload("res://assets/characters/oms_gear/brute.res"),
]
const LENSES := [preload("res://assets/characters/oms_gear/lens_operator.res"), preload("res://assets/characters/oms_gear/lens_masked.res")]
const MASKED := preload("res://assets/characters/art02/masked_kit.res")
## Bone order of the baked pieces, see NAMES in blender/oms_husks/sculpt.py.
const BONES := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "LeftUpLeg", "LeftLeg",
		"LeftFoot", "LeftToeBase", "RightShoulder", "RightArm", "RightForeArm", "RightHand", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
static var _sets := {}

static func cut(role: StringName, seed_index: int) -> int:
	match role:
		&"heavy": return Cut.HEAVY
		&"sentinel": return Cut.SENTINEL
		&"shield": return Cut.SHIELD
		&"brute": return Cut.BRUTE
		&"rusher": return Cut.RUSHER
		&"flanker": return Cut.FLANKER
		&"marksman": return Cut.MARKSMAN
		&"shotgunner": return Cut.BREACHER
		&"grenadier": return Cut.GRENADIER
		_: return posmod(seed_index, 2)

static func dress(original: ArrayMesh, body: MeshInstance3D, rig: Skeleton3D, style: int) -> ArrayMesh:
	if rig == null or body.skin == null:
		return original
	# Two base meshes and one entry per cut. No session or seed in the key.
	var masked := original == MASKED
	var key := Vector2i(int(masked), style)
	if not _sets.has(key):
		_sets[key] = _build(original, body.skin, rig, [GEAR[style]] if style == Cut.BRUTE else [GEAR[style], LENSES[int(masked)]])
	return _sets[key]

static func _build(original: ArrayMesh, skin: Skin, rig: Skeleton3D, pieces: Array) -> ArrayMesh:
	var binds := {}
	for i in skin.get_bind_count():
		var bone := String(skin.get_bind_name(i))
		if bone.is_empty() and skin.get_bind_bone(i) >= 0:
			bone = String(rig.get_bone_name(skin.get_bind_bone(i)))
		binds[bone.replace(":", "_").trim_prefix("mixamorig_")] = i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece: ArrayMesh in pieces:
		var a := piece.surface_get_arrays(0)
		var slots: PackedInt32Array = a[Mesh.ARRAY_BONES]
		for i in range(0, slots.size(), 4):
			if not binds.has(BONES[slots[i]]):
				return original
			slots[i] = binds[BONES[slots[i]]]
		a[Mesh.ARRAY_BONES] = slots
		var bound := ArrayMesh.new()
		bound.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		st.append_from(bound, 0, Transform3D.IDENTITY)
	var result := original.duplicate(false) as ArrayMesh
	st.commit(result)
	return result
