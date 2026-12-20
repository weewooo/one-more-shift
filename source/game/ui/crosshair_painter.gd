class_name CrosshairPainter
extends RefCounted
## Crosshair geometry from a settings dictionary, shared by the HUD and the options-menu live preview.
## shapes() is pure (headless-testable); paint() draws those shapes on any CanvasItem.

enum Style { CROSS, DOT, CIRCLE, T, CROSS_DOT, OFF }
## 0..1, set by the weapon holder: how far the crosshair is faded out for aiming down sights (hipfire = 0).
static var ads_fade := 0.0
const STYLE_NAMES: Array[String] = ["Cross", "Dot", "Circle", "T (no top)", "Cross + dot", "Off"]
const KEYS: Array[StringName] = [&"crosshair_style", &"crosshair_size", &"crosshair_gap", &"crosshair_thickness",
	&"crosshair_opacity", &"crosshair_outline", &"crosshair_color"]

## Reads the crosshair_* keys from a settings object (GameSettings or a test instance).
static func config_from(settings: Object) -> Dictionary:
	var d := {}
	for k in KEYS:
		d[k] = settings.call("get_value", k)
	return d

## Primitive list: {kind: "line"|"circle"|"dot", ...}. `scale` multiplies all lengths (HUD scale).
static func shapes(cfg: Dictionary, center: Vector2, scale := 1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var style := int(cfg.get(&"crosshair_style", 0))
	if style == Style.OFF or ads_fade >= 0.999:
		return out
	var arm := float(cfg.get(&"crosshair_size", 8.0)) * scale
	var gap := float(cfg.get(&"crosshair_gap", 4.0)) * scale
	var th := float(cfg.get(&"crosshair_thickness", 2.0)) * maxf(scale, 0.6)
	var col: Color = cfg.get(&"crosshair_color", Color.WHITE)
	col.a *= float(cfg.get(&"crosshair_opacity", 1.0)) * (1.0 - clampf(ads_fade, 0.0, 1.0))
	var outline: bool = cfg.get(&"crosshair_outline", true) == true
	var edge := Color(0, 0, 0, 0.6 * col.a)
	var dirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	if style == Style.T:
		dirs = [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]
	if style == Style.CROSS or style == Style.T or style == Style.CROSS_DOT:
		for d in dirs:
			var a: Vector2 = center + d * gap
			var b: Vector2 = center + d * (gap + arm)
			if outline:
				out.append({"kind": "line", "a": a - d, "b": b + d, "w": th + 2.0, "col": edge})
			out.append({"kind": "line", "a": a, "b": b, "w": th, "col": col})
	if style == Style.CIRCLE:
		var r := gap + arm * 0.5
		if outline:
			out.append({"kind": "circle", "c": center, "r": r, "w": th + 2.0, "col": edge})
		out.append({"kind": "circle", "c": center, "r": r, "w": th, "col": col})
	if style == Style.DOT or style == Style.CROSS_DOT:
		var rr := maxf(th * 0.9, 1.5)
		if outline:
			out.append({"kind": "dot", "c": center, "r": rr + 1.0, "col": edge})
		out.append({"kind": "dot", "c": center, "r": rr, "col": col})
	return out

static func paint(ci: CanvasItem, shape_list: Array[Dictionary]) -> void:
	for s in shape_list:
		match s["kind"]:
			"line":
				ci.draw_line(s["a"], s["b"], s["col"], s["w"])
			"circle":
				ci.draw_arc(s["c"], s["r"], 0.0, TAU, 40, s["col"], s["w"], true)
			"dot":
				ci.draw_circle(s["c"], s["r"], s["col"])
