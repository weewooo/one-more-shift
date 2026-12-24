class_name RunPayout
extends Node
## Collects what this player did in the running session and pays it into the UnlockAccount. UiRoot adds one per scene.
## Counting is the same for every mode: own kills, skillshot points and cleared stages (halls, waves, rounds, floors).
## It pays when the run ends and on every other way out of the scene (title, quit, disconnect), never during a fight:
## saving takes time. The totals live in RunStats.data, so a scene reload inside one run continues the same run id.
## For two every PC does this for its own player with the same events, NetShare.mine() says whose hit it was.
## A mode that is not listed in _detect() only calls: RunPayout.report(get_tree(), "overtime", floors_cleared)

const GROUP := &"run_payout"
const CREDIT := &"payout_counted"
const POLL := 0.25

signal match_over(ended: bool)   ## online only: the match is decided and paid, or starts again

var tally: Dictionary          ## {id, mode, kills, style, stages, day, tasks}
var gained := 0                ## paid out by this node so far, for the summary, like the next two
var tasks_done := []           ## daily tasks
var unlocked := []             ## ids of the items whose challenge was completed
var path := UnlockAccount.PATH
var _day_start := {}           ## counts of today's tasks before this scene
var _tasks := []
var _goals := []               ## locked items with a challenge
var _over := false
var _left := 0.0

## The one call for a mode with its own scene, for example after every cleared floor. Totals, not differences.
static func report(tree: SceneTree, mode: String, stages: int) -> void:
	for node: RunPayout in tree.get_nodes_in_group(GROUP):
		node.tally.mode = mode
		node._stage(stages)

func setup(run_data: Dictionary) -> void:
	tally = run_data.get_or_add("tally", {"id": "%d-%d-%d" % [int(Time.get_unix_time_from_system() * 1000.0), OS.get_process_id(), Time.get_ticks_usec()],
		"mode": "", "kills": 0, "style": 0, "stages": 0, "day": DailySeed.today_key(), "tasks": {}})

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	_tasks = DailyTasks.for_day(tally.day)
	var view := UnlockAccount.state(path)
	_day_start = view.days.get(tally.day, {}).get("counts", {}).duplicate()
	for entry: Dictionary in UnlockCatalog.items():
		if entry.has("goal") and not UnlockAccount.owns(entry.id, view):
			_goals.append(entry)
			_day_start[entry.id] = int(view.counts.get(entry.id, 0))
	# Counts already paid by an earlier scene of this run are in both numbers.
	for id: String in tally.tasks:
		_day_start[id] = int(_day_start.get(id, 0)) - int(tally.tasks[id])
	var events := get_node("/root/Events")
	events.killed.connect(_on_killed)
	events.skillshot.connect(_on_award)
	var net := get_node_or_null("/root/Net")
	if net != null and net.has_signal(&"finished"):
		net.finished.connect(func(_result: Dictionary) -> void:
			_poll()             # the last point came in this moment
			_end(true))

func _net() -> Node:
	var net := get_node_or_null("/root/Net")
	return net if net != null and net.active else null

func _on_killed(target: Node, info: Dictionary) -> void:
	if not is_instance_valid(target) or not target.is_in_group(&"enemy") or target is TargetDummy or target.has_meta(CREDIT):
		return
	if info.get("source", "") in ["enemy", "debug", "out_of_bounds"]:
		return
	var net := _net()
	if net != null and not NetShare.mine(info):      # the host's own hits carry no attacker
		return
	target.set_meta(CREDIT, true)
	tally.kills += 1
	_count(DailyTasks.kill_events(info))

func _on_award(award: Dictionary) -> void:
	var net := _net()
	if net != null:
		_count(["award:" + str(award.get("id", ""))])      # the rates for two pay no style
		return
	tally.style += maxi(0, int(award.get("points", 0)))
	_count(["award:" + str(award.get("id", ""))])

func _stage(total: int) -> void:
	var before: int = tally.stages
	tally.stages = maxi(before, total)
	for i in tally.stages - before:
		_count(["stage"])

func _count(events: Array) -> void:
	_detect()
	if tally.mode == "":
		return
	for task: Dictionary in _tasks:
		var n := events.count(task.count)
		if n == 0:
			continue
		var was: int = tally.tasks.get(task.id, 0)
		tally.tasks[task.id] = was + mini(n, 1)
		if int(_day_start.get(task.id, 0)) + was + 1 == int(task.goal):
			_announce({"name": "Daily task done", "points": int(task.points), "unit": UnlockShop.NAME, "note": task.text})
	for entry: Dictionary in _goals:
		if not events.has(entry.count):
			continue
		var was: int = tally.tasks.get(entry.id, 0)
		tally.tasks[entry.id] = was + 1
		if int(_day_start.get(entry.id, 0)) + was + 1 == int(entry.goal):
			_announce({"name": "%s unlocked" % entry.title, "points": 0, "note": entry.task})

## Shown at once, paid with the run.
func _announce(news: Dictionary) -> void:
	var feed: Variant = get_parent().get("feed") if get_parent() != null else null
	if feed is SkillshotFeed:
		news.total = feed.total
		feed.push(news)

## Reads hall, wave and online kills from the running mode. No mode has to know about wages.
func _poll() -> void:
	_detect()
	var net := _net()
	if net != null and net.mode == &"duel":      # every point is a win over the friend, he is no enemy that dies
		var duel: Node = net.crew.get_node_or_null(^"Duel") if is_instance_valid(net.crew) else null
		if duel != null:
			tally.kills = maxi(tally.kills, int(duel.score[net.seat]))
		return
	var scene := _scene()
	if scene == null:
		return
	if scene.get_node_or_null("Push") is PushRun:
		_stage(scene.get_node("Push").scorer.halls - 1)
	elif scene is EnemyArena and scene.rogue != null:
		_stage(scene.rogue.wave - 1 if scene.rogue.survival else scene.rogue.progress.cleared)

## A match for two has no summary that ends it, so it is paid when it is decided.
func _end(ended: bool) -> void:
	if ended == _over:
		return
	_over = ended
	if ended:
		settle()
	match_over.emit(ended)

func _scene() -> Node:
	return get_parent().get_parent() if get_parent() != null else null

## Remembers the mode. Training, custom test maps and unknown scenes stay "" and pay nothing.
func _detect() -> void:
	if tally.mode != "":
		return
	var net := _net()
	var scene := _scene()
	if net != null:
		if net.mode not in [&"", &"course", &"custom"]:      # own maps and routes pay nothing alone either
			tally.mode = {&"zombie": "coop_zombie", &"duel": "duel"}.get(net.mode, "coop")
	elif scene != null and scene.get_node_or_null("Push") is PushRun:
		if not get_tree().get_meta(&"training_mode", false) and scene.get_node("Push").mode != &"route":   # an own route could be a farm
			tally.mode = "open" if scene.get_node("Push").mode == &"roaming" else ("push" if DailySeed.active(get_tree()).is_empty() else "daily")
	elif scene is EnemyArena:
		tally.mode = "zombie" if scene.rogue != null and scene.rogue.survival else "arena"

func _physics_process(dt: float) -> void:
	_left -= dt
	if _left <= 0.0:
		_left = POLL
		_poll()

## Pays everything not paid yet. Safe to call at any time and any number of times.
func settle() -> Dictionary:
	if tally.mode == "":
		return {}
	var result := UnlockAccount.settle(tally.id, UnlockCatalog.run_wages(tally.mode, tally.kills, tally.style, tally.stages),
		tally.day, tally.tasks, path)
	gained += result.gained
	tasks_done.append_array(result.tasks)
	unlocked.append_array(result.unlocked)
	return result

func _exit_tree() -> void:
	if tally.is_empty():
		return
	_poll()
	settle()
