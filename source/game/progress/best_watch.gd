class_name BestWatch
extends CanvasLayer
## Mid-run personal-best cue: the first time this run passes the stored best score, distance or hall, a short dim banner
## says so ("NEW BEST DISTANCE"). Only when a previous run exists; each key is announced once per run (kept in the
## RunStats data so it survives the reload between halls).

const KEYS := ["score", "distance", "room"]
const NAMES := {"score": "SCORE", "distance": "DISTANCE", "room": "HALL"}
const SHOW := 2.5
const POLL := 0.5

var stats: RunStats
var best: Dictionary = {}
var text := ""
var left := 0.0
var _poll := 0.0
var _loaded := false
var _ctl: Control

## Pure: keys whose run value now beats the stored best and were not announced yet.
static func crossed(best_rec: Dictionary, data: Dictionary, announced: Array) -> Array:
	var out: Array = []
	for k in KEYS:
		var b := float(best_rec.get(k, 0))
		if b > 0.0 and float(data.get(k, 0)) > b and not announced.has(k):
			out.append(k)
	return out

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_draw_banner)
	add_child(_ctl)

## The mode node joins the scene after the UI, so its record file is only known on the first poll.
func _load_best() -> void:
	_loaded = true
	var push := get_parent().get_parent().get_node_or_null("Push") as PushRun if get_parent() != null and get_parent().get_parent() != null else null
	var rec := RunRecords.load_records(push.records_path() if push != null else RunRecords.PATH)
	if int(rec.get("runs", 0)) > 0:
		best = rec["best"]

func _process(dt: float) -> void:
	if not _loaded:
		_load_best()
	if stats != null and not stats.data.get("ranked", true):
		if left > 0.0:
			left = 0.0
			_ctl.queue_redraw()
		return
	if left > 0.0:
		left -= dt
		_ctl.queue_redraw()
	_poll -= dt
	if _poll > 0.0 or best.is_empty() or stats == null:
		return
	_poll = POLL
	var announced: Array = stats.data.get_or_add("announced", [])
	var news := crossed(best, stats.data, announced)
	if news.is_empty():
		return
	announced.append_array(news)
	text = "NEW BEST " + " + ".join(news.map(func(k: String) -> String: return NAMES[k]))
	left = SHOW

func _draw_banner() -> void:
	if left <= 0.0:
		return
	var gs := get_node_or_null("/root/GameSettings")
	var k := clampf(_ctl.size.y / 1080.0, 0.6, 3.0) * (float(gs.get_value(&"hud_scale")) if gs != null else 1.0)
	var a := clampf(left / 0.5, 0.0, 1.0) * 0.85
	var font := ThemeDB.fallback_font
	var size := int(22.0 * k)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(_ctl.size.x * 0.5 - w * 0.5, _ctl.size.y * 0.24)
	_ctl.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(2, size / 9), Color(0, 0, 0, a * 0.6))
	_ctl.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UiStyle.ACCENT.r, UiStyle.ACCENT.g, UiStyle.ACCENT.b, a))
