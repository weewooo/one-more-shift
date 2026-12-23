class_name LutBuilder
extends RefCounted
## Bakes a FxProfile grade (lift/gamma/contrast/saturation + split tone) into a 16^3 colour-correction LUT
## (Environment.adjustment_color_correction). Cached per biome.

const SIZE := 16
static var _cache := {}

static func grade(c: Color, p: FxProfile) -> Color:
	var lum := c.get_luminance()
	# Keep mid-grey, pure white and saturated signals out of the split tone.
	var chroma := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	var amount := p.tint_strength * (1.0 - smoothstep(0.10, 0.40, chroma))
	var shadow := 1.0 - smoothstep(0.10, 0.42, lum)
	var highlight := smoothstep(0.52, 0.78, lum) * (1.0 - smoothstep(0.82, 1.0, lum))
	# A cool tint on brown turns green. Warm shade leans to its own violet tint instead.
	var cool := p.shadow_tint.lerp(p.warm_shadow_tint, smoothstep(0.02, 0.10, c.r - c.b))
	var tint := Color.WHITE.lerp(cool, shadow * amount).lerp(p.highlight_tint, highlight * amount)
	var r := Vector3(c.r * tint.r, c.g * tint.g, c.b * tint.b)
	var l2 := r.x * 0.2126 + r.y * 0.7152 + r.z * 0.0722
	# The tint changes hue only. Shade keeps its brightness, so nothing sinks into black.
	r *= lum / maxf(l2, 0.0001)
	l2 = lum
	r = Vector3(l2, l2, l2).lerp(r, p.grade_saturation)
	for i in 3:
		var v := clampf(r[i], 0.0, 1.0)
		v = clampf((v - p.black_point) / maxf(1.0 - p.black_point, 0.01), 0.0, 1.0)
		v = pow(v, 1.0 / maxf(p.grade_gamma, 0.01))
		# Roll off contrast near the endpoints to retain dark metal and lamp-edge detail.
		var mid := smoothstep(0.0, 0.22, v) * (1.0 - smoothstep(0.78, 1.0, v))
		r[i] = clampf(v + (v - p.contrast_pivot) * (p.grade_contrast - 1.0) * mid, 0.0, 1.0)
	return Color(r.x, r.y, r.z)

static func build(p: FxProfile) -> Texture3D:
	if _cache.has(p.biome):
		return _cache[p.biome]
	var layers: Array[Image] = []
	for b in SIZE:
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for g in SIZE:
			for r in SIZE:
				img.set_pixel(r, g, grade(Color(r, g, b) / float(SIZE - 1), p))
		layers.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, layers)
	_cache[p.biome] = tex
	return tex
