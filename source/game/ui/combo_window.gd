class_name ComboWindow
extends CanvasLayer
## Combo window (MISSING B: "Kombo-Fenster mit sichtbarem Multiplikator"). Appears only while a style chain is alive: a
## small multiplier ("x1.50"), one pip per chain step and a thin bar that drains over the chain window. It fades out when
## the window closes, so it is never a permanent meter (GAME_DESIGN rejects those). Reads Events.skillshot payloads
## (`combo` level + `window` seconds, set by SkillshotScorer).

const FADE := 0.35
const POP := 0.18

var level := 0
var window := 0.0
var left := 0.0
var _pop := 0.0
var _ctl: Control
var _kick: Node

## Pure: what to draw for a level / time left. Returns {visible, alpha, fill, text, pips}.
static func view(lvl: int, time_left: float, win: float) -> Dictionary:
	if lvl <= 0 or win <= 0.0 or time_left <= 0.0:
		return {"visible": false, "alpha": 0.0, "fill": 0.0, "text": "", "pips": 0}
	var a := clampf(time_left / FADE, 0.0, 1.0)
	if lvl < 2:
		a *= 0.55   # a lone style award only hints that a chain has started
	return {"visible": true, "alpha": a, "fill": clampf(time_left / win, 0.0, 1.0),
		"text": "x%.2f" % SkillshotScorer.multiplier(lvl), "pips": mini(lvl, SkillshotScorer.MAX_CHAIN)}

func push(award: Dictionary) -> void:
	if not award.has("combo"):
		return
	var lvl := int(award["combo"])
	if lvl > level:
		_pop = POP
	level = lvl
	window = float(award.get("window", SkillshotScorer.CHAIN_WINDOW))
	left = window
	if lvl >= SkillshotScorer.MAX_CHAIN and is_inside_tree():
		var player := get_tree().get_first_node_in_group(&"player")
		_kick = player.get_node_or_null("Kick") if player != null else null

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_draw_window)
	add_child(_ctl)
	get_node("/root/Events").skillshot.connect(push)
	get_node("/root/Events").killed.connect(_after_kill)

func _after_kill(_target: Node, _info: Dictionary) -> void:
	if level > 0:
		_sync_chain.call_deferred()

## A plain kill can end a chain without producing another award. Read after all kill handlers ran.
func _sync_chain() -> void:
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group(&"player")
	var source := player.get_node_or_null("Skillshots") if player != null else null
	if source != null and source.has_method("chain_state"):
		var state: Vector2 = source.call("chain_state")
		level = int(state.x)
		left = state.y
		_ctl.queue_redraw()

func _charged() -> bool:
	return is_instance_valid(_kick) and float(_kick.get("overdrive")) > 0.0

func _process(dt: float) -> void:
	if left <= 0.0 and level == 0 and _kick == null:
		return
	if not _charged():
		_kick = null
	left = maxf(0.0, left - dt)
	_pop = maxf(0.0, _pop - dt)
	if left <= 0.0:
		level = 0
	_ctl.queue_redraw()

func _draw_window() -> void:
	var v := view(level, left, window)
	var charged := _charged()
	if not v["visible"] and not charged:
		return
	var gs := get_node_or_null("/root/GameSettings")
	var k := clampf(_ctl.size.y / 1080.0, 0.6, 3.0) * (float(gs.get_value(&"hud_scale")) if gs != null else 1.0)
	var a := 1.0 if charged else float(v["alpha"])
	var reduced: bool = gs != null and gs.get_value(&"flash_reduction") == true
	var col := Color(UiStyle.ACCENT.lerp(UiStyle.TEXT, 0.0 if reduced else 0.4 * _pop / POP), a)
	var size := maxi(12, roundi(18.0 * k))
	var title := "STYLE  " + str(v["text"]) if v["visible"] else ""
	var ready := "[%s]  KICK CHARGED" % Keybinds.prompt(&"kick") if charged else ""
	var pad := maxf(6.0, 10.0 * k)
	var title_w := UiStyle.text_width(title, size)
	var bar_w := 88.0 * k if v["visible"] else 0.0
	var w := title_w + bar_w + UiStyle.text_width(ready, size) + 2.0 * pad
	if v["visible"]:
		w += pad * (2.0 if charged else 1.0)
	var anchor := UiStyle.award_anchor(_ctl.size, k)
	var r := Rect2(anchor.x - w, anchor.y, w, maxf(18.0, 28.0 * k))
	UiStyle.hud_plate(_ctl, r, k, a * 0.9)
	var baseline := r.get_center().y + size * 0.35
	if v["visible"]:
		UiStyle.hud_text(_ctl, title, Vector2(r.position.x + pad, baseline), size, col)
		var bx := r.position.x + title_w + 2.0 * pad
		var track := Rect2(bx, r.get_center().y - 5.0 * k, bar_w, maxf(4.0, 7.0 * k))
		UiStyle.segments(_ctl, track, SkillshotScorer.MAX_CHAIN, float(v["pips"]) / SkillshotScorer.MAX_CHAIN, UiStyle.ACCENT, a)
		_ctl.draw_rect(Rect2(bx, track.end.y + k, bar_w * float(v["fill"]), maxf(1.0, k)), Color(UiStyle.TEXT, a))
	if charged:
		UiStyle.hud_text(_ctl, ready, Vector2(r.position.x, baseline), size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, w - pad)
