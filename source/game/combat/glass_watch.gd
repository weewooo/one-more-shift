class_name GlassWatch
extends Node
## Player child. Notices panes of group `glass` that broke (no edit to the world script) and the player crossing a broken pane.
## Crossing a pane that broke in the last CROSS_WINDOW s slows the enemies in view (per-entity LocalTime, never Engine.time_scale)
## and feeds the skillshot tags `glass_breach` (any kill soon after a break) and `glass_jump` (kill soon after crossing).

const CROSS_WINDOW := 2.5      ## s after a break in which a crossing counts
const BREACH_TAG_TIME := 4.0   ## s a break keeps tagging kills
const JUMP_TAG_TIME := 2.5     ## s a crossing keeps tagging kills
const SLOW_SCALE := 0.4
const SLOW_TIME := 0.6
const SLOWMO_ID := &"glass_jump"

static var last_break := -999.0    ## seconds (real clock) of the newest observed break
static var last_cross := -999.0

var player: Node3D
var camera: Camera3D
var _broken_at := {}   ## pane instance id -> time first seen broken
var _side := {}        ## pane instance id -> last sign of the player's side

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func tags() -> Array:
	var t: Array = []
	var n := now()
	if n - last_break <= BREACH_TAG_TIME:
		t.append("glass_breach")
	if n - last_cross <= JUMP_TAG_TIME:
		t.append("glass_jump")
	return t

static func reset() -> void:
	last_break = -999.0
	last_cross = -999.0

func _physics_process(_dt: float) -> void:
	if player == null:
		return
	var pp := player.global_position + Vector3.UP
	for g in get_tree().get_nodes_in_group(&"glass"):
		var pane: Node3D = g as Node3D   # duck typed: BreakableGlass pulls autoloads that do not compile in the unit-test runner
		if pane == null or not pane.has_method("normal"):
			continue
		var id := pane.get_instance_id()
		if not bool(pane.get("broken")):
			_broken_at.erase(id)
			_side.erase(id)
			continue
		if not _broken_at.has(id):
			_broken_at[id] = now()
			last_break = now()
		var s := signf((pp - pane.global_position).dot(pane.call("normal")))
		var prev: float = _side.get(id, 0.0)
		_side[id] = s
		if prev != 0.0 and s != prev and now() - float(_broken_at[id]) <= CROSS_WINDOW and pane.call("_inside", pp, 0.5, 1.5):
			cross()

## Player passed through a freshly broken pane.
func cross() -> void:
	last_cross = now()
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is Node3D and is_instance_valid(e) and (camera == null or camera.is_position_in_frustum((e as Node3D).global_position + Vector3.UP)):
			Launch.slowmo(e, SLOWMO_ID, SLOW_SCALE, SLOW_TIME)
