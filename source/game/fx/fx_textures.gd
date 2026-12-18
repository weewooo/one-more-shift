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

static func decal(kind: String, variant: int) -> Texture2D:
	var key := "%s%d" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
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
					var core := 1.0 - smoothstep(0.07, 0.15 + v * 0.08, d)
					var halo := (1.0 - smoothstep(0.1, 0.62, d)) * (0.25 + v * 0.35)
					c = Color(0.02, 0.02, 0.02, clampf(core * 0.95 + halo * 0.5, 0.0, 1.0))
				"scorch":
					var a := (1.0 - smoothstep(0.15, 0.95, d + (v - 0.5) * 0.55)) * 0.88
					c = Color(0.015, 0.012, 0.01, clampf(a, 0.0, 1.0))
				"blood":
					# A dense centre, staggered tongues and small satellite drops share one cached stamp.
					var angle := atan2(y + 0.5 - size * 0.5, x + 0.5 - size * 0.5) + variant * 1.7
					var ray := maxf(0.0, sin(angle * 7.0 + v * 3.0))
					var rim := 0.23 + 0.4 * v + 0.26 * ray * ray * ray
					var fill := 1.0 - smoothstep(rim - 0.035, rim + 0.02, d)
					var drops := smoothstep(0.65, 0.72, v)
					var alpha := maxf(fill, drops) * (1.0 - smoothstep(0.86, 0.98, d))
					c = Color(0.44 + v * 0.27, 0.026, 0.032, alpha * 0.96)
			img.set_pixel(x, y, c)
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]
