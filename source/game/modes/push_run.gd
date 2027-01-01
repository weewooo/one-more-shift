class_name PushRun
extends Node
## Score loop of Push, Daily and Roaming (DECISIONS 2026-12-17, proposal C). Added by endless.gd next to the UI root.
## `mode` picks the board and the personal bests: Push and Roaming never share a record. An own route is unranked.
## Score = skillshot points x multiplier (PushScorer); halls come from the encounter escalation (Events.encounter_tier_changed,
## fallback: streamer depth). Writes the push score/halls into RunStats so records, BestWatch and the summary use them.
## Death folds the run into PushBoard (all-time + Daily Push day) and emits Events.push_run_end for the summary.

const TUNING_PATH := "res://game/data/push_tuning.tres"
const EMIT_HZ := 15.0
const BOARDS := {&"push": "user://push_halls.cfg", &"roaming": "user://roaming_board.cfg"}
const TITLES := {&"push": "PUSH", &"roaming": "ROAMING", &"route": "OWN ROUTE"}

var mode: StringName = &"push"

var tuning: PushTuning
var scorer: PushScorer
var board: Dictionary = {}
var ranked := true
var solo_progress := false
var arena_reached := false
var best := 0              ## all-time best push score before this run (meter delta)
var day_key := ""          ## DailySeed key when this is a Daily Push run
var meter: PushMeter
var result: Dictionary = {}   ## filled at death (push_run_end payload)
var _emit_left := 0.0
var _poll_left := 0.0
var _ended := false
var _ev: Node   ## Events autoload (by path: the script stays loadable in `-s` test runs)

func title() -> String:
	return "DAILY PUSH" if not day_key.is_empty() else TITLES.get(mode, "PUSH")

func board_path() -> String:
	return BOARDS.get(mode, PushBoard.PATH)

func records_path() -> String:
	return RunRecords.path_for(mode)

## Banner, hunter warnings and the help with two empty guns, straight chain only.
func watch(enc: PushEncounters) -> void:
	var banner := (load("res://game/ui/push_banner.gd") as GDScript).new() as CanvasLayer
	banner.name = "PushBanner"
	add_child(banner)
	banner.call("listen", enc)
	var empty := (load("res://game/ui/empty_guns.gd") as GDScript).new() as CanvasLayer
	empty.name = "EmptyGuns"
	add_child(empty)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	tuning = load(TUNING_PATH) as PushTuning
	scorer = PushScorer.new(tuning)
	board = PushBoard.load_board(board_path())
	best = PushBoard.best_score(board)
	var daily := DailySeed.active(get_tree())
	day_key = str(daily.get("key", ""))
	var net := get_node_or_null("/root/Net")
	solo_progress = not get_tree().get_meta(&"training_mode", false) and (net == null or not net.active)
	if not solo_progress or mode == &"route":
		ranked = false
		var st := _stats()
		if st != null:
			st.data["ranked"] = false
	elif daily.is_empty():
		get_node("/root/GameSettings").changed.connect(_check_ranked)
		_check_ranked()
	_ev = get_node("/root/Events")
	var ev := _ev
	var progress := preload("res://game/progress/attachment_progress.gd").new()
	add_child(progress)
	progress.start(ev)
	ev.skillshot.connect(_on_award)
	ev.killed.connect(_on_killed)
	ev.player_died.connect(_on_died)
	if ev.has_signal(&"encounter_tier_changed"):
		ev.connect(&"encounter_tier_changed", func(hall: int, _tier: int) -> void: _reach(hall))
	if ev.has_signal(&"encounter_bounty_killed"):
		ev.connect(&"encounter_bounty_killed", func(_hall: int, points: int, _t: Node) -> void: _score(points))
	meter = PushMeter.new()
	meter.run = self
	add_child(meter)

## A single nonstandard setting disqualifies this run, even if changed back while paused.
func _check_ranked(_key: StringName = &"") -> void:
	if ranked and not _ended and get_node("/root/GameSettings").difficulty_preset() != 1:
		ranked = false
		var st := _stats()
		if st != null:
			st.data["ranked"] = false

func _stats() -> RunStats:
	var ui := get_parent().get_node_or_null("UI")
	return ui.get("stats") as RunStats if ui != null else null

func _on_award(award: Dictionary) -> void:
	_score(int(award.get("points", 0)))

func _score(points: int) -> void:
	if _ended:
		return
	var gained := scorer.add_points(points)
	_sync_stats()
	meter.pulse(gained)
	_ev.push_score_changed.emit(scorer.score, gained, scorer.mult)
	_ev.push_multiplier_changed.emit(scorer.mult, scorer.decay01())

func _on_killed(target: Node, info: Dictionary) -> void:
	if not _ended and info.get("source") != "enemy" and target is Node and target.is_in_group(&"enemy") and not target.has_meta(&"no_points"):
		scorer.action()

func _reach(hall: int) -> void:
	if _ended or not scorer.reach_hall(hall):
		return
	_sync_stats()
	# Checkpoint only the unlock. A run in progress has no final score or rank.
	if solo_progress and mode != &"roaming" and not arena_reached and scorer.halls >= ArenaUnlock.ROOMS_NEEDED:
		arena_reached = true
		var records := RunRecords.load_records()
		if not ArenaUnlock.is_unlocked_in(records):
			records.arena_room = scorer.halls
			if RunRecords.save_records(records) != OK:
				push_warning("Arena unlocked for this run, but could not save " + RunRecords.PATH)
	meter.hall_flash()
	_ev.push_hall_reached.emit(scorer.halls, scorer.score)
	_ev.push_multiplier_changed.emit(scorer.mult, scorer.decay01())

const STEP_ON := 6.0       ## m nearer to the way out than ever before in this room
var _piece := -1
var _to_exit := INF

## Running on is an action like a kill: it holds the multiplier and pays nothing. Who stands still or turns round loses it as before.
func _gets_on(streamer: ChunkStreamer) -> bool:
	if streamer == null or streamer.gen == null or streamer.player == null or streamer.own < _piece:
		return false
	var way := (streamer.gen.placed[streamer.own] as ChunkGenerator.Placed).exit_world(0)
	var left := streamer.player.global_position.distance_to((way.pos as Vector3) - streamer.offset)
	if streamer.own == _piece and left > _to_exit - STEP_ON:
		return false
	_piece = streamer.own
	_to_exit = left
	return true

## RunStats (set by its own Events.skillshot handler, connected earlier) gets the multiplied score and the push hall.
func _sync_stats() -> void:
	var st := _stats()
	if st == null:
		return
	st.data["score"] = scorer.score
	st.data["room"] = scorer.halls
	st.data["push_max_mult"] = snappedf(scorer.max_mult, 0.01)

func _physics_process(dt: float) -> void:
	if _ended:
		return
	var changed := scorer.tick(dt)
	_poll_left -= dt
	if _poll_left <= 0.0:
		_poll_left = 0.5
		var enc := get_parent().get_node_or_null("Encounters")
		if enc != null and enc.has_method("hall_index"):
			_reach(int(enc.call("hall_index")))
		if mode == &"push" and enc is PushEncounters and _gets_on(enc.streamer):
			scorer.action()
	_emit_left -= dt
	if scorer.mult > 1.0 and (_emit_left <= 0.0 or changed):
		_emit_left = 1.0 / EMIT_HZ
		_ev.push_multiplier_changed.emit(scorer.mult, scorer.decay01())
	elif changed:
		_ev.push_multiplier_changed.emit(scorer.mult, 0.0)

func _on_died() -> void:
	if _ended:
		return
	_ended = true
	_sync_stats()
	var st := _stats()
	var entry := scorer.stats()
	entry["date"] = Time.get_datetime_string_from_system(false, true)
	entry["daily"] = day_key
	entry["mode"] = String(mode)
	entry["ranked"] = ranked
	entry["distance"] = roundi(float(st.data.get("distance", 0.0))) if st != null else 0
	board = PushBoard.load_board(board_path())   # fresh: another run may have written since _ready
	var ranks := PushBoard.add_run(board, entry, day_key, tuning)
	if ranked and PushBoard.save_board(board, board_path()) != OK:
		push_warning("PushBoard: could not save " + board_path())
	result = entry.duplicate()
	result.merge(ranks)
	result["new_best"] = ranked and scorer.score > int(ranks["best"])
	if st != null:
		st.data["push"] = result
	_ev.push_run_end.emit(result)
