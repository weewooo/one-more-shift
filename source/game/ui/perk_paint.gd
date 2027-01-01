extends RefCounted
## Draws the perk choice in the units of its 1920 x 1080 design, pinned to the left edge. Type is drawn at its real pixel
## size and placed by its ink, edges are smoothed here: the 2D view has no anti-aliasing of its own.

const INK := Color("09151f")          ## plates, digits on a light tile
const RAIL := Color("0f202d")
const STRIP := Color("152b39")        ## status and waiting
const SHADOW := Color("03111ba8")
const TEXT := Color("f1f5f4")
const SOFT := Color("c2d1d8")
const SLASH := Color("96adbb")
const EMPTY := Color("435664")
const DIVIDER := Color("597281")
const RULE := Color("304755")
const AMBER := Color("f5a838")
const VITAL := Color("91e7ad")
const COST := Color("ff5242")
const SMALLEST := 20
const CAP := 0.7                      ## height of a capital in Barlow

var c: CanvasItem
var s := 1.0
var shift := Vector2.ZERO
var alpha := 1.0
static var _spaced := {}
var _icons := {}
var _known := {}                      ## measured words: [font, text, pixels] -> Vector2

func begin(on: CanvasItem, size: Vector2) -> void:
	c = on
	s = scale_for(size)
	shift = Vector2(0.0, roundf((size.y - 1080.0 * s) * 0.5))
	alpha = 1.0

static func scale_for(size: Vector2) -> float:
	return minf(size.x / 1920.0, size.y / 1080.0)

static func to_stage(at: Vector2, size: Vector2) -> Vector2:
	var k := scale_for(size)
	return (at - Vector2(0.0, roundf((size.y - 1080.0 * k) * 0.5))) / k

# --- shapes -------------------------------------------------------------------------------------------------------------

func poly(points: PackedVector2Array, color: Color) -> void:
	var at := PackedVector2Array()
	for p in points:
		at.append((p * s + shift).round())
	var n := at.size()
	var turn := 0.0
	for i in n:
		turn += at[i].cross(at[(i + 1) % n])
	var all := PackedVector2Array()
	var tones := PackedColorArray()
	var full := Color(color, color.a * alpha)
	for grow: float in [-0.5, 0.5]:
		for i in n:
			var a := (at[i] - at[i - 1]).orthogonal().normalized() * signf(turn)
			var b := (at[(i + 1) % n] - at[i]).orthogonal().normalized() * signf(turn)
			all.append(at[i] + (a + b) / maxf(1.0 + a.dot(b), 0.3) * grow)
			tones.append(full if grow < 0.0 else Color(full, 0.0))
	var inner := Geometry2D.triangulate_polygon(all.slice(0, n))
	if inner.is_empty():
		return
	for i in n:
		var j := (i + 1) % n
		inner.append_array([i, j, n + i, j, n + j, n + i])
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), inner, all, tones)

func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	poly([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)], color)

func plate(y: float, w: float, h: float, cut: float, color := INK) -> void:
	poly([Vector2(0, y + 7), Vector2(w - 3, y + 7), Vector2(w - cut + 2, y + h + 7), Vector2(0, y + h + 7)], SHADOW)
	poly([Vector2(0, y), Vector2(w, y), Vector2(w - cut, y + h), Vector2(0, y + h)], color)

## Leaning stroke between two words.
func slash(x: float, y: float, h := 22.0) -> void:
	var lean := h * 8.0 / 22.0
	poly([Vector2(x + lean, y), Vector2(x + lean + 3, y), Vector2(x + 3, y + h), Vector2(x, y + h)], SLASH)

func arrow(x: float, y: float, w: float) -> void:
	poly([Vector2(x, y - 3), Vector2(x + w - 13, y - 3), Vector2(x + w - 19, y - 10), Vector2(x + w - 10, y - 10), Vector2(x + w, y),
		Vector2(x + w - 10, y + 10), Vector2(x + w - 19, y + 10), Vector2(x + w - 13, y + 3), Vector2(x, y + 3)], SOFT)

func icon(id: StringName, x: float, y: float, size: float) -> void:
	if not _icons.has(id):             # a drawing does not keep its picture alive
		var file := "res://assets/ui/perks/%s.svg" % id
		_icons[id] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	if _icons[id] != null:
		c.draw_texture_rect(_icons[id], Rect2((Vector2(x, y) * s + shift).round(), Vector2.ONE * roundf(size * s)), false, Color(1, 1, 1, alpha))

# --- type ---------------------------------------------------------------------------------------------------------------

func _font(font: Font, track: float) -> Font:
	var gap := roundi(track * s)
	if gap == 0:
		return font
	var key := [font, gap]
	if not _spaced.has(key):
		var wide := FontVariation.new()
		wide.base_font = font
		wide.spacing_glyph = gap
		_spaced[key] = wide
	return _spaced[key]

## x = empty pixels before the first stroke, y = width from first to last stroke.
func _ink(font: Font, text: String, px: int) -> Vector2:
	var key := [font, text, px]
	if not _known.has(key):
		_known[key] = _measure(font, text, px)
	return _known[key]

static func _measure(font: Font, text: String, px: int) -> Vector2:
	var line := TextLine.new()
	line.add_string(text, font, px)
	var ts := TextServerManager.get_primary_interface()
	var glyphs := ts.shaped_text_get_glyphs(line.get_rid())
	if glyphs.is_empty():
		return Vector2.ZERO
	var first: Dictionary = glyphs[0]
	var last: Dictionary = glyphs[-1]
	var size := Vector2i(px, 0)
	var left := ts.font_get_glyph_offset(first.font_rid, size, first.index).x if (first.font_rid as RID).is_valid() else 0.0
	var right: float = last.advance
	if (last.font_rid as RID).is_valid():
		right = ts.font_get_glyph_offset(last.font_rid, size, last.index).x + ts.font_get_glyph_size(last.font_rid, size, last.index).x
	var total := 0.0
	for g: Dictionary in glyphs:
		total += g.advance * int(g.repeat)
	return Vector2(left, total - float(last.advance) + right - left)

func width(text: String, size: int, font: Font, track := 0.0) -> float:
	return _ink(_font(font, track), text, roundi(size * s)).y / s

## Largest size up to `size` at which the text fits the width.
func fit(text: String, w: float, size: int, font: Font, track := 0.0) -> int:
	while size > SMALLEST and width(text, size, font, track) > w:
		size -= 1
	return size

func shorten(text: String, w: float, size: int, font: Font, track := 0.0) -> String:
	if width(text, size, font, track) <= w:
		return text
	while text.length() > 1 and width(text + "…", size, font, track) > w:
		text = text.left(-1).strip_edges()
	return text + "…"

## Text in a box, centred on the height of its capitals. Returns its right edge.
func text(words: String, x: float, y: float, w: float, h: float, size: int, color := TEXT, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, track := 0.0) -> float:
	if words.is_empty():
		return x
	font = UiStyle.head_font() if font == null else font
	size = fit(words, w, size, font, track)
	var px := roundi(size * s)
	var face := _font(font, track)
	var ink := _ink(face, words, px)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (w - ink.y / s) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += w - ink.y / s
	var at := Vector2(x * s - ink.x, (y + h * 0.5) * s + CAP * px * 0.5) + shift
	c.draw_string(face, at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(color, color.a * alpha))
	return x + ink.y / s
