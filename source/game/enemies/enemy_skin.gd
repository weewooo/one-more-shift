class_name EnemySkin
extends RefCounted
## GP-2.3 enemy look: picks the kit-ID skin (operator / masked, assets/characters/art02/*_kit.res) and a per-role field
## kit palette for game/enemies/field_kit.gdshader. Roles read by kit colour, armband and bulk, not by a glow:
## rifleman olive + coyote carrier + yellow band, rusher dark urban + red band, marksman desert + blue band,
## shotgunner brown + black carrier + orange band, flanker grey urban + teal band, grenadier masked olive + amber band,
## heavy masked charcoal with bulky steel plates and a separate steel helmet shell (no armband).

const MESH := {
	"mercenary.glb": preload("res://assets/characters/art02/operator_kit.res"),
	"mercenary_b.glb": preload("res://assets/characters/art02/masked_kit.res"),
}
const TEX := {
	"mercenary.glb": ["res://assets/characters/mercenary_mercenary_0_albedo.png", "res://assets/characters/mercenary_mercenary_0_mr.png",
			"res://assets/characters/mercenary_mercenary_0_normal.png"],
	"mercenary_b.glb": ["res://assets/characters/mercenary_b_mercenary_0_albedo.png", "res://assets/characters/mercenary_b_mercenary_0_mr.png",
			"res://assets/characters/mercenary_b_mercenary_0_normal.png"],
}
const BASE := {
	"c_top": Color("b9ad86"), "c_top2": Color("918765"), "c_pants": Color("898064"), "c_vest": Color("574d3d"),
	"c_pouch": Color("363937"), "c_glove": Color("393e47"), "c_boot": Color("282e32"), "c_helmet": Color("474b40"),
	"c_gear": Color("303b44"), "c_face": Color("454844"), "c_pad": Color("424844"), "c_accent": Color("c59338"),
	"accent": 1.0, "band": Vector2(0.32, 0.42), "camo": 0.12, "detail": 0.08, "vest_metal": 0.0, "bulk": 0.0, "hide_ids": Vector2(-1, -1),
}
const ROLE := {
	&"infected_runner": {"c_top": Color("503447"), "c_top2": Color("754040"), "c_vest": Color("382238"),
		"c_face": Color("cda286"), "c_gear": Color("be4354"), "c_glove": Color("b55c58"),
		"c_helmet": Color("63333b"), "c_pants": Color("403748"), "accent": 0.0, "camo": 0.62},
	&"infected": {"c_top": Color("72977d"), "c_top2": Color("45534a"), "c_vest": Color("5b3634"),
		"c_face": Color("b6ca8b"), "c_gear": Color("963e30"), "c_glove": Color("9aae69"),
		"c_helmet": Color("657951"), "c_pants": Color("4a4b41"), "accent": 0.0, "camo": 0.82},
	&"infected_elite": {"c_top": Color("9b4930"), "c_top2": Color("572127"), "c_vest": Color("612f25"),
		"c_face": Color("ba6135"), "c_gear": Color("f49e35"), "c_glove": Color("be6247"),
		"c_helmet": Color("762a24"), "c_pants": Color("382c33"), "accent": 0.0, "bulk": 0.042},
	&"rifleman": {},
	&"sentinel": {"c_top": Color("718798"), "c_top2": Color("41596b"), "c_pants": Color("344453"),
		"c_vest": Color("3d4b56"), "c_accent": Color("fff4d1"), "band": Vector2(0.26, 0.46)},
	&"rusher": {"c_top": Color("929b9b"), "c_top2": Color("697478"), "c_pants": Color("576066"), "c_vest": Color("474e51"),
			"c_pouch": Color("2a3036"), "c_helmet": Color("41474d"), "c_accent": Color("ac432e")},
	&"marksman": {"c_top": Color("c8b491"), "c_top2": Color("a99270"), "c_pants": Color("97886a"), "c_vest": Color("5e503c"),
			"c_pouch": Color("423f34"), "c_helmet": Color("565143"), "c_accent": Color("436d89")},
	&"shotgunner": {"c_top": Color("b89b78"), "c_top2": Color("926e50"), "c_pants": Color("76624e"), "c_vest": Color("414342"),
			"c_pouch": Color("353430"), "c_helmet": Color("514e43"), "c_accent": Color("b8612b")},
	&"flanker": {"c_top": Color("a7afa5"), "c_top2": Color("838c87"), "c_pants": Color("747d78"), "c_vest": Color("414c46"),
			"c_pouch": Color("2c3634"), "c_helmet": Color("434e50"), "c_accent": Color("357c73")},
	&"grenadier": {"c_top": Color("b3a878"), "c_top2": Color("736b4f"), "c_pants": Color("817958"), "c_vest": Color("554e3e"),
			"c_pouch": Color("393b34"), "c_helmet": Color("484c3c"), "c_face": Color("333a3c"), "c_accent": Color("b98131"),
			"band": Vector2(0.34, 0.44)},
	&"heavy": {"c_top": Color("8d9794"), "c_top2": Color("687270"), "c_pants": Color("545e61"), "c_vest": Color("4a585e"),
			"c_pouch": Color("292f33"), "c_face": Color("303738"), "accent": 0.0, "vest_metal": 0.25, "bulk": 0.028},
	&"shield": {"c_top": Color("59666a"), "c_top2": Color("414d51"), "c_pants": Color("363f43"), "c_vest": Color("2f393e"),
			"c_pouch": Color("232b2f"), "c_helmet": Color("2d373b"), "c_accent": Color("a87c30")},
	&"brute": {"c_top": Color("6b6459"), "c_top2": Color("4f4a42"), "c_pants": Color("4a463f"), "c_vest": Color("6a6353"),
			"c_pouch": Color("39372f"), "c_helmet": Color("4a463b"), "c_accent": Color("b0472f"), "accent": 0.0},
}
## Ballistic shield of the bearer, a prop of its own: origin at the grip, front towards -Z, 0.70 x 1.20 m.
## Hold it with the left hand at SHIELD_GRIP (actor space). Freed as a rigid body it needs one box, SHIELD_BOX at SHIELD_CENTRE.
const SHIELD_GRIP := Vector3(-0.10, 1.06, -0.46)
const SHIELD_BOX := Vector3(0.68, 1.18, 0.10)
const SHIELD_CENTRE := Vector3(0, 0.01, -0.09)
static func shield() -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.name = "Shield"
	prop.mesh = preload("res://assets/characters/oms_gear/shield.res")
	if not _cache.has("shield"):
		var m := ShaderMaterial.new()
		m.shader = painted("res://assets/materials/enemy_infected.gdshader")
		paint(m, 0.3)      # steel: brush strokes, no folds
		_cache["shield"] = m
	prop.material_override = _cache["shield"]
	return prop

const LENS := Color("e8664a")   ## hostile soldiers share one lens colour, roles differ by outline and armband
const PLATE := preload("res://assets/characters/art02/heavy_plate.res")
const Garments := preload("res://game/enemies/human_kit.gd")
static var _cache := {}
static var _shell: StandardMaterial3D

## Swap `mesh` to the kit skin of `model_path` and give it the role material. Returns false for unknown models.
static func apply(mesh: MeshInstance3D, model_path: String, role: StringName, has_shell: bool, guard_seed := -1) -> bool:
	var f := model_path.get_file()
	if mesh == null or not MESH.has(f):
		return false
	var sk := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	var index := guard_seed
	if index < 0 and not String(role).begins_with("infected"):
		var actor := mesh.get_parent()
		while actor != null and not actor.is_in_group(&"enemy"):
			actor = actor.get_parent()
		if actor != null and actor.get("equipment_seed") is int:
			index = int(actor.get("equipment_seed"))
	var style := Garments.cut(role, index) if index >= 0 else -1
	mesh.mesh = Garments.dress(MESH[f], mesh, sk, style) if style >= 0 else MESH[f]
	mesh.material_override = material(f, role, has_shell, style, guard_seed >= 0)
	var old := sk.get_node_or_null("HeavyPlate") if sk != null else null
	if old != null and role != &"heavy":    # pooled models change role
		old.free()
	if role == &"heavy" and sk != null and old == null:
		# armour bulk: a rigid steel plate carrier over the chest (the masked skin has none of its own)
		var att := BoneAttachment3D.new()
		att.name = "HeavyPlate"
		att.bone_name = "mixamorig_Spine2"
		sk.add_child(att)
		var plate := MeshInstance3D.new()
		plate.mesh = PLATE
		plate.scale = Vector3(1.13, 1.06, 1.2)
		plate.material_override = material("mercenary.glb", &"heavy")
		att.add_child(plate)
	return true

## Both enemy shaders take their brush strokes from the shared kit. Without the kit they stay plain.
const PAINT := "res://game/fx/painted/painted_character.gdshaderinc"
const PAINT_KIT := "res://game/fx/painted/painted_mats.gd"
static var _painted := {}
static func painted(path: String) -> Shader:
	if not _painted.has(path):
		var shader := load(path) as Shader
		if ResourceLoader.exists(PAINT):
			var code := shader.code.replace("//#PAINT_KIT", '#include "%s"' % PAINT)
			shader = Shader.new()
			shader.code = code.replace("//#PAINT_USE", "return pt_dress(c, metres / 3.0, cloth_share);")
		_painted[path] = shader
	return _painted[path]

static func paint(m: ShaderMaterial, strength := 0.9) -> void:
	if ResourceLoader.exists(PAINT_KIT):
		(load(PAINT_KIT) as Script).call(&"dress", m, 5.0, strength)

static func apply_guard(body: Node3D, role: StringName, seed_index: int) -> void:
	var mesh := body.find_child("Mercenary", true, false) as MeshInstance3D
	if mesh != null:
		apply(mesh, "mercenary.glb", role, false, seed_index)

static func material(model_file: String, role: StringName, has_shell := false, style := -1, guard := false) -> ShaderMaterial:
	var key := "%s|%s|%s|%d|%s" % [model_file, role, has_shell, style, guard]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = painted("res://game/enemies/field_kit.gdshader")
	paint(m)
	var tex: Array = TEX[model_file]
	m.set_shader_parameter(&"albedo_tex", load(tex[0]))
	m.set_shader_parameter(&"normal_tex", load(tex[2]))
	var p := BASE.duplicate()
	p.merge(ROLE.get(role, {}), true)
	match style:
		Garments.Cut.RADIO:
			p.c_top2 = (p.c_top2 as Color).darkened(0.18)
			p.band = Vector2(0.29, 0.36)
	if guard:
		p.c_accent = Color("eb6538")
		p.accent = 1.0
		p.band = Vector2(0.26, 0.46)
	if has_shell and model_file == "mercenary_b.glb":
		p["hide_ids"] = Vector2(10, -1)
	# Dark, calm bodies: the armband, the role mark and the lenses are the only bright spots.
	for k in ["c_top", "c_top2", "c_pants"]:
		p[k] = (p[k] as Color).darkened(0.14)
	p["c_lens"] = LENS
	for k in p:
		m.set_shader_parameter(StringName(k), p[k])   # Color -> source_color vec3 (sRGB to linear)
	_cache[key] = m
	return m

## Separate steel shell for helmeted roles: painted steel, scuffed, clearly not part of the cloth.
static func shell_material() -> StandardMaterial3D:
	if _shell == null:
		_shell = StandardMaterial3D.new()
		_shell.albedo_color = Color("444e52")
		_shell.metallic = 0.14
		_shell.roughness = 0.74
	return _shell

## The world and the first-person model share the same steel and polymer surfaces.
## Keep the animation pivot independent of the grip position on each imported model.
const GUNS := {
	&"dmr": preload("res://assets/models/oms_arsenal/dmr.glb"),
	&"lmg": preload("res://assets/models/oms_arsenal/lmg.glb"),
	&"carbine": preload("res://assets/models/oms_carbine/carbine.glb"),
	&"revolver": preload("res://assets/models/weapons/revolver.glb"),
	&"ar": preload("res://assets/models/weapons_v2/ar_v2.glb"),
	&"smg": preload("res://assets/models/weapons_v2/smg_v2.glb"),
	&"pump": preload("res://assets/models/weapons_v2/pump_v2.glb"),
	&"sniper": preload("res://assets/models/weapons/sniper.glb"),
	&"midge": preload("res://assets/models/oms_guns/midge.glb"),
	&"splitter": preload("res://assets/models/oms_guns/splitter.glb"),
	&"ridgeback": preload("res://assets/models/oms_guns/ridgeback.glb"),
	&"tacker": preload("res://assets/models/oms_guns/tacker.glb"),
}
# Position the trigger between the index knuckles. The right middle knuckle
# sits at (0, 0.04, 0). The palm wraps around the grip from the right.
const GRIP_OFFSET := {
	&"dmr": Vector3(-0.021, 0.026, -0.012),
	&"lmg": Vector3(-0.021, 0.026, -0.012),
	&"carbine": Vector3(-0.021, 0.026, -0.012),
	&"revolver": Vector3(-0.021, 0.030, 0.012),
	&"ar": Vector3(-0.021, 0.026, -0.012),
	&"smg": Vector3(-0.021, 0.017, 0.030),
	&"pump": Vector3(-0.021, 0.068, -0.038),
	&"sniper": Vector3(-0.021, 0.031, 0.029),
	&"midge": Vector3(-0.021, 0.028, 0.008),
	&"splitter": Vector3(-0.021, 0.030, 0.010),
	&"ridgeback": Vector3(-0.021, 0.030, 0.004),
	&"tacker": Vector3(-0.021, 0.028, 0.006),
}
# Shoulder joint to trigger hand and trigger hand to support hand, in metres.
# The supporting palm clears the magazine and rests on the ribbed pump.
const STOCK_REACH := {&"ar": 0.353, &"smg": 0.283, &"pump": 0.353, &"sniper": 0.425, &"dmr": 0.353, &"lmg": 0.353, &"carbine": 0.353, &"revolver": 0.455,
	&"midge": 0.455, &"splitter": 0.42, &"ridgeback": 0.33, &"tacker": 0.31}
const SUPPORT_REACH := {&"ar": 0.304, &"smg": 0.239, &"pump": 0.328, &"sniper": 0.250, &"dmr": 0.304, &"lmg": 0.304, &"carbine": 0.304, &"revolver": 0.045,
	&"midge": 0.048, &"splitter": 0.15, &"ridgeback": 0.24, &"tacker": 0.21}
static var _distant := {}
static var _knife: ArrayMesh

const Finishes := preload("res://game/weapons/weapon_finishes.gd")
const Mods := preload("res://game/weapons/attachment_catalog.gd")
const Mods3D := preload("res://game/weapons/attachment_visuals.gd")
static var _finishes := {}

## Reuse the first-person palette on standard world materials without sharing the camera shader.
static func _finish(label: String) -> StandardMaterial3D:
	if _finishes.has(label):
		return _finishes[label]
	var values := Finishes.for_surface(label)
	if values.is_empty():
		return null
	var mat := StandardMaterial3D.new()
	mat.albedo_color = values[0]
	mat.metallic = values[1]
	mat.roughness = values[2]
	_finishes[label] = mat
	return mat

# The authored sniper has a shared atlas. Merge its static world parts once
# while keeping the fitted scope and its glass, without the dot or iron sights.
static var _rifle_body: ArrayMesh
static var _scope: ArrayMesh

static func _build_sniper(mount: Node3D) -> void:
	if _rifle_body == null:
		var frame := SurfaceTool.new()
		var optic := SurfaceTool.new()
		var glass := SurfaceTool.new()
		for builder: SurfaceTool in [frame, optic, glass]:
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in mount.get_children():
			if not p is MeshInstance3D or p.name in [&"RedDot", &"IronFront", &"IronRear"]:
				continue
			var part := p as MeshInstance3D
			var builder := optic if p.name in [&"Scope", &"ScopeMount"] else frame
			builder.append_from(part.mesh, 0, part.transform)
			builder.set_material(part.mesh.surface_get_material(0))
			if p.name == &"Scope":
				for lens in p.get_children():
					if lens is MeshInstance3D:
						glass.append_from(lens.mesh, 0, part.transform * lens.transform)
						glass.set_material(lens.mesh.surface_get_material(0))
		_rifle_body = frame.commit()
		_scope = optic.commit()
		glass.commit(_scope)
	for p in mount.get_children():
		if p is MeshInstance3D:
			p.free()
	for label in [&"Body", &"Scope"]:
		var part := MeshInstance3D.new()
		part.name = label
		part.mesh = _rifle_body if label == &"Body" else _scope
		mount.add_child(part)

static func gun(id: StringName, attachment_ids: Array = []) -> Node3D:
	var gear := (GUNS.get(id, GUNS[&"ar"]) as PackedScene).instantiate() as Node3D
	var selected := Mods.sanitize(id, attachment_ids)
	gear.set_meta(&"weapon_id", id)
	gear.set_meta(&"attachment_ids", selected)
	var muzzle := gear.find_child("Muzzle", true, false) as Node3D
	var mount := muzzle.get_parent() as Node3D
	if id == &"sniper":
		_build_sniper(mount)
	elif id == &"revolver":
		# The world sidearm uses iron sights. Remove the nested optic and hidden cylinder rounds.
		mount.get_node("RedDotSight").free()
		for round_node in mount.get_node("Cylinder").get_children():
			round_node.free()
	for shell in gear.find_children("Shell?", "MeshInstance3D", true, false):
		shell.free()   # sits inside the closed barrels
	var offset: Vector3 = GRIP_OFFSET.get(id, GRIP_OFFSET[&"ar"])
	var barrel_end := muzzle.position.z
	var fitted: Node3D
	if not selected.is_empty():
		fitted = Mods3D.fit(gear, id, selected)
	# Fitted muzzles change the world flash endpoint. Cache their actual length
	# separately so one actor cannot change the silhouette of another.
	var added := maxf(0.0, barrel_end - muzzle.position.z)
	var key := "%s@%d" % [id, roundi(added * 1000.0)]
	if not _distant.has(key):
		_distant[key] = _silhouette(id, muzzle.position, _finish("Polymer"), added)
	var far := MeshInstance3D.new()
	far.name = "DistantWeapon"
	far.mesh = _distant[key]
	far.visibility_range_begin = 26.0
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(far)
	# Body, magazine, pump and trigger share a local origin. Cull every piece and
	# the proxy against one centre, even when the actor enters a streamed room.
	var bounds := far.get_aabb()
	for part in mount.get_children():
		if part is MeshInstance3D:
			bounds = bounds.merge(part.get_aabb())
	if fitted != null:
		# Attachments are authored in the same model coordinates as the unshifted
		# gun, even when the imported weapon has an extra GLB root.
		if fitted.get_parent() != mount:
			fitted.position += offset
		for piece in fitted.get_children():
			var mesh := piece as MeshInstance3D
			mesh.custom_aabb = mesh.transform.affine_inverse() * bounds
			mesh.visibility_range_end = far.visibility_range_begin
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.lod_bias = 0.55
	far.custom_aabb = bounds
	for part in mount.get_children():
		# Move the muzzle and sight markers with the entire assembly. Keep the warning
		# glint independent of the distance switch so a marksman still telegraphs.
		if part is Node3D:
			part.position += offset
		if part is MeshInstance3D and part != far:
			part.custom_aabb = bounds
			part.visibility_range_end = far.visibility_range_begin
			part.lod_bias = 0.55
			for surface in part.mesh.get_surface_count():
				var source := part.mesh.surface_get_material(surface) as Material
				if source and id != &"sniper":
					part.set_surface_override_material(surface, _finish(source.resource_name))
	return gear

## One cached surface per weapon past the detail range. The muzzle and butt stay at
## their original endpoints. Stock, fore-end and magazine keep their side profile.
static func _silhouette(id: StringName, muzzle: Vector3, polymer: Material, added := 0.0) -> ArrayMesh:
	var smg := id == &"smg"
	var pump := id == &"pump"
	var sniper := id == &"sniper"
	var heel := 0.368 if sniper else (0.333 if pump else (0.195 if smg else 0.307))
	var grip := 0.0 if sniper else (0.058 if pump else (-0.01 if smg else 0.035))
	var y := muzzle.y
	var parts := [
		[Vector3(0.048, 0.075, 0.28), Vector3(0, y - 0.01, grip - 0.10), 0.0],
		[Vector3(0.044, 0.063, heel - grip), Vector3(0, y - 0.027, (heel + grip) * 0.5), 0.13],
		[Vector3(0.045, 0.122, 0.035), Vector3(0, y - 0.053, heel - 0.0175), 0.0],
		[Vector3(0.036, 0.11, 0.047), Vector3(0, y - 0.092, grip + 0.012), -0.22],
	]
	if id == &"revolver":
		parts = [
			[Vector3(0.048, 0.065, 0.118), Vector3(0, y - 0.021, -0.063), 0.0],
			[Vector3(0.036, 0.114, 0.049), Vector3(0, 0.008, 0.004), -0.22],
			[Vector3(0.032, 0.042, 0.058), Vector3(0, y - 0.006, -0.14), 0.0],
		]
	elif sniper:
		parts.append([Vector3(0.042, 0.069, 0.225), Vector3(0, 0.097, -0.282), 0.0])
		parts.append([Vector3(0.039, 0.079, 0.158), Vector3(0, 0.077, -0.119), 0.0])
		parts.append([Vector3(0.04, 0.035, 0.163), Vector3(0, 0.171, -0.072), 0.0])
	elif pump:
		parts.append([Vector3(0.059, 0.06, 0.20), Vector3(0, 0.024, -0.31), 0.0])
		parts.append([Vector3(0.028, 0.028, 0.36), Vector3(0, 0.031, -0.335), 0.0])
	else:
		var end := 0.318 if smg else 0.528
		parts.append([Vector3(0.052, 0.064, end - 0.19), Vector3(0, y - 0.005, -(end + 0.19) * 0.5), 0.0])
		parts.append([Vector3(0.034, 0.187, 0.065), Vector3(0, -0.014, -0.193 if smg else -0.15), 0.08])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var block := BoxMesh.new()
	for p in parts:
		block.size = p[0]
		st.append_from(block, 0, Transform3D(Basis(Vector3.RIGHT, p[2]), p[1]))
	var tube := CylinderMesh.new()
	tube.top_radius = 0.014
	tube.bottom_radius = 0.014
	tube.radial_segments = 8
	tube.rings = 0
	tube.height = -muzzle.z - 0.16
	st.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), muzzle + Vector3.BACK * tube.height * 0.5))
	if added > 0.001:
		tube.height = added
		tube.top_radius = 0.021
		tube.bottom_radius = 0.021
		st.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), muzzle + Vector3.BACK * added * 0.5))
	if sniper:
		tube.height = 0.46
		tube.top_radius = 0.024
		tube.bottom_radius = 0.024
		st.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.195, -0.09)))
		tube.height = 0.084
		tube.top_radius = 0.035
		tube.bottom_radius = 0.035
		st.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.195, -0.279)))
	st.set_material(polymer)
	return st.commit()

## A shared drop-point blade with a bevel on each face, a guard and a tapered grip.
static func knife() -> ArrayMesh:
	if _knife != null:
		return _knife
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := [Vector3(-0.016, 0.08, 0), Vector3(-0.004, 0.08, 0.0035), Vector3(0.014, 0.08, 0.002),
			Vector3(0.014, 0.08, -0.002), Vector3(-0.004, 0.08, -0.0035)]
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		var c := a + Vector3.UP * 0.123
		var d := b + Vector3.UP * 0.123
		for point in [a, c, d, a, d, b, c, Vector3(0, 0.26, 0), d]:
			steel.add_vertex(point)
	steel.generate_normals()
	steel.set_material(_finish("Machined edges"))
	_knife = steel.commit()
	var handle := SurfaceTool.new()
	handle.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := CylinderMesh.new()
	shape.radial_segments = 10
	shape.rings = 0
	shape.top_radius = 0.017
	shape.bottom_radius = 0.014
	shape.height = 0.11
	handle.append_from(shape, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)))
	shape.top_radius = 0.027
	shape.bottom_radius = 0.027
	shape.height = 0.008
	handle.append_from(shape, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, 0.6)), Vector3(0, 0.083, 0)))
	handle.set_material(_finish("Rubber"))
	handle.commit(_knife)
	return _knife
