class_name ViewMaterials
extends RefCounted
## Converts the materials of an imported weapon model to viewmodel.gdshader ShaderMaterials (own FOV, no wall clipping),
## keeping its albedo / ORM / normal textures. Vertices move in the shader, so culling margin is widened and shadows are off.
## Every material made here is registered so ViewmodelLight can push the local ambient / minimum fill into all of them.

const SHADER := preload("res://game/weapons/viewmodel.gdshader")
const Finishes = preload("res://game/weapons/weapon_finishes.gd")
const STEEL_GRAIN := preload("res://assets/textures/pbr/steel/rough.jpg")
const POLYMER_GRAIN := preload("res://assets/textures/pbr/rubber/rough.jpg")
const LAYER := 1 << 10        ## render layer 11 = viewmodel (ViewmodelLightTuning.layer); world lights reach all layers

static var _live: Array[WeakRef] = []

static func register(m: ShaderMaterial) -> ShaderMaterial:
	_live.append(weakref(m))
	return m

## Ambient radiance (linear) and albedo share added as emission for every live viewmodel material.
static func set_lighting(ambient: Color, min_fill: float) -> void:
	var amb := Vector3(ambient.r, ambient.g, ambient.b)
	var i := _live.size() - 1
	while i >= 0:
		var m := _live[i].get_ref() as ShaderMaterial
		if m == null:
			_live.remove_at(i)
		else:
			m.set_shader_parameter(&"vm_ambient", amb)
			m.set_shader_parameter(&"vm_fill", min_fill)
		i -= 1

static func live_count() -> int:
	return _live.size()

## Linear reflectance scales keep matte metal faces distinct from cut edges and dark polymer.
const LONG_GUN_FINISH := {
	"Blue steel": 0.34, "Phosphate": 0.50, "Machined edges": 0.67, "Polymer": 0.79, "Rubber": 0.95,
}
const RIFLE_BLUING := {
	&"Barrel": 0.32, &"Receiver": 0.26, &"Bolt": 0.54, &"GuardFloorplate": 0.35, &"Rail": 0.24,
	&"ScopeMount": 0.34, &"Scope": 0.16, &"ScopeLensFront": 0.09, &"ScopeLensRear": 0.09,
	&"IronRear": 0.17, &"IronFront": 0.21, &"Trigger": 0.47,
}
const REVOLVER_BLUING := {
	&"Barrel": 0.28, &"Frame": 0.23, &"Cylinder": 0.39, &"Rib": 0.13, &"TriggerGuard": 0.28,
	&"Latch": 0.52, &"Screws": 0.77, &"Sideplate": 0.33, &"Hammer": 0.32, &"RearSight": 0.12,
	&"FrontBand": 0.43, &"BreechCollar": 0.34, &"Underlug": 0.36, &"FlatRib": 0.39,
	&"Dovetail": 0.46, &"Carrier": 0.56, &"Hood": 0.39, &"HoodFoot": 0.41,
	&"Crane": 0.43, &"CraneInset": 0.27, &"RecoilShield": 0.33, &"IndexBand": 0.18,
	&"Saddle": 0.30, &"Wing-1": 0.48, &"Wing1": 0.48, &"Spur": 0.44, &"ThumbCatch": 0.31,
	&"ExtractorRod": 0.42, &"RodGuard": 0.29,
}

## Workbench previews supply their own lighting and opt out of the global viewmodel list.
static func convert_tree(root: Node, out: Array[ShaderMaterial], tints := {}, revolver := false, live := true) -> void:
	revolver = revolver or root.name == &"revolver" or root.name == &"Revolver"
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		mi.layers = LAYER
		for i in mi.mesh.get_surface_count():
			if mi.has_meta(&"reflex_surface"):
				var window := mi.mesh.surface_get_material(i) as ShaderMaterial
				out.append(window)
				mi.set_surface_override_material(i, window)
				continue
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src != null:
				var sm := from_standard(src, tints, live)
				var optic := mi.get_parent() != null and mi.get_parent().name == &"RedDot"
				if not revolver and src.albedo_texture == null:
					var finish_name := src.resource_name.replace("_", " ")
					if LONG_GUN_FINISH.has(finish_name):
						sm.set_shader_parameter(&"bluing", LONG_GUN_FINISH[finish_name])
						sm.set_shader_parameter(&"metal_sheen", 0.065)
				var grade := REVOLVER_BLUING if revolver or optic else RIFLE_BLUING
				if grade.has(mi.name):
					sm.set_shader_parameter(&"bluing", grade[mi.name])
					sm.set_shader_parameter(&"metal_sheen", 0.055)
				out.append(sm)
				mi.set_surface_override_material(i, sm)
	for c in root.get_children():
		convert_tree(c, out, tints, revolver, live)

static func from_standard(src: StandardMaterial3D, tints := {}, live := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo", src.albedo_color)
	m.set_shader_parameter(&"metallic", src.metallic)
	m.set_shader_parameter(&"roughness", src.roughness)
	# Use the same named surface values in the loadout, in first person and on enemies.
	var finish := Finishes.for_surface(src.resource_name)
	if src.albedo_texture == null and not finish.is_empty():
		m.set_shader_parameter(&"albedo", finish[0])
		m.set_shader_parameter(&"metallic", finish[1])
		m.set_shader_parameter(&"roughness", finish[2])
		m.set_shader_parameter(&"metal_grade", 0.0)
		if src.resource_name.replace("_", " ") != "Witness paint":
			var steel := float(finish[1]) > 0.25
			m.set_shader_parameter(&"finish_map", STEEL_GRAIN if steel else POLYMER_GRAIN)
			m.set_shader_parameter(&"finish_scale", 2.5 if steel else 3.5)
	if src.albedo_texture != null:
		m.set_shader_parameter(&"use_albedo_tex", true)
		m.set_shader_parameter(&"albedo_tex", src.albedo_texture)
		if src.albedo_texture.resource_path.ends_with("/ar_Material_baseColor.png"):
			m.set_shader_parameter(&"ar_magazine", true)
	var orm: Texture2D = src.metallic_texture if src.metallic_texture != null else src.roughness_texture
	if orm != null:
		# The revolver and bolt-action rifle have a painted atlas. Preserve their wood and brass.
		var blued: Color = Finishes.MATERIALS["Blue steel"][0]
		blued = blued.srgb_to_linear()
		m.set_shader_parameter(&"steel_tone", Vector3(blued.r, blued.g, blued.b))
		m.set_shader_parameter(&"use_orm_tex", true)
		m.set_shader_parameter(&"orm_tex", orm)
		# no base colour but a metal mask: wood where non-metal, gunmetal where metal (e.g. the pump receiver + stock)
		if src.albedo_texture == null:
			m.set_shader_parameter(&"split_by_metal", true)
	if src.normal_enabled and src.normal_texture != null:
		m.set_shader_parameter(&"use_normal_tex", true)
		m.set_shader_parameter(&"normal_tex", src.normal_texture)
	if src.emission_enabled:
		m.set_shader_parameter(&"emission_color", src.emission)
		m.set_shader_parameter(&"emission_energy", 4.0)
	if tints.has(src.resource_name):
		m.set_shader_parameter(&"albedo", tints[src.resource_name][0])
		m.set_shader_parameter(&"metallic", src.metallic * float(tints[src.resource_name][1]))
	return register(m) if live else m

static func solid(color: Color, metal := 0.0, rough := 0.6, emissive := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo", color)
	m.set_shader_parameter(&"metallic", metal)
	m.set_shader_parameter(&"roughness", rough)
	if emissive:
		m.set_shader_parameter(&"emission_color", color)
		m.set_shader_parameter(&"emission_energy", 4.0)
	return register(m)
