class_name PaintedMats
extends RefCounted
## Shared hand-painted surfaces. One material per (kind, tint, options), so nothing here adds a draw call.
## Rooms and terrain: PaintedMats.make(&"wood_planks", Color("957354")). ChunkMats keys are painted already.
## Blender exports: name the material "pt_<kind>" or "pt_<kind>_<rrggbb>" and call PaintedMats.apply_named(node) once.
## Guide with pictures: docs/PAINTED_TEXTURES.md

const DIR := "res://assets/textures/painted/%s.png"
const SURFACE := preload("res://game/fx/painted/painted.gdshader")
const SURFACE_UV := preload("res://game/fx/painted/painted_uv.gdshader")

## kind: [texture, metres per tile, second colour, example colour, shader options]. "wall" names the texture of steep faces.
const KINDS := {
	&"concrete": ["concrete_floor", 2.0, "5f6b66", "7f8a88", {"layout_mode": 1, "wall": &"concrete_wall", "alt_step": Vector2(0.5, 0.5)}],
	&"concrete_floor": ["concrete_floor", 2.0, "5f6b66", "7f8a88", {"layout_mode": 1}],
	&"concrete_wall": ["concrete_wall", 3.0, "5f6b66", "7f8a88", {"alt_step": Vector2(0.5, 0.5)}],
	&"asphalt": ["asphalt", 4.0, "22282b", "4a5052", {"alt_step": Vector2(0.5, 0.37)}],
	&"tarmac": ["tarmac", 4.0, "22282b", "565a5b", {"layout_mode": 1, "slab_tone": 0.0}],
	&"brick": ["brick", 1.5, "8d887e", "956d5d", {"layout_mode": 3, "parts": 12.0}],
	&"plaster": ["plaster", 2.0, "8c7f70", "a9b0a4", {}],
	&"corrugated": ["corrugated", 2.0, "806e62", "788e90", {"alt_step": Vector2(0.375, 0.0)}],
	&"sheet_metal": ["sheet_metal", 2.0, "806e62", "627879", {"alt_step": Vector2(0.5, 0.0)}],
	&"painted_steel": ["painted_steel", 1.6, "788f91", "3f6875", {}],
	&"wood_planks": ["wood_planks", 2.0, "4a3a30", "957354", {"layout_mode": 2}],
	&"wood_grain": ["wood_grain", 1.0, "4a3a30", "957354", {}],
	&"concrete_plain": ["concrete_plain", 2.0, "5f6b66", "93a5a3", {}],
	&"marking": ["marking", 1.0, "3b4a50", "9a855a", {"alt_step": Vector2(0.5, 0.5)}],
	&"plywood": ["plywood", 2.0, "4a3a30", "a88a65", {"alt_step": Vector2(0.5, 0.5)}],
	&"cardboard": ["cardboard", 1.0, "c8b596", "a88a65", {}],
	&"canvas": ["canvas", 2.0, "a8ab98", "4f6a5f", {}],
	&"cloth": ["cloth", 0.6, "8f917e", "69705c", {}],
	&"leather": ["leather", 0.5, "80705e", "4a3c33", {}],
	&"bark": ["bark", 1.5, "6a7a55", "5c4a40", {}],
	&"rock": ["rock", 3.0, "708354", "818780", {}],
	&"soil": ["soil", 2.0, "4e463d", "79634d", {}],
	&"forest_floor": ["forest_floor", 2.5, "5c7446", "6a5744", {}],
	&"gravel": ["gravel", 1.5, "79634d", "738585", {}],
	&"grass": ["grass", 2.0, "9a8a58", "708354", {}],
	&"roof_felt": ["roof_felt", 2.0, "2f373b", "56636a", {"alt_step": Vector2(0.5, 0.41)}],
	&"tiles": ["tiles", 1.0, "6f7a78", "9cab99", {"layout_mode": 1, "wall": &"plaster"}],
}
## Kinds that lie on the ground in the QA stage.
const GROUNDS := [&"tarmac", &"concrete_floor", &"asphalt", &"soil", &"forest_floor", &"gravel", &"grass", &"roof_felt", &"tiles"]

static var _cache := {}
static var _hard := {}
static var _lock := Mutex.new()   # rooms and props are built on worker threads

## options: any uniform of painted_core.gdshaderinc / painted.gdshader, plus "uv": true for the UV shader.
static func make(kind: StringName, tint: Color, options := {}) -> ShaderMaterial:
	var id := "%s|%s|%s" % [kind, tint.to_html(), options]
	_lock.lock()
	var m := _cache.get(id) as ShaderMaterial
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SURFACE_UV if options.get("uv", false) else SURFACE
		m.set_shader_parameter("tint", tint)
		fill(m, kind, options)
		_cache[id] = m
	_lock.unlock()
	return m

static var _held: Array = []

## Main thread, before worker builds: no painted texture is read from disk inside a task (see PropLibrary.warm).
static func hold() -> void:
	if _held.is_empty():
		_held.append(load(DIR % "macro"))
		for row: Array in KINDS.values():
			_held.append(load(DIR % row[0]))

## Kit textures for a shader that includes painted_core.gdshaderinc and owns the rest (prop_paint, painted_soft).
static func fill(m: ShaderMaterial, kind: StringName, options := {}) -> void:
	assert(KINDS.has(kind), "Unknown painted kind %s" % kind)
	var row: Array = KINDS[kind]
	m.set_shader_parameter("paint_tex", load(DIR % row[0]))
	m.set_shader_parameter("macro_tex", load(DIR % "macro"))
	m.set_shader_parameter("tile_m", row[1])
	m.set_shader_parameter("tint2", Color(String(row[2])))
	var all: Dictionary = (row[4] as Dictionary).merged(options, true)
	for key: String in all:
		match key:
			"uv", "hard":
				pass
			"wall":
				var wall: Array = KINDS[all[key]]
				m.set_shader_parameter("wall_tex", load(DIR % wall[0]))
				m.set_shader_parameter("wall_tile_m", wall[1])
			_:
				m.set_shader_parameter(key, all[key])

## One lit tone and one shade tone (ChunkMats.harden, an A/B variant of the look). Same uniforms, toon light, no highlight.
static func harden(m: ShaderMaterial, edge: float) -> void:
	if not _hard.has(m.shader):
		var sh := Shader.new()
		sh.code = m.shader.code.replace("diffuse_burley, specular_schlick_ggx", "diffuse_toon, specular_disabled")
		_hard[m.shader] = sh
	m.shader = _hard[m.shader]
	m.set_shader_parameter("rough", edge)
	m.set_shader_parameter("metal", 0.0)

## Swaps the materials of an imported model by name: "pt_<kind>" keeps the albedo colour of the .glb material,
## "pt_<kind>_<rrggbb>" sets it. Other names stay. Works on skinned meshes too ("uv" is chosen for them).
static func apply_named(root: Node, options := {}) -> int:
	var n := 0
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null or not src.resource_name.begins_with("pt_"):
				continue
			var kind := src.resource_name.trim_prefix("pt_").get_slice(".", 0)
			var tint := (src as BaseMaterial3D).albedo_color if src is BaseMaterial3D else Color.GRAY
			var last := kind.get_slice("_", kind.get_slice_count("_") - 1)
			if not KINDS.has(StringName(kind)) and last.is_valid_html_color():
				tint = Color(last)
				kind = kind.left(-last.length() - 1)
			if not KINDS.has(StringName(kind)):
				push_warning("PaintedMats: unknown kind in material %s" % src.resource_name)
				continue
			var all := options.duplicate()
			if mi.skin != null:
				all["uv"] = true
			mi.set_surface_override_material(i, make(StringName(kind), tint, all))
			n += 1
	return n

## Textures for painted_character.gdshaderinc.
static func dress(m: ShaderMaterial, repeat := 5.0, strength := 0.9) -> void:
	m.set_shader_parameter("pt_cloth", load(DIR % "cloth"))
	m.set_shader_parameter("pt_gear", load(DIR % "leather"))
	m.set_shader_parameter("pt_repeat", repeat)
	m.set_shader_parameter("pt_strength", strength)

## UV and UV2 for the painted edge of one rectangular face (option "face_edge"). Corners in the order of the box builder:
## a, b, c, d around the face. Append the result to the face's four vertices.
static func face_edges(a: Vector3, b: Vector3, d: Vector3) -> Array[PackedVector2Array]:
	var h := Vector2(a.distance_to(b), a.distance_to(d)) * 0.5
	return [PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]), PackedVector2Array([h, h, h, h])]

## A box whose twelve edges are painted: dark margin, thin worn light line. For crates, plinths, machine bodies.
static func edge_box(size: Vector3) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := size * 0.5
	for f in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.UP, Vector3.RIGHT],
			[Vector3.DOWN, Vector3.LEFT], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.DOWN]]:
		var nn: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w := nn.cross(u)
		var o := nn * h
		var s := v.size()
		var q := [o - u * h - w * h, o + u * h - w * h, o + u * h + w * h, o - u * h + w * h]
		for p: Vector3 in q:
			v.append(p)
			n.append(nn)
		var e := face_edges(q[0], q[1], q[3])
		uv.append_array(e[0])
		uv2.append_array(e[1])
		idx.append_array(PackedInt32Array([s, s + 2, s + 1, s, s + 3, s + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am
