class_name FxTextures
extends RefCounted
## Procedural textures baked once (no imported art): soft dot, 4x4 noise flipbooks for fire and smoke, decal sprites.

const FRAME := 128
const GRID := 4
static var _cache := {}

static func soft_dot() -> Texture2D:
	if not _cache.has("dot"):
		var tex := GradientTexture2D.new()
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.gradient = Gradient.new()
		tex.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_cache["dot"] = tex
	return _cache["dot"]

## 4x4 grayscale noise atlas, each frame a different slice of 3D noise (the shader masks, erodes and colours it).
static func flipbook(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4 if kind == "fire" else 3
	n.frequency = 0.022 if kind == "fire" else 0.014
	n.seed = 11 if kind == "fire" else 29
	var atlas := Image.create(FRAME * GRID, FRAME * GRID, false, Image.FORMAT_L8)
	for i in GRID * GRID:
		n.offset = Vector3(0, 0, i * 6.5)
		var frame := n.get_image(FRAME, FRAME, false, true, true)
		frame.convert(Image.FORMAT_L8)
		atlas.blit_rect(frame, Rect2i(0, 0, FRAME, FRAME), Vector2i((i % GRID) * FRAME, (i / GRID) * FRAME))
	_cache[kind] = ImageTexture.create_from_image(atlas)
	return _cache[kind]

## Baked blood stamps (tests/bake_blood.gd): `splat` round, `cast` thrown toward -Z, `wall` with runs toward +Z.
static func blood(shape: String, variant: int) -> Texture2D:
	var key := "%s_%d" % [shape, posmod(variant, 3)]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(load("res://game/fx/data/blood/%s.res" % key) as Image)
	return _cache[key]

## Distance fields of the liquid (tests/bake_blood_fields.gd), one layer per shape.
static func blood_fields() -> Texture2DArray:
	if not _cache.has("fields"):
		var sheet := load("res://game/fx/data/blood/fields.res") as Image
		var wide := sheet.get_height() * 2 / 3
		var layers: Array[Image] = []
		for i in sheet.get_width() / wide:
			var layer := sheet.get_region(Rect2i(i * wide, 0, wide, sheet.get_height()))
			layer.generate_mipmaps()
			layers.append(layer)
		var stack := Texture2DArray.new()
		stack.create_from_images(layers)
		_cache["fields"] = stack
	return _cache["fields"]

## Surface response of a stain. Clearly rough: a smoother pool mirrors bright windows and blue walls and turns pink or purple
## from a few metres away.
static func sheen(wet: bool) -> Texture2D:
	var key := "wet" if wet else "dry"
	if not _cache.has(key):
		var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(1.0, 0.80 if wet else 0.92, 0.0))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

## A drawn cloud: a few overlapping lobes with a hard outline and two tones. Particles tint it.
static func puff() -> Texture2D:
	if not _cache.has("puff"):
		var size := 96
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var lobes: Array[Vector3] = [Vector3(0.0, 0.08, 0.52), Vector3(-0.42, 0.16, 0.36), Vector3(0.44, 0.2, 0.33), Vector3(-0.18, -0.36, 0.38), Vector3(0.26, -0.28, 0.41)]
		var pixel := 2.0 / size
		for y in size:
			for x in size:
				var p := Vector2(x + 0.5, y + 0.5) * pixel - Vector2.ONE
				var fill := -1.0
				var lit := -1.0
				for l in lobes:
					fill = maxf(fill, l.z - _facet(p - Vector2(l.x, l.y)))
					lit = maxf(lit, l.z * 0.86 - _facet(p - Vector2(l.x - 0.10, l.y - 0.15)))
				var tone := Color(0.63, 0.72, 0.78).lerp(Color.WHITE, clampf(lit / pixel + 0.5, 0.0, 1.0))
				img.set_pixel(x, y, Color(tone, clampf(fill / pixel + 0.5, 0.0, 1.0)))
		img.generate_mipmaps()
		_cache["puff"] = ImageTexture.create_from_image(img)
	return _cache["puff"]

## Distance to an eight-sided shape instead of a circle.
static func _facet(p: Vector2) -> float:
	var q := p.abs()
	return maxf(maxf(q.x, q.y), (q.x + q.y) * 0.7071) * 1.04

## Bullet strike: pointed star, pale core and one flat orange.
static func star() -> Texture2D:
	if not _cache.has("star"):
		var size := 128
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var pixel := 2.0 / size
		for y in size:
			for x in size:
				var p := Vector2(x + 0.5, y + 0.5) * pixel - Vector2.ONE
				var d := p.length()
				var turn := fposmod(p.angle() + 0.35, TAU) / TAU * 8.0
				var reach := 0.97 if int(turn) % 2 == 0 else 0.62
				var edge := lerpf(reach, 0.2, pow(absf(fposmod(turn, 1.0) * 2.0 - 1.0), 0.8))
				var tone := Color(1.0, 0.43, 0.10).lerp(Color(1.0, 0.94, 0.70), clampf((edge * 0.6 - d) / pixel + 0.5, 0.0, 1.0))
				img.set_pixel(x, y, Color(tone, clampf((edge - d) / pixel + 0.5, 0.0, 1.0)))
		img.generate_mipmaps()
		_cache["star"] = ImageTexture.create_from_image(img)
	return _cache["star"]

static func decal(kind: String, variant: int) -> Texture2D:
	var key := "%s%d" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
	if kind == "blood":
		return blood("splat", variant)
	var size := 64
	var n := FastNoiseLite.new()
	n.seed = 100 + variant * 7 + kind.length()
	n.frequency = 0.09
	n.fractal_octaves = 3
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var c := Color(0, 0, 0, 0)
			match kind:
				"hole":
					# Dark core inside a chipped patch, both with a drawn edge.
					var chip := 1.0 - smoothstep(0.30 + v * 0.26, 0.34 + v * 0.26, d)
					var core := 1.0 - smoothstep(0.13 + v * 0.07, 0.17 + v * 0.07, d)
					var rim := 1.0 - smoothstep(0.42 + v * 0.30, 0.47 + v * 0.30, d)       # paler where the surface broke off
					c = Color(Color(0.70, 0.67, 0.62).lerp(Color(0.16, 0.20, 0.22), chip).lerp(Color(0.02, 0.04, 0.05), core), maxf(chip, rim * 0.6))
				"splash":
					# White, the colour comes from the paint. Thick middle, fingers, a few drops outside.
					var way := atan2(y - size * 0.5, x - size * 0.5)
					var finger := 0.52 + 0.16 * sin(way * 5.0 + variant * 2.1) + 0.12 * sin(way * 9.0 + variant) + (v - 0.5) * 0.35
					var drop := 1.0 if v > 0.74 and d < 0.96 else 0.0
					c = Color(1, 1, 1, maxf(1.0 - smoothstep(finger, finger + 0.05, d), drop))
				"scorch":
					var a := (1.0 - smoothstep(0.15, 0.95, d + (v - 0.5) * 0.55)) * 0.88
					c = Color(0.015, 0.012, 0.01, clampf(a, 0.0, 1.0))
			img.set_pixel(x, y, c)
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]
