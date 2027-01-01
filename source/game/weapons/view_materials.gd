class_name ViewMaterials
extends RefCounted
## Converts the materials of an imported weapon model to viewmodel.gdshader ShaderMaterials (own FOV, no wall clipping),
## and sorts every surface into one of five slots (body, furniture, accent, metal, sight) that a WeaponSkin can recolour.
## Vertices move in the shader, so culling margin is widened and shadows are off.
## Every material made here is registered so ViewmodelLight can push the local ambient / minimum fill into all of them.

const SHADER := preload("res://game/weapons/viewmodel.gdshader")
const Finishes = preload("res://game/weapons/weapon_finishes.gd")
const STEEL_STROKES := preload("res://assets/textures/painted/painted_steel.png")
const GRIP_STROKES := preload("res://assets/textures/painted/leather.png")
const CLOTH_STROKES := preload("res://assets/textures/painted/cloth.png")
const LAYER := 1 << 10        ## render layer 11 = viewmodel (ViewmodelLightTuning.layer); world lights reach all layers

static var _live: Array[WeakRef] = []
static var _lit := Vector3.INF        ## what they were last given
static var _lit_fill := 0.0

static func register(m: ShaderMaterial) -> ShaderMaterial:
	_live.append(weakref(m))
	_lit = Vector3.INF
	return m

## Ambient radiance (linear) and albedo share added as emission for every live viewmodel material.
static func set_lighting(ambient: Color, min_fill: float) -> void:
	var amb := Vector3(ambient.r, ambient.g, ambient.b)
	# Every changed value makes the graphics card take over the whole material again. A new one starts with the light of the moment.
	if amb.distance_squared_to(_lit) < 1e-6 and absf(min_fill - _lit_fill) < 0.001:
		return
	_lit = amb
	_lit_fill = min_fill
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

## Slot -> darkening of the shared finish in first person, painted strokes, their size in metres and strength, edge wear.
## The old rifle is the standard for every weapon: near-black, quiet, one small accent.
const SLOTS := {
	&"body": [0.35, STEEL_STROKES, 0.45, 0.75, 0.65],
	&"furniture": [0.88, STEEL_STROKES, 0.36, 0.75, 0.55],
	&"accent": [0.62, STEEL_STROKES, 0.45, 0.30, 0.0],
	&"metal": [0.60, STEEL_STROKES, 0.45, 0.45, 0.0],
	&"sight": [0.36, STEEL_STROKES, 0.45, 0.50, 0.40],
}
const EDGE := Color("56616b")
## Parts generated in code still carry the surface names of weapon_finishes.gd: slot and tone against the slot colour.
const NAMED := {
	"Blue steel": [&"body", 1.0], "Phosphate": [&"body", 0.92], "Machined edges": [&"metal", 1.0],
	"Polymer": [&"furniture", 0.98], "Rubber": [&"furniture", 0.98], "Witness paint": [&"accent", 1.0],
}
const OPTICS := [&"RedDot", &"RedDotSight", &"Holo", &"Scope", &"ScopeMount"]

## Workbench previews supply their own lighting and opt out of the global viewmodel list.
## Surfaces of the same slot and tone share one material, so a weapon needs few state changes.
static func convert_tree(root: Node, out: Array[ShaderMaterial], tints := {}, _revolver := false, live := true, skin: WeaponSkin = null) -> void:
	_convert(root, out, tints, live, false, {})
	if skin != null:
		dress(out, skin)

static func _convert(root: Node, out: Array[ShaderMaterial], tints: Dictionary, live: bool, optic: bool, shared: Dictionary) -> void:
	optic = optic or root.name in OPTICS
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
				var key := [src.resource_name, src.albedo_color, src.albedo_texture, optic]
				# Glow and glass stay on their own: the survival receivers recolour theirs.
				var known := SLOTS.has(StringName(src.resource_name)) or NAMED.has(src.resource_name.replace("_", " "))
				if not known or not shared.has(key):
					shared[key] = from_standard(src, tints, live, optic)
					out.append(shared[key])
				mi.set_surface_override_material(i, shared[key])
	for c in root.get_children():
		_convert(c, out, tints, live, optic, shared)

static func from_standard(src: StandardMaterial3D, tints := {}, live := true, optic := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo", src.albedo_color)
	m.set_shader_parameter(&"metallic", src.metallic)
	m.set_shader_parameter(&"roughness", src.roughness)
	var slot := StringName(src.resource_name)
	var named: Array = NAMED.get(src.resource_name.replace("_", " "), [])
	if SLOTS.has(slot):
		m.set_shader_parameter(&"slot_mesh", true)
		_slot(m, slot, 1.0)
	elif not named.is_empty():
		# Use the same named surface values in the loadout, in first person and on enemies.
		var finish := Finishes.for_surface(src.resource_name)
		m.set_shader_parameter(&"albedo", finish[0])
		m.set_shader_parameter(&"metallic", finish[1])
		m.set_shader_parameter(&"roughness", finish[2])
		slot = named[0]
		if optic and slot in [&"body", &"furniture"]:
			_slot(m, &"sight", 1.0)
		else:
			_slot(m, slot, named[1])
	elif src.resource_name == "brass":
		m.set_shader_parameter(&"slot_mesh", true)
		paint(m, STEEL_STROKES, 0.45, 0.3)
	if src.albedo_texture != null:
		m.set_shader_parameter(&"use_albedo_tex", true)
		m.set_shader_parameter(&"albedo_tex", src.albedo_texture)
	if src.emission_enabled:
		m.set_shader_parameter(&"emission_color", src.emission)
		m.set_shader_parameter(&"emission_energy", 4.0)
	if tints.has(src.resource_name):
		m.set_shader_parameter(&"albedo", tints[src.resource_name][0])
		m.set_shader_parameter(&"metallic", src.metallic * float(tints[src.resource_name][1]))
	return register(m) if live else m

static func _slot(m: ShaderMaterial, slot: StringName, tone: float) -> void:
	var row: Array = SLOTS[slot]
	m.set_meta(&"slot", slot)
	m.set_shader_parameter(&"bluing", row[0] * tone)
	m.set_shader_parameter(&"metal_sheen", 0.065)
	paint(m, row[1], row[2], row[3])
	m.set_shader_parameter(&"wear", row[4])
	m.set_shader_parameter(&"wear_color", EDGE)

## Strokes of the shared painted kit on any viewmodel material.
static func paint(m: ShaderMaterial, strokes: Texture2D, tile: float, strength: float) -> ShaderMaterial:
	m.set_shader_parameter(&"finish_map", strokes)
	m.set_shader_parameter(&"finish_tile", tile)
	m.set_shader_parameter(&"finish_strength", strength)
	return m

## Puts a skin on materials made by convert_tree. Glass, glow, brass and the arms have no slot and stay as they are.
static func dress(mats: Array[ShaderMaterial], skin: WeaponSkin) -> void:
	for m in mats:
		if not m.has_meta(&"slot"):
			continue
		var slot: StringName = m.get_meta(&"slot")
		var tone := skin.colour(slot)
		if tone.a > 0.0:
			# Palette colours are real surface colours, so the stock darkening goes. Generated parts keep their share of it.
			var part := float(m.get_shader_parameter(&"bluing")) / float(SLOTS[slot][0])
			m.set_shader_parameter(&"albedo", Color(tone, 1.0))
			m.set_shader_parameter(&"bluing", minf(part, 1.0))
			if slot != &"metal":
				m.set_shader_parameter(&"metallic", 0.05)
			m.set_shader_parameter(&"roughness", clampf(float(m.get_shader_parameter(&"roughness")) - skin.gloss, 0.42, 0.95))
		if skin.pattern != null and slot in skin.pattern_slots:
			m.set_shader_parameter(&"pattern_map", skin.pattern)
			m.set_shader_parameter(&"pattern", 1.0)
			m.set_shader_parameter(&"pattern_tile", skin.pattern_size)
			for layer: StringName in [&"pattern_a", &"pattern_b", &"pattern_c"]:
				m.set_shader_parameter(layer, skin.get(layer))
		m.set_shader_parameter(&"finish_strength", skin.strokes)
		if slot not in [&"metal", &"accent"]:
			m.set_shader_parameter(&"wear", skin.wear)
			m.set_shader_parameter(&"wear_color", skin.wear_color)

static var _world := {}

## The same skin on a gun in the world (partner, pickup): palette only, one shared material per slot, no pattern.
static func dress_world(root: Node, skin: WeaponSkin) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null or not SLOTS.has(StringName(src.resource_name)):
				continue
			var tone := skin.colour(StringName(src.resource_name))
			if tone.a <= 0.0:
				continue
			var key := [skin, src]
			if not _world.has(key):
				var painted := src.duplicate() as StandardMaterial3D
				painted.albedo_color = Color(tone, 1.0)
				_world[key] = painted
			mi.set_surface_override_material(i, _world[key])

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
