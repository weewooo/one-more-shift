extends RefCounted
## Draws the loading screen for shift_loading.gd in the look of the menu pages (docs/STYLE_UI.md): left of the leaning edge a
## still from the real game with the name of the mode, right of it keys, what is loading, the bar and a tip.
## Measures are in units of a 1280 x 720 picture, but text is set at its real pixel size and lines sit on whole pixels.
## So the screen is equally sharp at 720p and 4K, whatever 3D render scale the player chose.
## tests/loading_stills.gd makes the stills. They are read in the background and freed with the screen.
const DIR := "res://assets/ui/loading/"
const STILLS := {"zombie": "zombie", "push": "push", "endless": "city", "arena": "arena"}
const REST := "shift"          ## start, main menu and every mode without its own picture
const LEAN := 0.24             ## the edge leans like the brand sign, units per unit of height
const COLUMN := 350.0          ## width of the text on the right
const GAP := 14.0              ## from the edge to the column, measured at the top of the window
## Name on the screen, then what happens while: the files are read, the map is built, the scene opens.
const MODES := {
	"startup": ["", "Starting the game", "", ""],
	"main menu": ["", "Going back to the main menu", "", ""],
	"push": ["PUSH", "Reading the halls", "", "Opening the first hall"],
	"endless": ["ROAMING", "Reading the open world", "", "Building the streets around you"],
	"zombie": ["ZOMBIE", "Reading the map", "Building the freight yard", "Opening the yard"],
	"arena": ["ARENA", "Reading the arena", "", "Setting up the first wave"],
	"training": ["TRAINING", "Reading the range", "", "Setting up the targets"],
	"custom map": ["CUSTOM MAP", "Reading your map", "", "Putting your rooms together"],
	"shift": ["", "Loading", "", ""],
	"private session": ["PRIVATE MATCH", "Loading the match for both of you", "", "Opening the match"],
}
## Where it is, under the name.
const PLACES := {"push": "Hall after hall, straight ahead", "endless": "The open world", "zombie": "Calder Freight",
	"arena": "Wave after wave", "training": "The range", "private session": "You and a friend"}
## The keys that matter there: what they do, action.
const KEYS := {
	"push": [["Slide", &"crouch"], ["Grapple", &"grapple"], ["Kick", &"kick"], ["Swap gun", &"weapon_pickup"]],
	"endless": [["Grapple", &"grapple"], ["Slide", &"crouch"], ["Swap gun", &"weapon_pickup"], ["Kick", &"kick"]],
	"zombie": [["Buy, repair", &"weapon_pickup"], ["Reload", &"reload"], ["Grenade", &"grenade"], ["Dash", &"combat_roll"]],
	"arena": [["Grapple", &"grapple"], ["Slide", &"crouch"], ["Grenade", &"grenade"], ["Kick", &"kick"]],
	"training": [["Grapple", &"grapple"], ["Slide", &"crouch"], ["Dash", &"combat_roll"], ["Aim", &"ads"]],
}
enum Step { READ, BUILD, OPEN }
const DRIFT := 0.035           ## how much closer the still comes
const DRIFT_SECONDS := 16.0
const FADE := 0.2              ## seconds the still needs to come up once it is there

var mode := "startup"
var still: Texture2D
var unit := 1.0                ## pixels per unit
var shown := 0.0               ## the bar on the screen, it never runs back
var _wanted := ""              ## still that is being read
var _age := 0.0
var _fade := 0.0
var _drawn := false            ## the still was on the screen in full

func _init(for_mode := "startup") -> void:
	mode = for_mode
	_wanted = prepare(mode)
	_take()
	if still != null:
		_fade = 1.0

## The file for this window: 1920 x 1440 up to 1440 lines, above that twice the pixels, which take longer to read.
static func file_of(for_mode: String, lines: int) -> String:
	return DIR + STILLS.get(for_mode, REST) + ("" if lines > 1440 else "_1440") + ".webp"

## Starts to read the still in the background. Called as soon as a mode is chosen, so that it is there when the screen opens.
static func prepare(for_mode: String) -> String:
	var path := file_of(for_mode, DisplayServer.window_get_size().y)
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return ""
	var state := ResourceLoader.load_threaded_get_status(path)
	if state != ResourceLoader.THREAD_LOAD_IN_PROGRESS and state != ResourceLoader.THREAD_LOAD_LOADED \
			and ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
		return ""
	return path

## The window is about to stand still: show the picture in full now. True once it was drawn like that, or when there is none.
func settled() -> bool:
	if still != null:
		_fade = 1.0
	return _wanted.is_empty() and (still == null or _drawn)

func _take() -> void:
	if not _wanted.is_empty() and ResourceLoader.load_threaded_get_status(_wanted) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		still = ResourceLoader.load_threaded_get(_wanted) as Texture2D
		_wanted = ""

## A standstill of the main thread must not make the still jump, so one frame never counts for more than 1/30 s.
func advance(delta: float, progress: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)
	_age += dt
	_take()
	if still != null:
		_fade = minf(_fade + dt / FADE, 1.0)
	# Close in on the real progress and creep on a little when the loader reports nothing new.
	shown = maxf(shown, lerpf(shown, progress, 1.0 - exp(-10.0 * delta)))
	shown = maxf(shown, minf(shown + 0.015 * dt, 0.98))

## A still nobody waited for would stay in the loader.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _wanted.is_empty():
		ResourceLoader.load_threaded_get(_wanted)

func restart() -> void:
	shown = 0.0

static func title_of(mode_name: String) -> String:
	return MODES.get(mode_name, [mode_name.to_upper()])[0]

static func line_of(mode_name: String, step: Step) -> String:
	var lines: Array = MODES.get(mode_name, ["", "Loading", "", ""])
	return lines[1] if String(lines[1 + step]).is_empty() else lines[1 + step]

## Left x of the column on the right, in units. Wide windows get wider margins, like the menu pages.
static func column_x(area: Vector2) -> float:
	return area.x - maxf(90.0, (area.x - 1500.0) * 0.5) - COLUMN

static func edge_x(area: Vector2, y: float) -> float:
	return column_x(area) - GAP - LEAN * y

## bare: no keys and no bar, for a screen that draws its own lines there (from y 300 to 560 in the column).
func paint(on: Control, line: String, tip: String, bare := false) -> void:
	unit = minf(on.size.x / 1280.0, on.size.y / 720.0)
	var area := on.size / unit
	_ground(on, area, 0.94)
	_name(on, area)
	var x := column_x(area)
	_brand(on, Vector2(x, 76))
	if not bare:
		var y := 172.0
		for key: Array in KEYS.get(mode, []):
			var prompt := Keybinds.prompt(key[1])
			if prompt.is_empty():
				continue
			_text(on, UiStyle.body_font(), Vector2(x, y), key[0], 23, UiStyle.TEXT_DIM)
			_text(on, UiStyle.hud_font(), Vector2(x, y), prompt, 22, UiStyle.TEXT, COLUMN, 1, HORIZONTAL_ALIGNMENT_RIGHT)
			y += 40.0
		_text(on, UiStyle.body_font(), Vector2(x, 452), line, 23, UiStyle.TEXT, COLUMN)
		_bar(on, x, 474)
	_text(on, UiStyle.head_font(), Vector2(x, 534), "TIP", 17, UiStyle.TEXT_DIM)
	_text(on, UiStyle.body_font(), Vector2(x, 562), tip, 20, UiStyle.TEXT, COLUMN, 5)

## Returns where the buttons belong, in units.
func paint_error(on: Control) -> Vector2:
	unit = minf(on.size.x / 1280.0, on.size.y / 720.0)
	var area := on.size / unit
	_ground(on, area, 0.94)
	_name(on, area)
	var x := column_x(area)
	_brand(on, Vector2(x, 76))
	_text(on, UiStyle.head_font(), Vector2(x, 300), "COULD NOT LOAD", 38, UiStyle.DANGER)
	_text(on, UiStyle.body_font(), Vector2(x, 336), "Your progress is saved. Try again, or go back to the menu.", 20, UiStyle.TEXT, COLUMN, 3)
	return Vector2(x, 400)

func _px(units: float) -> int:
	return maxi(1, roundi(units * unit))

func _text(on: Control, font: Font, at: Vector2, text: String, size: float, color: Color, width := -1.0, lines := 1,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_multiline_string(font, (at * unit).round(), text, align, width * unit if width > 0.0 else -1.0, _px(size), lines, color)

## Three leaning strokes and the name of the game, as on every menu page.
func _brand(on: Control, at: Vector2) -> void:
	for i in 3:
		UiStyle.leaning(on, Rect2((at + Vector2(i * 6.3, -17)) * unit, Vector2(10.5, 17) * unit), UiStyle.ACCENT)
	_text(on, UiStyle.head_font(), at + Vector2(30, 0), UiStyle.PRODUCT_NAME, 24, UiStyle.TEXT)

## The name large on the picture. Without a mode it is the name of the game.
func _name(on: Control, area: Vector2) -> void:
	var left := area.x - column_x(area) - COLUMN       # the margin of the right side
	var name := title_of(mode)
	var font := UiStyle.head_font()
	var place: String = PLACES.get(mode, "")
	var base := area.y - (52.0 if place.is_empty() else 84.0)
	var lines := ["ONE MORE", "SHIFT"] if name.is_empty() else [name]
	var room := edge_x(area, base) - 24.0 - left
	var size := 132.0
	for text: String in lines:
		size = minf(size, 132.0 * room / (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 132).x))
	for i in lines.size():
		_text(on, font, Vector2(left - 3, base - (lines.size() - 1 - i) * size * 0.92), lines[i], size,
				UiStyle.ACCENT if name.is_empty() and i == 1 else UiStyle.TEXT)
	if not place.is_empty():
		_text(on, UiStyle.body_font(), Vector2(left, area.y - 48), place, 23, UiStyle.TEXT)

## A thin line, its mark and the share beside the text above it.
func _bar(on: Control, x: float, y: float) -> void:
	var share := clampf(shown, 0.0, 1.0)
	var from := (Vector2(x, y) * unit).round()
	var long := roundf(COLUMN * unit)
	on.draw_rect(Rect2(from, Vector2(long, _px(2))), Color(UiStyle.TEXT, 0.22))
	on.draw_rect(Rect2(from, Vector2(roundf(long * share), _px(2))), UiStyle.ACCENT)
	UiStyle.leaning(on, Rect2(from + Vector2(long * share - 5.0 * unit, -8.0 * unit), Vector2(10, 18) * unit), UiStyle.ACCENT)

## The still fills everything left of the edge and comes slowly closer. The rest is nearly black.
func _ground(on: Control, area: Vector2, dark: float) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, on.size), UiStyle.INK)
	var top := edge_x(area, 0.0)
	var low := edge_x(area, area.y)
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(top, 0) * unit, Vector2(low, area.y) * unit, Vector2(0, on.size.y)])
	if still != null:
		var real := still.get_size()
		var room := Vector2(top, area.y) * unit
		var way := smoothstep(0.0, 1.0, minf(_age / DRIFT_SECONDS, 1.0))
		var zoom := maxf(room.x / real.x, room.y / real.y) * (1.0 + DRIFT * way)
		var from := (room - real * zoom) * Vector2(0.5, 0.45)
		var spots := PackedVector2Array()
		for p in shape:
			spots.append((p - from) / (real * zoom))
		on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		on.draw_polygon(shape, PackedColorArray([Color(1, 1, 1, _fade)]), spots, still)
		_drawn = _fade >= 1.0
	# Quiet ground for the name, without a visible edge.
	var steps := 16
	for i in steps:
		var a := float(i) / steps
		var b := float(i + 1) / steps
		var y0 := area.y - 300.0 * (1.0 - a)
		var y1 := area.y - 300.0 * (1.0 - b)
		var c0 := Color(UiStyle.INK, 0.8 * smoothstep(0.0, 1.0, a))
		var c1 := Color(UiStyle.INK, 0.8 * smoothstep(0.0, 1.0, b))
		on.draw_polygon(PackedVector2Array([Vector2(0, y0) * unit, Vector2(edge_x(area, y0), y0) * unit, Vector2(edge_x(area, y1), y1) * unit, Vector2(0, y1) * unit]),
				PackedColorArray([c0, c0, c1, c1]))
