class_name PaintedSet
extends RefCounted
## One surface for all opaque painted and plain materials of a room. A room mesh had 25 to 40 surfaces, each of them drawn twice, and
## the processor paid for every one. Which material a face has stands in UV.x, the numbers of the material in a table, its strokes in an
## array of all painted textures. Built once by ChunkMats.warm() on the main thread, read by the builders on worker threads.

const SHADER := preload("res://game/fx/painted/painted_set.gdshader")
const WIDTH := 7
const NUMBERS := {"strength": 1.0, "second": 1.0, "hue": 1.0, "macro": 1.0, "tile_m": 2.0, "layout_mode": 0, "alt_step": Vector2(0.37, 0.61), "parts": 8.0,
	"bricks": 6.0, "slab_tone": 1.0, "turn_floor": false, "turn_wall": false, "wall_tile_m": 0.0, "rough": 0.8, "metal": 0.0, "gloss": 0.35,
	"vertex_tint": 0.0, "vertex_mute": 0.0, "vertex_edge": 0.0}
static var material: ShaderMaterial
static var _rows := {}                 ## material -> row

static func row_of(m: Material) -> int:
	return _rows.get(m, -1)

## `mats`: every material a room mesh can have.
static func build(mats: Array) -> void:
	_rows.clear()
	material = null
	var layers := {}
	var images: Array[Image] = []
	var lines: Array[PackedFloat32Array] = []
	var done := []
	for m: Material in mats:
		if done.has(m):
			continue
		var line := _painted(m, layers, images) if m is ShaderMaterial else _plain(m as StandardMaterial3D)
		if line.is_empty():
			continue
		done.append(m)
		lines.append(line)
	if images.is_empty():
		return
	var set_ := Texture2DArray.new()
	if set_.create_from_images(images) != OK:
		push_warning("Painted textures differ in size or format, rooms keep one surface per material.")
		return
	var table := Image.create_empty(WIDTH, lines.size(), false, Image.FORMAT_RGBAF)
	for y in lines.size():
		for x in WIDTH:
			table.set_pixel(x, y, Color(lines[y][x * 4], lines[y][x * 4 + 1], lines[y][x * 4 + 2], lines[y][x * 4 + 3]))
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("paint_set", set_)
	material.set_shader_parameter("table", ImageTexture.create_from_image(table))
	material.set_shader_parameter("macro_tex", load(PaintedMats.DIR % "macro"))
	for i in done.size():
		_rows[done[i]] = i

static func _painted(m: ShaderMaterial, layers: Dictionary, images: Array[Image]) -> PackedFloat32Array:
	if m.shader != PaintedMats.SURFACE or m.next_pass != null or m.render_priority != 0:
		return PackedFloat32Array()
	for odd: String in ["world_space", "face_edge", "lift"]:
		var v: Variant = m.get_shader_parameter(odd)
		if v != null and float(v) != 0.0:
			return PackedFloat32Array()
	var n := NUMBERS.duplicate()
	for key: String in n:
		var v: Variant = m.get_shader_parameter(key)
		if v != null:
			n[key] = v
	var layer := _layer(m.get_shader_parameter("paint_tex"), layers, images)
	var wall := layer
	if float(n.wall_tile_m) > 0.0:
		wall = _layer(m.get_shader_parameter("wall_tex"), layers, images)
	if layer < 0 or wall < 0:
		return PackedFloat32Array()
	return _line(m.get_shader_parameter("tint"), m.get_shader_parameter("tint2"), n, layer, wall)

## Cables, glass panes without a view, ice: one flat colour.
static func _plain(m: StandardMaterial3D) -> PackedFloat32Array:
	if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled or m.albedo_texture != null \
			or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or m.cull_mode != BaseMaterial3D.CULL_BACK or m.vertex_color_use_as_albedo:
		return PackedFloat32Array()
	var n := NUMBERS.duplicate()
	n.merge({"strength": 0.0, "second": 0.0, "hue": 0.0, "macro": 0.0, "slab_tone": 0.0, "rough": m.roughness, "metal": m.metallic, "gloss": m.metallic_specular}, true)
	# No texture contributes to plain albedo. Negative layer marks this fast path.
	return _line(m.albedo_color, m.albedo_color, n, -1, -1)

static func _line(tint: Color, tint2: Color, n: Dictionary, layer: int, wall: int) -> PackedFloat32Array:
	var a := tint.srgb_to_linear()
	var b := tint2.srgb_to_linear()
	var step: Vector2 = n.alt_step
	return PackedFloat32Array([a.r, a.g, a.b, n.strength, b.r, b.g, b.b, n.second, n.hue, n.macro, n.tile_m, n.layout_mode, step.x, step.y, n.parts, n.bricks,
			n.slab_tone, float(n.turn_floor), float(n.turn_wall), n.wall_tile_m, layer, wall, n.rough, n.metal, n.gloss, n.vertex_tint, n.vertex_mute, n.vertex_edge])

static func _layer(tex: Texture2D, layers: Dictionary, images: Array[Image]) -> int:
	if tex == null:
		return -1
	if not layers.has(tex):
		var image := tex.get_image()
		if image == null or image.is_empty():
			return -1
		layers[tex] = images.size()
		images.append(image)
	return layers[tex]

## Surfaces of one room, each {v, n, i, c?}, as one. Colours only when any of them has some.
static func join(parts: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ii := PackedInt32Array()
	var c := PackedColorArray()
	var coloured := parts.any(func(part: Array) -> bool: return part[1].has("c"))
	for part: Array in parts:
		var e: Dictionary = part[1]
		var first := v.size()
		var many: int = (e["v"] as PackedVector3Array).size()
		v.append_array(e["v"])
		n.append_array(e["n"])
		var own := PackedVector2Array()
		own.resize(many)
		own.fill(Vector2(part[0], 0.0))
		uv.append_array(own)
		if coloured:
			if e.has("c"):
				c.append_array(e["c"])
			else:
				var white := PackedColorArray()
				white.resize(many)
				white.fill(Color.WHITE)
				c.append_array(white)
		var index: PackedInt32Array = e["i"]
		var at := ii.size()
		ii.resize(at + index.size())
		for k in index.size():
			ii[at + k] = index[k] + first
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ii
	if coloured:
		arr[Mesh.ARRAY_COLOR] = c
	return arr
