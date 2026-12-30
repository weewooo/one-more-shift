class_name HintFeed
extends CanvasLayer
## First-minute contextual hints (hook, kick, barrel, glass, grenade). Each is shown once (saved in the `hints_seen` bitmask),
## only in hall 1 during the first HINT_WINDOW seconds of a run, and the whole feature has a settings toggle (`hints`).

const HINT_WINDOW := 90.0
const SHOW_TIME := 4.5
const HOOK := 1
const KICK := 2
const BARREL := 4
const GLASS := 8
const GRENADE := 16
const TEXTS := {
	HOOK: "{grapple}   Pull an enemy or swing from an anchor.  Hold: carry him",
	KICK: "{kick}   Kick enemies into spikes or red barrels",
	BARREL: "Shoot red barrels or kick them into a wall to detonate",
	GLASS: "Shoot a window to break it, then jump through",
	GRENADE: "{grenade}   Throw a grenade at a group of enemies",
}

var current := 0
var _left := 0.0
var _ctl: Control
var _poll := 0.0
var run_time_source: RunStats

## Pure: which hint (bit) should show now, or 0. state: {run_time, room, enemy_dist, barrel_dist, glass_dist}.
static func pick(state: Dictionary, seen: int, enabled: bool) -> int:
	if not enabled or int(state.get("room", 1)) > 1 or float(state.get("run_time", 0.0)) > HINT_WINDOW:
		return 0
	if seen & KICK == 0 and float(state.get("enemy_dist", 999.0)) < 3.2:
		return KICK
	if seen & BARREL == 0 and float(state.get("barrel_dist", 999.0)) < 9.0:
		return BARREL
	if seen & GLASS == 0 and float(state.get("glass_dist", 999.0)) < 7.0:
		return GLASS
	if seen & HOOK == 0 and CombatRules.current().hook and float(state.get("run_time", 0.0)) > 12.0 and float(state.get("enemy_dist", 999.0)) < 30.0:
		return HOOK
	if seen & GRENADE == 0 and int(state.get("nearby", 0)) >= 2 and float(state.get("enemy_dist", 0.0)) > 6.0:
		return GRENADE
	return 0

static func text_for(bit: int) -> String:
	var s: String = TEXTS.get(bit, "")
	for a in [&"grapple", &"kick", &"grenade"]:
		s = s.replace("{%s}" % a, "[%s]" % Keybinds.prompt(a))
	return s

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_draw_hint)
	add_child(_ctl)

func _gs() -> Node:
	return get_node("/root/GameSettings")

func show_hint(bit: int) -> void:
	current = bit
	_left = SHOW_TIME
	var gs := _gs()
	gs.set_value(&"hints_seen", int(gs.get_value(&"hints_seen")) | bit, false)
	gs.save_later()
	_ctl.queue_redraw()

func _process(dt: float) -> void:
	if current != 0:
		_left -= dt
		if _left <= 0.0:
			current = 0
		_ctl.queue_redraw()
		return
	_poll -= dt
	if _poll > 0.0:
		return
	_poll = 0.3
	var bit := pick(_gather(), int(_gs().get_value(&"hints_seen")), _gs().get_value(&"hints") == true)
	if bit != 0:
		show_hint(bit)

func _gather() -> Dictionary:
	var st := {"nearby": 0, "run_time": 0.0, "room": 1, "enemy_dist": 999.0, "barrel_dist": 999.0, "glass_dist": 999.0}
	if run_time_source != null:
		st["run_time"] = float(run_time_source.data["time"])
		st["room"] = int(run_time_source.data["room"])
	var ps := get_tree().get_nodes_in_group(&"player")
	if ps.is_empty():
		return st
	var pos := (ps[0] as Node3D).global_position
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and e is Node3D and e.has_method("is_dead") and not e.is_dead():
			var distance := pos.distance_to((e as Node3D).global_position)
			st["enemy_dist"] = minf(st["enemy_dist"], distance)
			if distance < 20.0:
				st["nearby"] += 1
	for n in get_tree().get_nodes_in_group(&"lashable"):
		if n is ExplosiveBarrel:
			st["barrel_dist"] = minf(st["barrel_dist"], pos.distance_to((n as Node3D).global_position))
	for n in get_tree().get_nodes_in_group(&"glass"):
		if n is Node3D:
			st["glass_dist"] = minf(st["glass_dist"], pos.distance_to((n as Node3D).global_position))
	return st

func _draw_hint() -> void:
	if current == 0:
		return
	var k := clampf(_ctl.size.y / 1080.0, 0.6, 3.0) * float(_gs().get_value(&"hud_scale"))
	var font := UiStyle.hud_font()
	var size := int(26.0 * k)
	var s := text_for(current)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var a := clampf(_left / 0.5, 0.0, 1.0) * clampf((SHOW_TIME - _left) / 0.2, 0.0, 1.0)
	var pos := Vector2((_ctl.size.x - w) * 0.5, _ctl.size.y * 0.70)
	var plate := Rect2(pos + Vector2(-16 * k, -size - 6 * k), Vector2(w + 32 * k, size + 20 * k))
	UiStyle.hud_plate(_ctl, plate, k, a, UiStyle.ACCENT)
	UiStyle.hud_text(_ctl, s, pos, size, Color(UiStyle.TEXT, a))
