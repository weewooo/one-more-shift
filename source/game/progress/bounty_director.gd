class_name BountyDirector
extends CanvasLayer
## Optional Endless event: now and then one living enemy at mid range becomes a bounty. It carries a warm glow (a small
## light on the body, no HUD marker, GAME_DESIGN R40) and pays the Bounty Hunter skillshot (+ammo) when the player kills
## it. Ignoring it costs nothing: after LIFETIME seconds the mark fades (R5: optional goals, never gates).
## Pure selection/timing helpers are static (headless-testable); the node only applies them.

const FIRST_DELAY := 35.0
const INTERVAL := Vector2(55.0, 85.0)   ## seconds between a resolved bounty and the next one (seeded)
const LIFETIME := 40.0
const MIN_ALIVE := 3                    ## only when a fight is going on
const RANGE := Vector2(12.0, 45.0)      ## metres from the player
const BANNER_TIME := 3.0
const GLOW := Color(1.0, 0.55, 0.15)

var rng := RandomNumberGenerator.new()
var target: Node3D
var next_in := FIRST_DELAY
var life := 0.0
var banner := ""
var banner_left := 0.0
var collected := 0
var _light: OmniLight3D
var _ctl: Control

## Pure: index of the enemy to mark in `cands` ([{dist, alive}]), or -1. Prefers the far half of the range so the player
## has to move for it; `roll` in [0, 1) picks among the valid ones.
static func pick(cands: Array, roll: float) -> int:
	var valid: Array = []
	for i in cands.size():
		var c: Dictionary = cands[i]
		var d := float(c.get("dist", 999.0))
		if bool(c.get("alive", false)) and d >= RANGE.x and d <= RANGE.y:
			valid.append(i)
	var alive := cands.filter(func(c: Dictionary) -> bool: return bool(c.get("alive", false))).size()
	if valid.is_empty() or alive < MIN_ALIVE:
		return -1
	valid.sort_custom(func(a: int, b: int) -> bool: return float(cands[a]["dist"]) > float(cands[b]["dist"]))
	var half := maxi(1, ceili(valid.size() * 0.5))
	return valid[clampi(int(roll * half), 0, half - 1)]

static func next_delay(roll: float) -> float:
	return lerpf(INTERVAL.x, INTERVAL.y, clampf(roll, 0.0, 1.0))

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var daily := DailySeed.active(get_tree())
	if daily.is_empty():
		rng.randomize()
	else:
		rng.seed = int(daily["seed"])
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_draw_banner)
	add_child(_ctl)
	get_node("/root/Events").killed.connect(_on_killed)

func _process(dt: float) -> void:
	if banner_left > 0.0:
		banner_left -= dt
		_ctl.queue_redraw()
	if target != null:
		if not is_instance_valid(target) or not target.is_inside_tree() or _dead(target):
			_clear("")
			return
		life -= dt
		if _light != null:
			_light.light_energy = 1.4 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		if life <= 0.0:
			_clear("Bounty slipped away")
		return
	next_in -= dt
	if next_in <= 0.0:
		next_in = 4.0   # retry soon if no valid candidate right now
		_try_mark()

func _try_mark() -> void:
	var ps := get_tree().get_nodes_in_group(&"player")
	if ps.is_empty():
		return
	var p := (ps[0] as Node3D).global_position
	var nodes: Array = []
	var cands: Array = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is Node3D and e.has_method("is_dead"):
			nodes.append(e)
			cands.append({"dist": (e as Node3D).global_position.distance_to(p), "alive": not e.is_dead() and not e.has_meta(&"bounty")})
	var i := pick(cands, rng.randf())
	if i < 0:
		return
	mark(nodes[i])

func mark(e: Node3D) -> void:
	target = e
	life = LIFETIME
	e.set_meta(&"bounty", true)
	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.omni_range = 2.6
	_light.light_energy = 1.6
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.3, 0)
	e.add_child(_light)
	_banner("BOUNTY   a glowing enemy pays +%d" % _bounty_points())

func _on_killed(t: Node, info: Dictionary) -> void:
	if t == null or t != target:
		return
	if info.get("source") == "enemy":
		_clear.call_deferred("")
		return
	collected += 1
	_clear.call_deferred("BOUNTY COLLECTED")   # deferred: SkillshotEvaluator reads the meta in its own killed handler

func _clear(msg: String) -> void:
	if target == null and _light == null:
		return
	if is_instance_valid(target):
		target.remove_meta(&"bounty")
	if is_instance_valid(_light):
		_light.queue_free()
	_light = null
	target = null
	next_in = next_delay(rng.randf())
	if msg != "":
		_banner(msg)

static func _dead(n: Node) -> bool:
	return n.has_method("is_dead") and n.is_dead()

func _bounty_points() -> int:
	var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
	if set != null:
		for d in set.defs:
			if d.id == &"bounty_hunter":
				return d.points
	return 0

func _banner(s: String) -> void:
	banner = s
	banner_left = BANNER_TIME

## Top-left under the goal plate (RoomGoal: origin 42,38 size 300x94 at 1080p), HUD plate + HUD font, GLOW accent edge.
func _draw_banner() -> void:
	if banner_left <= 0.0 or banner == "":
		return
	var gs := get_node_or_null("/root/GameSettings")
	var k := clampf(_ctl.size.y / 1080.0, 0.6, 3.0) * (float(gs.get_value(&"hud_scale")) if gs != null else 1.0)
	var a := clampf(banner_left / 0.5, 0.0, 1.0)
	var size := int(20.0 * k)
	var w := UiStyle.text_width(banner, size)
	var r := Rect2(Vector2(42.0, 142.0) * k, Vector2(w + 40.0 * k, 40.0 * k))
	UiStyle.hud_plate(_ctl, r, k, a, GLOW)
	UiStyle.hud_text(_ctl, banner, r.position + Vector2(20.0 * k, 27.0 * k), size, Color(GLOW.r, GLOW.g, GLOW.b, a).lerp(Color(1, 1, 1, a), 0.25))
