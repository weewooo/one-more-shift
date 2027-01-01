extends RefCounted
## Every surface of the game's shared materials, drawn once before play (docs/PERFORMANCE.md C7). The graphics driver builds a
## pipeline per combination of shader, render state, vertex layout and kind of node. One that is missing in the middle of a hall
## costs 0.1 to 2 s with an empty driver cache, which is what every player has after an update.
## tests/smoke_pipelines.tscn builds all rooms and fails when one brings a combination this stage does not have.

const InfectedSkin := preload("res://game/enemies/infected_skin.gd")
const LAYOUTS := [
	Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL,                                   # ChunkBase: vbox, vcyl, prisms
	Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TEX_UV,
	Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT,
	Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV,      # BoxMesh, kits
	Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR,
	Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV,
]
const LAYOUT_BITS := 0x1f              ## vertex, normal, tangent, colour, uv
## Shaders of effects and hand-held models that no registry lists. Render state and vertex inputs come from the shader alone.
const SHADERS := ["res://game/world/props/hazard_barrel.gdshader", "res://game/world/props/prop_paint.gdshader",
	"res://game/world/dress/foliage_flat.gdshader", "res://game/world/industrial.gdshader", "res://game/fx/painted/painted_uv.gdshader"]
const STATE: Array[StringName] = [&"transparency", &"blend_mode", &"cull_mode", &"depth_draw_mode", &"no_depth_test", &"shading_mode", &"diffuse_mode",
	&"specular_mode", &"vertex_color_use_as_albedo", &"emission_enabled", &"normal_enabled", &"rim_enabled", &"clearcoat_enabled", &"ao_enabled", &"heightmap_enabled",
	&"subsurf_scatter_enabled", &"backlight_enabled", &"refraction_enabled", &"detail_enabled", &"uv1_triplanar", &"uv2_triplanar", &"billboard_mode", &"grow",
	&"fixed_size", &"use_particle_trails", &"proximity_fade_enabled", &"distance_fade_mode", &"stencil_mode", &"disable_receive_shadows", &"disable_fog",
	&"texture_filter", &"alpha_antialiasing_mode"]

## What the driver sees of a material: two with the same key share their pipelines, whatever their colours are.
static func material_key(m: Material) -> String:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return "none" if sh == null else (sh.resource_path if sh.resource_path != "" else "code %d" % hash(sh.code))
	if m is BaseMaterial3D:
		var parts := PackedStringArray()
		for k in STATE:
			var v: Variant = m.get(k)
			if v != null and v is not float and int(v) != 0:
				parts.append("%s=%d" % [k, int(v)])
		for slot in BaseMaterial3D.TEXTURE_MAX:
			if (m as BaseMaterial3D).get_texture(slot) != null:
				parts.append("tex%d" % slot)
		return "std " + " ".join(parts)
	return "default"

static var _shader_fields := {}

## Cache names, never values. An instance hides fields when features are off,
## so inspect the class rather than letting the first material decide.
static func _fields(m: BaseMaterial3D) -> Array[StringName]:
	var kind := m.get_class()
	var native := m.get_script() == null
	if native and _shader_fields.has(kind):
		return _shader_fields[kind]
	var names: Array[StringName] = []
	for p in ClassDB.class_get_property_list(kind) if native else m.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_STORAGE and int(p.type) in [TYPE_BOOL, TYPE_INT] and p.name not in [&"render_priority", &"resource_local_to_scene", &"stencil_reference"]:
			names.append(p.name)
	if native:
		_shader_fields[kind] = names
	return names

## What makes the engine build another shader out of a standard material. Every distinct one costs 25 to 60 MB of memory in the
## graphics driver, whether it is drawn or not (tests/qa_memory.tscn). Textures and colours do not matter.
static func shader_key(m: Material) -> String:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return "none" if sh == null else "own %s %x" % [sh.resource_path, hash(sh.code)]
	if m is not BaseMaterial3D:
		return "" if m == null else m.get_class()
	var parts := PackedStringArray()
	for field in _fields(m):
		var v := int(m.get(field))
		if v != 0:
			parts.append("%s=%d" % [field, v])
	return "std " + " ".join(parts)

static var _kept := {}                ## shader_key -> a material. A shader dies with its last material, and its pipelines with it

## Every distinct shader below `root`: key -> [number of users, one of them]. `keep` holds one material of each for good.
static func shaders(root: Node, out := {}, keep := false) -> Dictionary:
	# Many surfaces share a material. Reuse its signature only within this
	# synchronous traversal, since settings may change it between calls.
	var signatures := {}
	for n: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = [n.material_override, n.material_overlay]
		var mesh: Mesh = n.mesh if n is MeshInstance3D or n is CPUParticles3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh != null else (n.draw_pass_1 if n is GPUParticles3D else null))
		if mesh != null and n.material_override == null:
			for i in mesh.get_surface_count():
				mats.append(n.get_active_material(i) if n is MeshInstance3D else mesh.surface_get_material(i))
		for m: Material in mats:
			while m != null:
				if not signatures.has(m):
					signatures[m] = shader_key(m)
				var key: String = signatures[m]
				if keep and not _kept.has(key):
					_kept[key] = m
				if not out.has(key):
					out[key] = [0, "%s %s" % [n.get_path(), m.resource_path]]
				out[key][0] += 1
				m = m.next_pass
	return out

## Many weapons and props share the same materials. Cache render state only
## during a synchronous scan: a later frame can change a material in place.
static func _key(kind: String, layout: int, m: Material, states: Dictionary) -> String:
	if not states.has(m):
		var state := material_key(m)
		if m != null and m.next_pass != null:
			state += " + " + material_key(m.next_pass)
		states[m] = state
	return "%s fmt%x | %s" % [kind, layout & LAYOUT_BITS, states[m]]

## Everything drawn below `root` that is not in `known` yet: [key, node]. Adds it to `known`.
static func combinations(root: Node, known: Dictionary, hidden := false) -> Array:
	var fresh: Array = []
	var states := {}
	for n: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if hidden or n.is_visible_in_tree():
			for key in _keys(n, states):
				if not known.has(key):
					known[key] = true
					fresh.append([key, n])
	return fresh

## True when `n` needs a pipeline nothing in `known` has, or cannot be judged (text, no mesh). Adds it to `known`.
static func is_new(n: GeometryInstance3D, known: Dictionary, states: Dictionary) -> bool:
	var keys := _keys(n, states)
	var fresh := keys.is_empty()
	for key in keys:
		if not known.has(key):
			known[key] = true
			fresh = true
	return fresh

static func _keys(n: GeometryInstance3D, states: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var mesh: Mesh = null
	if n is MeshInstance3D or n is CPUParticles3D:
		mesh = n.mesh
	elif n is MultiMeshInstance3D and n.multimesh != null:
		mesh = n.multimesh.mesh
	elif n is GPUParticles3D:
		mesh = n.draw_pass_1
	if mesh == null:
		return out
	# A plain MultiMesh shares the pipelines of a single mesh (no new ones in tests/qa_memory.tscn --mode=shaders). With colours or
	# custom data per piece it has its own.
	var kind := n.get_class()
	if n is MultiMeshInstance3D:
		kind = "MultiMesh %d%d" % [int(n.multimesh.use_colors), int(n.multimesh.use_custom_data)] if n.multimesh.use_colors or n.multimesh.use_custom_data else "MeshInstance3D"
	if n is MeshInstance3D and n.skin != null:
		kind += " skinned"
	if n.transparency > 0.0:
		kind += " fading"
	for i in mesh.get_surface_count():
		var m := n.material_override
		if m == null and n is MeshInstance3D:
			m = n.get_active_material(i)
		if m == null:
			m = mesh.surface_get_material(i)
		out.append(_key(kind, mesh.surface_get_format(i) if mesh is ArrayMesh else (0x09 if mesh is ImmediateMesh else 0x17), m, states))
	return out

## One material per key out of all shared registries.
static func materials() -> Array[Material]:
	var out: Array[Material] = []
	var seen := {}
	var all: Array = []
	for k in ChunkMats.keys():
		all.append(ChunkMats.get_mat(k))
	if PaintedSet.material != null:
		all.append(PaintedSet.material)
	for k in HazardMats.keys():
		all.append(HazardMats.get_mat(k))
	for k: StringName in [&"wood", &"card", &"glass", &"tube"]:
		all.append(PropMats.get_mat(k))
	for path: String in SHADERS:
		var own := ShaderMaterial.new()
		own.shader = load(path)
		all.append(own)
	for m: Material in all:
		var key := material_key(m)
		if m != null and not seen.has(key):
			seen[key] = true
			out.append(m)
	return out

static func mesh_of(layout: int) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0, 0.02, 0), Vector3(0.02, 0, 0)])
	if layout & Mesh.ARRAY_FORMAT_NORMAL:
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	if layout & Mesh.ARRAY_FORMAT_TANGENT:
		arr[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	if layout & Mesh.ARRAY_FORMAT_COLOR:
		arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	if layout & Mesh.ARRAY_FORMAT_TEX_UV:
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.UP, Vector2.RIGHT])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## What the Zombie map takes from the halls. Prepared with the rest of Zombie, or building the map would wait for each of them in
## turn. tests/smoke_pipelines.tscn names what is missing here.
const FOR_ZOMBIE := {
	"res://game/fx/painted/painted_set.gdshader": [0x17, 0x1f],
	"res://game/fx/painted/painted.gdshader": [0x07, 0x0f, 0x1f], "std shading_mode=1 texture_filter=3": [0x01, 0x07, 0x17],
	"std shading_mode=1 emission_enabled=1 texture_filter=3": [0x07], "std transparency=1 cull_mode=2 texture_filter=3 tex0": [0x17],
	"std shading_mode=1 emission_enabled=1 texture_filter=3 tex0 tex3": [0x17], "std cull_mode=2 shading_mode=1 texture_filter=3": [0x17],
	"res://game/world/dress/foliage_flat.gdshader": [0x17], "res://game/world/props/prop_paint.gdshader": [0x17],
	"res://assets/materials/skyline.gdshader": [0x07, 0x17], "res://assets/materials/skyline_fog.gdshader": [0x17],
	"res://game/world/props/hazard_barrel.gdshader": [0x17],
}

## Which vertex layouts the rooms really use with a material (gd.ps1 res://tests/smoke_pipelines.tscn -- --list). Every material on every
## layout were 85 combinations, 56 of them drawn by nobody: each costs time at the start and memory in the graphics driver for good.
## A material that is not listed is prepared on the layout of the models only. The test names whatever a room needs beyond this.
const FOR_ROOMS := {
	"res://game/fx/painted/painted_set.gdshader": [0x17, 0x1f],
	"res://game/fx/painted/painted.gdshader": [0x07, 0x0f, 0x17, 0x1f], "std shading_mode=1 texture_filter=3": [0x07, 0x17],
	"std shading_mode=1 emission_enabled=1 texture_filter=3": [0x07, 0x17], "res://assets/materials/skyline.gdshader": [0x07, 0x17],
	"std transparency=1 blend_mode=1 cull_mode=2 disable_receive_shadows=1 disable_fog=1 texture_filter=3": [0x07],
	"std transparency=1 cull_mode=2 shading_mode=1 emission_enabled=1 texture_filter=3": [0x07], "std transparency=1 cull_mode=2 texture_filter=3": [0x07],
}

static func zombie_map_nodes() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for n in nodes():
		var m := n.material_override
		if m == null or int(n.mesh.surface_get_format(0)) & LAYOUT_BITS not in FOR_ZOMBIE.get(material_key(m), []):
			n.free()
		else:
			out.append(n)
	return out

## The nodes to draw, not in the tree yet: every material on the layouts it is used with.
static func nodes() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var all := materials()
	var layouts := []
	for m in all:
		layouts.append(FOR_ROOMS.get(material_key(m), [0x17]))
	for layout: int in LAYOUTS:
		var mesh := mesh_of(layout)
		for i in all.size():
			if layout & LAYOUT_BITS not in layouts[i]:
				continue
			var n := MeshInstance3D.new()
			n.mesh = mesh
			n.material_override = all[i]
			n.position = Vector3((out.size() % 24) * 0.05 - 0.6, (out.size() / 24) * 0.05 + 0.3, 0.0)
			out.append(n)
	out.append_array(_others())
	return out

## Models that bring materials of their own into the halls, glass included. Only the surfaces, not the whole model.
const MODELS := ["res://assets/models/env/lights/lamp_hanging_industrial.glb", "res://assets/models/env/roof/ac_unit_rusted.glb",
	"res://assets/models/arch/street/bollard_steel.glb"]

## Surfaces of the halls that no registry lists: the models above, plain boxes of doors, steam and gauges, the shadow of a room.
static func _others() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	out.append_array(preload("res://game/world/props/gun_locker.gd").warm_nodes())
	for path: String in MODELS:
		var root := (load(path) as PackedScene).instantiate()
		PropMats.style_environment(root as Node3D)
		var seen := {}
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m != null and not seen.has(material_key(m)):
					seen[material_key(m)] = true
					out.append(_piece(0x17, m))
		root.free()
	out.append(_piece(0x17, null))
	out.append(_piece(0x17, StandardMaterial3D.new()))
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.append(_piece(0x17, clear))
	var steam := StandardMaterial3D.new()
	steam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.append(_piece(0x17, steam))
	out.append(_piece(0x17, preload("res://game/world/chunks/chunk_bunker.gd").glazing()))
	var shadow := _piece(Mesh.ARRAY_FORMAT_VERTEX, StandardMaterial3D.new())
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	out.append(shadow)
	return out

static func _piece(layout: int, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh_of(layout)
	n.material_override = m
	return n

## One light of every kind a room or an effect may bring, with the shadows the settings allow.
static func lights(home: Node, q: FxQuality) -> void:
	for mode: OmniLight3D.ShadowMode in [OmniLight3D.SHADOW_CUBE, OmniLight3D.SHADOW_DUAL_PARABOLOID]:
		var omni := OmniLight3D.new()
		omni.omni_shadow_mode = mode
		omni.shadow_enabled = q.shadow_filter > 0
		omni.position = Vector3(mode, 2, 0)
		home.add_child(omni)
	var spot := SpotLight3D.new()
	spot.shadow_enabled = q.shadow_filter > 0
	spot.position = Vector3(0, 2, 2)
	spot.rotation_degrees.x = -40
	home.add_child(spot)
	var pane := spot.duplicate() as SpotLight3D      # window light of the Zombie map
	pane.light_projector = preload("res://game/world/zmap/zmap_lighting.gd").panes()
	home.add_child(pane)
	if q.reflection_probe:
		var probe := ReflectionProbe.new()
		probe.size = Vector3(6, 6, 6)
		home.add_child(probe)

## A real zombie: the joined body and head have another vertex layout than the rig's own mesh. Whole, wounded and fading out.
static func zombie(stage: Node3D) -> void:
	var tree := stage.get_tree()
	var model := (load("res://assets/characters/mercenary.glb") as PackedScene).instantiate() as Node3D
	stage.add_child(model)
	var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var body := model.find_child("Mercenary", true, false) as MeshInstance3D
	if rig == null or body == null:
		return
	var bloody := FxQuality.gore() > 0.01
	var kit := InfectedSkin._kit("walker_0", 0, bloody, false, rig)
	await tree.process_frame
	if not is_instance_valid(stage):
		return
	var skin_of := InfectedSkin.material(0, 0, bloody)
	var frame := WoundSkin.rest_frame(stage, rig)
	var mesh: ArrayMesh = kit.mesh
	WoundSkin.request(mesh, body.skin, rig, frame)
	while not WoundSkin.finished(mesh):
		await tree.process_frame
	if not is_instance_valid(stage):
		return
	var open := WoundSkin.mesh_for(mesh, body.skin, rig, frame)
	for fade: float in [0.0, 0.4]:
		for pair: Array in [[mesh, skin_of], [open, WoundSkin.material_for(skin_of)]]:
			var n := MeshInstance3D.new()
			n.mesh = pair[0]
			n.skin = body.skin
			n.material_override = pair[1]
			n.transparency = fade
			rig.add_child(n)
			n.skeleton = NodePath("..")
	body.hide()
