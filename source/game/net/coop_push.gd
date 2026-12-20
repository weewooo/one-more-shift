extends RefCounted
## Unranked team Push. Never touch the local daily flag, unlocks or solo board.
## Reliable snapshots carry action ticks, so the two peers can apply the solo
## hold and drain rules without accumulating frame-rate-dependent drift.
const Route := preload("res://game/world/coop_route.gd")
const KILL_REWARD := 100
# Resolve the exported resource when a match starts, after the title has loaded.
var _tuning := load("res://game/data/push_tuning.tres") as PushTuning
var scorer := PushScorer.new(_tuning)
var _projection := PushScorer.new(_tuning)
var _last_action := 0
var _kills := 0

static func active(mode: String) -> bool:
	return mode in ["push", "daily", "custom"]

static func host_data(mode: String) -> Dictionary:
	if mode == "daily":
		var key := DailySeed.today_key()
		return {"key": key, "seed": DailySeed.seed_for(key)}
	if mode == "custom":
		var editor := load("res://game/ui/route_editor.gd") as GDScript
		var saved: Dictionary = editor._read_route()
		if not saved.is_empty():
			return sanitize(mode, {"seed": saved.seed, "rooms": saved.rooms})
	return {}

static func _calendar(key: String) -> bool:
	if key.length() != 10 or key[4] != "-" or key[7] != "-":
		return false
	var year := key.left(4).to_int()
	var month := key.substr(5, 2).to_int()
	var day := key.right(2).to_int()
	if year < 1 or month < 1 or month > 12 or day < 1 or key != "%04d-%02d-%02d" % [year, month, day]:
		return false
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	return day <= [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]

static func sanitize(mode: String, data: Dictionary) -> Dictionary:
	if data.size() != 2:
		return {}
	if mode == "custom" and ChunkGenerator.valid_route(data):
		for id: String in data.rooms:
			if not Route.IDS.has(StringName(id)):
				return {}
		return {"seed": int(data.seed), "rooms": data.rooms.duplicate()}
	if mode == "daily" and data.get("key") is String and _calendar(data.key):
		var seed_value := DailySeed.seed_for(data.key)
		if typeof(data.get("seed")) in [TYPE_INT, TYPE_FLOAT] and data.seed == seed_value:
			return {"key": data.key, "seed": seed_value}
	return {}

func _advance(stamp: int) -> void:
	scorer.tick(maxi(0, stamp - _last_action) / float(Wire.TICK_RATE))
	_last_action = maxi(stamp, _last_action)

func reach(hall: int, stamp: int) -> int:
	if hall > scorer.halls:
		_advance(stamp)
		scorer.reach_hall(hall)
	return scorer.score

func kill(points: int, stamp: int) -> int:
	_advance(stamp)
	scorer.add_points(points)
	_kills += 1
	return scorer.score

## A preview is isolated from live state. Even a rejected award or a client
## that renders one frame ahead of the server must not consume the combo.
func _preview(stamp: int) -> PushScorer:
	_projection.idle = 0.0
	_projection.mult = scorer.mult
	_projection._drain_from = scorer.mult
	_projection.score = 0
	_projection.chain = 0
	_projection.tick(maxi(0, stamp - _last_action) / float(Wire.TICK_RATE))
	return _projection

func accept(current: int, total: int, points: int, stamp: int) -> bool:
	if stamp < _last_action or current < scorer.halls or current > scorer.halls + 1:
		return false
	if total == _kills:
		if points != scorer.score:
			return false
		reach(current, stamp)
		return true
	if total != _kills + 1 or current != scorer.halls:
		return false
	if points != scorer.score + _preview(stamp).add_points(KILL_REWARD):
		return false
	kill(KILL_REWARD, stamp)
	return true

func label(stamp: int) -> String:
	return "x%.1f" % _preview(stamp).mult
