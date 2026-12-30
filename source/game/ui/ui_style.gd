class_name UiStyle
extends RefCounted
## The menus and HUD share graphite surfaces, one amber accent and Barlow (OFL) type.
## Fonts fall back to the engine font when the files are missing (e.g. a clone without LFS), so nothing breaks headless.

const PRODUCT_NAME := "ONE MORE SHIFT"

const ACCENT := Color(0.96, 0.66, 0.22)
const ACCENT_DIM := Color(0.96, 0.66, 0.22, 0.35)
const DANGER := Color(1.0, 0.32, 0.26)
const VITAL := Color("91e7ad")
const INK := Color("090e10")
const PANEL := Color("12191bf9")
const PANEL_LIGHT := Color("202b2ff7")
const EDGE := Color("425257")
const TEXT := Color("f1f5f4")
const TEXT_DIM := Color("b8c5c6")
const PREVIEW := Color("253237")
const PREVIEW_KEY := Color("cee3fb")
const PREVIEW_RIM := Color("ffd2a2")
const FONT_SIZE := 22

const FONT_BODY := "res://assets/fonts/Barlow-Medium.ttf"
const FONT_HEAD := "res://assets/fonts/BarlowCondensed-Bold.ttf"
const FONT_HUD := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"

static var _cache := {}
static var _hud_shade: GradientTexture2D

static func _font(path: String) -> Font:
	if _cache.has(path):
		return _cache[path]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
	if f == null:
		f = ThemeDB.fallback_font
	_cache[path] = f
	return f

## Body text (menus, descriptions).
static func body_font() -> Font:
	return _font(FONT_BODY)

## Condensed bold: titles, headings, big menu buttons.
static func head_font() -> Font:
	return _font(FONT_HEAD)

## Condensed semibold: HUD numbers and feeds (narrow, readable at speed).
static func hud_font() -> Font:
	return _font(FONT_HUD)

static func box(bg: Color, border := Color(0, 0, 0, 0), border_w := 0, radius := 4, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(border_w)
	s.border_color = border
	s.set_corner_radius_all(mini(radius, 1)) # Keep the same crisp edge at every menu scale.
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

## Menu button look: flat, with an accent bar on the left when hovered / focused.
static func menu_box(bg: Color, bar: Color, bar_w := 0) -> StyleBoxFlat:
	var s := box(bg, bar, 0, 1, 10)
	s.border_width_left = bar_w
	s.content_margin_left = 22
	return s

## The same three slashes mark each top-level menu. No extra texture or font.
static func masthead(text: String, size := 38, tint := ACCENT) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(size * 0.28))
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(size * 0.94, size * 0.70)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var h := mark.size.y
		var step := mark.size.x / 3.6
		for i in 3:
			var x := step * i
			mark.draw_colored_polygon(PackedVector2Array([Vector2(x, h), Vector2(x + step * 0.70, h),
				Vector2(x + step * 1.55, 0), Vector2(x + step * 0.85, 0)]), tint))
	row.add_child(mark)
	row.add_child(heading(text, size, TEXT))
	return row

## The leaning bar of the brand sign: marks, switches and the edge of full pages use the same slant.
static func leaning(c: CanvasItem, at: Rect2, tint: Color) -> void:
	var lean := minf(at.size.y * 0.36, at.size.x * 0.7)
	c.draw_colored_polygon(PackedVector2Array([at.position + Vector2(lean, 0), at.position + Vector2(at.size.x, 0),
		at.end - Vector2(lean, 0), at.position + Vector2(0, at.size.y)]), tint)

const BACKDROP := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec4 ink : source_color;
uniform float edge = 448.0;        // where the dark plane starts at half height, in pixels of a 1280 x 720 page
void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.4;
		c += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a) * 1.78) * 0.0035 * sqrt(float(i) + 0.5), 3.0).rgb;
	}
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	float k = min(size.x / 1280.0, size.y / 720.0);
	vec2 at = (SCREEN_UV - vec2(0.0, 0.5)) * size / k;
	float line = edge - 0.24 * at.y;
	float shade = mix(0.45, 0.94, smoothstep(line - 0.6, line + 0.6, at.x));
	COLOR = vec4(mix(c / 12.0 * 0.8, ink.rgb, shade), 1.0);
}
"""

## Ground of a full page: whatever is behind it, blurred and dark, with a darker plane right of a leaning edge.
## Costs one full-screen pass. Give the page's text at least 24 px distance from the edge.
static func backdrop(edge := 448.0) -> ColorRect:
	var ground := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BACKDROP
	mat.set_shader_parameter(&"ink", INK)
	mat.set_shader_parameter(&"edge", edge)
	ground.material = mat
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return ground

static func menu_shade(parent: Control) -> void:
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.anchor_right = 0.72
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.28, 1.0])
	ramp.gradient.colors = PackedColorArray([Color(INK, 0.97), Color(INK, 0.85), Color(INK, 0.0)])
	ramp.width = 256
	ramp.height = 4
	shade.texture = ramp
	parent.add_child(shade)

static func primary(b: Button) -> void:
	b.add_theme_font_override("font", head_font())
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_stylebox_override("normal", box(ACCENT, ACCENT, 0, 2, 10))
	b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.2), TEXT, 2, 2, 10))
	b.add_theme_stylebox_override("focus", box(ACCENT.lightened(0.14), TEXT, 2, 2, 10))
	b.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.1), INK, 1, 2, 10))
	for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(color, INK)

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = FONT_SIZE
	t.set_color("font_color", "Label", TEXT)
	for c in ["Button", "OptionButton", "CheckButton", "CheckBox", "ColorPickerButton"]:
		t.set_color("font_color", c, TEXT)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_focus_color", c, Color.WHITE)
		t.set_color("font_pressed_color", c, ACCENT)
		t.set_stylebox("normal", c, box(PANEL_LIGHT, EDGE, 1, 2, 9))
		t.set_stylebox("hover", c, box(PANEL_LIGHT.lightened(0.08), ACCENT, 1))
		t.set_stylebox("pressed", c, box(PANEL_LIGHT.lerp(ACCENT, 0.12), ACCENT, 1))
		t.set_stylebox("focus", c, box(Color(0, 0, 0, 0), ACCENT, 2))
		t.set_stylebox("disabled", c, box(Color(PANEL, 0.7), Color(TEXT, 0.04), 1))
	t.set_stylebox("normal", "CheckButton", box(Color(INK, 0.1), EDGE, 0, 2, 8))
	t.set_stylebox("pressed", "CheckButton", box(Color(ACCENT, 0.08), ACCENT, 0, 2, 8))
	t.set_stylebox("hover_pressed", "CheckButton", box(PANEL_LIGHT, ACCENT, 1, 2, 8))
	# Big menu buttons (title, pause, summary): type variation "MenuButtonBig".
	t.set_type_variation("MenuButtonBig", "Button")
	t.set_font("font", "MenuButtonBig", head_font())
	t.set_font_size("font_size", "MenuButtonBig", 30)
	t.set_constant("h_separation", "MenuButtonBig", 10)
	t.set_color("font_color", "MenuButtonBig", TEXT)
	t.set_color("font_hover_color", "MenuButtonBig", INK)
	t.set_color("font_focus_color", "MenuButtonBig", INK)
	t.set_color("font_pressed_color", "MenuButtonBig", INK)
	t.set_color("font_disabled_color", "MenuButtonBig", TEXT_DIM)
	t.set_stylebox("normal", "MenuButtonBig", menu_box(Color(INK, 0), ACCENT))
	t.set_stylebox("hover", "MenuButtonBig", menu_box(ACCENT, ACCENT))
	t.set_stylebox("focus", "MenuButtonBig", menu_box(ACCENT, ACCENT))
	t.set_stylebox("pressed", "MenuButtonBig", menu_box(ACCENT.darkened(0.12), ACCENT))
	t.set_stylebox("disabled", "MenuButtonBig", menu_box(Color(INK, 0), ACCENT))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, EDGE, 1, 3, 22))
	t.set_stylebox("panel", "TabContainer", box(Color(INK, 0.68), EDGE, 0, 0, 14))
	var selected := box(PANEL_LIGHT, ACCENT, 0, 0, 12)
	selected.border_width_bottom = 3
	t.set_stylebox("tab_selected", "TabContainer", selected)
	t.set_stylebox("tab_unselected", "TabContainer", box(Color(INK, 0.2), EDGE, 0, 0, 12))
	t.set_stylebox("tab_hovered", "TabContainer", box(PANEL_LIGHT, EDGE, 0, 0, 12))
	t.set_stylebox("tab_focus", "TabContainer", box(Color(INK, 0), ACCENT, 1, 0, 12))
	t.set_font("font", "TabContainer", head_font())
	t.set_font_size("font_size", "TabContainer", 22)
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0, 3, 3))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, Color(0, 0, 0, 0), 0, 3, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT.lightened(0.2), Color(0, 0, 0, 0), 0, 3, 3))
	t.set_stylebox("separator", "HSeparator", box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 0, 0))
	t.set_constant("separation", "HSeparator", 14)
	var sb := box(TEXT_DIM, EDGE, 0, 1, 0)
	t.set_stylebox("grabber", "VScrollBar", sb)
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, Color(0, 0, 0, 0), 0, 3, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT.lightened(0.15), Color(0, 0, 0, 0), 0, 3, 0))
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 3, 2))
	t.set_stylebox("panel", "TooltipPanel", box(PANEL, ACCENT_DIM, 1, 1, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 18)
	return t

static func label(text: String, dim := false, size := 0) -> Label:
	var l := Label.new()
	l.text = text
	if dim:
		l.add_theme_color_override("font_color", TEXT_DIM)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l

## Condensed-bold heading in the accent colour (or `col`).
static func heading(text: String, size := 40, col := ACCENT) -> Label:
	var l := label(text, false, size)
	l.add_theme_font_override("font", head_font())
	l.add_theme_color_override("font_color", col)
	return l

## Large flat menu button (title / pause / summary).
static func big_button(text: String, cb: Callable, height := 54.0) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"MenuButtonBig"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void:
		if b.is_inside_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())
	return b

## Thin accent rule under headings.
static func rule(width := 64.0, col := ACCENT) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size = Vector2(width, 3)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Anchors stay in logical menu coordinates. A short window can still show the last action.
static func menu_surface(parent: Control, minimum: Vector2) -> Control:
	var surface := Control.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(surface)
	var resize := func() -> void:
		var ratio := parent.size / minimum
		var k := clampf(minf(ratio.x, ratio.y), 0.01, 1.15)
		surface.scale = Vector2.ONE * k
		surface.size = parent.size / k
	parent.resized.connect(resize)
	resize.call()
	return surface

## A page comes in over 0.12 s instead of from one frame to the next. It takes input from the first frame on.
static func arrive(page: CanvasItem) -> void:
	if not page.is_inside_tree() or not (load("res://game/fx/juice.gd") as GDScript).on(&"menu"):
		return
	page.modulate.a = 0.0
	var tw := page.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(page, "modulate:a", 1.0, 0.12)

## Staggered fade-in for a column of controls (containers own positions, so only alpha animates).
## Runs while the tree is paused.
static func intro(nodes: Array, delay := 0.0, step := 0.045) -> void:
	for i in nodes.size():
		var c := nodes[i] as CanvasItem
		if c == null or not c.is_inside_tree():
			continue
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(delay + step * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# ---------- HUD drawing helpers (shared by every procedural HUD layer) ----------
## A soft, feathered shadow keeps small outlined glyphs legible on a bright floor.
static func hud_shadow(c: CanvasItem, bounds: Rect2) -> void:
	if _hud_shade == null:
		_hud_shade = GradientTexture2D.new()
		_hud_shade.width = 96
		_hud_shade.height = 48
		_hud_shade.fill = GradientTexture2D.FILL_RADIAL
		_hud_shade.fill_from = Vector2(0.5, 0.5)
		_hud_shade.fill_to = Vector2(1.0, 0.5)
		_hud_shade.gradient = Gradient.new()
		_hud_shade.gradient.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
		_hud_shade.gradient.colors = PackedColorArray([Color(INK, 0.54), Color(INK, 0.38), Color(INK, 0.0)])
	c.draw_texture_rect(_hud_shade, bounds, false)

## Matching grenade and dodge indicators. The arc tracks elapsed time; numbers show what remains.
static func ability(c: CanvasItem, pos: Vector2, k: float, action: StringName, seconds: float, total: float, label := "") -> void:
	var grenade := action == &"grenade"
	var color := TEXT if grenade else ACCENT
	var r := maxf(7.0, 11.0 * k)
	var line := maxf(1.5, 2.0 * k)
	var ready := seconds <= 0.0
	var progress := clampf(1.0 - seconds / maxf(total, 0.001), 0.0, 1.0)
	c.draw_circle(pos, r + line, Color(INK, 0.68), true, -1.0, true)
	c.draw_arc(pos, r, 0.0, TAU, 32, Color(TEXT, 0.25), line, true)
	if progress > 0.0:
		c.draw_arc(pos, r, -PI * 0.5, -PI * 0.5 + progress * TAU, 32, Color(color, 0.78 if ready else 1.0), line, true)
	var glyph := color if ready else TEXT_DIM
	var m := 0.55 * r
	if grenade:
		var shell := pos + Vector2(-0.09, 0.16) * r
		c.draw_circle(shell, r * 0.47, glyph, true, -1.0, true)
		c.draw_polyline(PackedVector2Array([pos + Vector2(-0.33, -0.46) * r, pos + Vector2(0.20, -0.46) * r, pos + Vector2(0.56, -0.08) * r]), glyph, line, true)
		c.draw_line(shell + Vector2(-0.42, 0) * r, shell + Vector2(0.42, 0) * r, INK, maxf(1.0, k))
	else:
		for shift in [-0.52, 0.12]:
			var a := pos + Vector2(r * shift, 0.0)
			c.draw_polyline(PackedVector2Array([a - Vector2(0.0, m), a + Vector2(m * 0.80, 0.0), a + Vector2(0.0, m)]), glyph, line, true)
	var text := label if label != "" else Keybinds.prompt(action) if ready else "%.1fs" % (ceilf(seconds * 10.0) * 0.1)
	var fs := maxi(11, roundi(18.0 * k))
	var available := 53.0 * k
	fs = maxi(8, mini(fs, floori(fs * available / maxf(text_width(text, fs), 1.0))))
	hud_text(c, text, pos + Vector2(r + 7.0 * k, fs * 0.34), fs, TEXT if ready else color, HORIZONTAL_ALIGNMENT_LEFT, available)

## Flat graphite plates have one fine lit edge. Drawing directly avoids a StyleBox allocation every frame.
static func hud_plate(c: CanvasItem, r: Rect2, k: float, alpha := 1.0, accent := Color(0, 0, 0, 0)) -> void:
	var edge := maxf(1.0, roundf(k))
	c.draw_rect(r, Color(INK, 0.90 * alpha))
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, edge)), Color(TEXT, 0.16 * alpha))
	if accent.a > 0.0:
		c.draw_rect(Rect2(r.position, Vector2(maxf(2.0, roundf(3.0 * k)), r.size.y)), Color(accent, accent.a * alpha))

## Keep the award stack below the five optional kill notifications even with large HUD text.
static func award_anchor(size: Vector2, k: float) -> Vector2:
	return Vector2(size.x - 40.0 * k, maxf(size.y * 0.17, 166.0 * k))

## Partial segments preserve fractional Push gains. A style chain uses whole steps instead.
static func segments(c: CanvasItem, r: Rect2, count: int, fraction: float, color: Color, alpha := 1.0) -> void:
	var gap := maxf(1.0, roundf(r.size.y * 0.28))
	var step := (r.size.x + gap) / maxf(count, 1)
	var fill := clampf(fraction, 0.0, 1.0) * count
	if step <= gap:
		return
	for i in count:
		var slot := Rect2(r.position.x + i * step, r.position.y, step - gap, r.size.y)
		c.draw_rect(slot, Color(TEXT, 0.24 * alpha))
		if fill > i:
			slot.size.x *= minf(1.0, fill - i)
			c.draw_rect(slot, Color(color, alpha))

## HUD text with a soft outline. `width` < 0 = left aligned at `pos`; otherwise aligned inside [pos.x, pos.x + width].
static func hud_text(c: CanvasItem, s: String, pos: Vector2, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font: Font = null) -> void:
	var f := font if font != null else hud_font()
	c.draw_string_outline(f, pos, s, align, width, size, maxi(2, size / 9), Color(0, 0, 0, col.a * 0.55))
	c.draw_string(f, pos, s, align, width, size, col)

static func text_width(s: String, size: int, font: Font = null) -> float:
	return (font if font != null else hud_font()).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
