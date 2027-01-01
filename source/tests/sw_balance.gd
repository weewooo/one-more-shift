extends Node
## Run headless in an isolated profile with res://tests/sw_balance.tscn.

const Difficulty := preload("res://game/settings/difficulty.gd")
const KEYS := [&"density", &"accuracy", &"speed", &"aggression", &"damage", &"regen", &"ammo"]
const ROLES := ["rifleman", "rifleman_b", "flanker", "heavy", "shotgunner", "rusher", "marksman"]
var failures: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if OS.get_environment("APPDATA") != OS.get_environment("OMS_TEST_PROFILE") or not OS.get_environment("APPDATA").get_file().begins_with("oms-gd-") or FileAccess.file_exists(PushBoard.PATH) or FileAccess.file_exists(RunRecords.PATH):
		printerr("SW_BALANCE requires a fresh temporary APPDATA folder named oms-gd-*")
		get_tree().root.get_node("AudioDirector").quit_game(2)
		return
	_difficulty()
	_encounters()
	_scores()
	_rankings()
	var daily_checked: Variant = await _daily()
	if daily_checked != true:
		failures.append("Daily integration aborted before its final check")
	var suites := ["test_push", "test_run_records", "test_best_watch", "test_gp_mode_arena",
		"test_skillshot_hazards", "test_skillshots", "test_skillshot_list", "test_room_chain"]
	for suite in suites:
		var issues: Variant = load("res://tests/%s.gd" % suite).new().run()
		if not issues is Array or not issues.is_empty():
			failures.append("%s failed: %s" % [suite, issues])
	print("SW_BALANCE regression suites=", suites.size())
	for reason in failures:
		printerr("SW_BALANCE FAIL ", reason)
	print("SW_BALANCE ", "PASS" if failures.is_empty() else "FAIL", " errors=", failures.size())
	get_tree().root.get_node("AudioDirector").quit_game(0 if failures.is_empty() else 1)

func _difficulty() -> void:
	var settings := get_tree().root.get_node("GameSettings")
	for preset in [2, 0, 1]:
		settings.apply_difficulty(preset, false)
		for key in KEYS:
			var value: float = settings.get_value(StringName("difficulty_" + String(key)))
			if not is_equal_approx(Difficulty.scale(get_tree(), key), value):
				failures.append("Preset %d ignored %s" % [preset, key])
			DailySeed.begin(get_tree())
			if Difficulty.scale(get_tree(), key) != 1.0:
				failures.append("Daily run inherited %s" % key)
			DailySeed.clear(get_tree())
			if not is_equal_approx(Difficulty.scale(get_tree(), key), value):
				failures.append("Daily run overwrote %s" % key)
	for role in ROLES:
		var base := load("res://game/data/enemies/%s.tres" % role) as EnemyConfig
		var copy := base.duplicate() as EnemyConfig
		for values in [Vector3(1.25, 1.5, 1.5), Vector3(0.75, 0.5, 0.5), Vector3.ONE]:
			for repeat in 2:
				Difficulty.tune_enemy(copy, base, values.x, values.y, values.z)
			if not is_equal_approx(copy.run_speed, base.run_speed * values.x) \
					or not is_equal_approx(copy.accuracy, minf(base.accuracy * values.y, 1.0)) \
					or not is_equal_approx(copy.aggression, minf(base.aggression * values.z, 1.0)) \
					or not is_equal_approx(copy.reposition_interval, base.reposition_interval / values.z) \
					or not is_equal_approx(copy.burst_pause_min, base.burst_pause_min / values.z) \
					or copy.max_health != base.max_health:
				failures.append("%s tuning compounded or changed health at %s" % [role, values])
	print("SW_BALANCE difficulty keys=", KEYS.size(), " roles=", ROLES.size())

func _encounters() -> void:
	var samples := 0
	var early_flankers := 0
	var early_seed := -1
	for seed_id in 64:
		for depth in [0, 15, 18, 45, 51, 99999, 1000002, 2147483647, 4294967295]:
			var baseline := EncounterPlan.plan(seed_id, depth, depth, 6)
			for density in [0.5, 1.0, 1.5]:
				var expected := clampi(roundi(baseline.want * density), 1, EncounterPlan.MAX_WANT)
				var plan := EncounterPlan.plan(seed_id, depth, depth, 6, "", density)
				var a := EncounterPlan.plan(seed_id, depth + 1, depth, 6, "A", density)
				var b := EncounterPlan.plan(seed_id, depth + 2, depth, 6, "B", density)
				samples += 1
				if plan.tier == 0 and plan.kinds.has(&"flanker"):
					early_flankers += 1
					if early_seed < 0:
						early_seed = seed_id
				if plan.hall != 1 + depth / 6 or plan.want != expected \
						or a.want + b.want != plan.want or a.bounty_points + b.bounty_points != plan.bounty_points \
						or (a.kinds.count(&"heavy") + a.kinds.count(&"brute")) + (b.kinds.count(&"heavy") + b.kinds.count(&"brute")) != (plan.kinds.count(&"heavy") + plan.kinds.count(&"brute")):
					failures.append("Plan mismatch seed=%s depth=%s density=%s" % [seed_id, depth, density])
					return
	if early_flankers:
		failures.append("Hall 3 flanker contradicts test_encounter_plan.gd in %d plans, first seed=%d depth=15" % [early_flankers, early_seed])
	print("SW_BALANCE encounter samples=", samples, " max depth=4294967295")

func _scores() -> void:
	var score := PushScorer.new(load("res://game/data/push_tuning.tres"))
	for i in 71:
		var expected := roundi(25.0 * float(mini(i + 10, 80)) / 10.0)
		var gained := score.add_points(25)
		if gained != expected:
			failures.append("Award %d gained %d instead of %d at x%.1f" % [i + 1, gained, expected, 1.0 + i / 10.0])
			break
	var high := 4294967295
	score.reach_hall(high)
	if score.mult != 8.0 or score.reach_hall(high - 1) or score.halls != high:
		failures.append("Hall progress or cap failed")
	score.tick(4.0)
	if score.mult != 8.0:
		failures.append("Multiplier fell during hold")
	score.tick(0.81)
	if score.mult != 1.0 or score.chain != 0:
		failures.append("Multiplier did not drain")
	var board := PushBoard.new_board()
	var records := RunRecords.new_records()
	var day := "2026-12-17"
	for n in 14:
		var entry := {"score": high + n, "daily": day, "room": high}
		var rank := PushBoard.add_run(board, entry, day, score.t)
		RunRecords.merge_run(records, entry)
		if rank.all_rank != 1 or rank.daily_rank != 1 or records.last_rank != 1:
			failures.append("Large score rank failed")
			break
	if board.all.size() != 10 or records.top.size() != 10 or PushBoard.day_best(board, day) != high + 13:
		failures.append("Board retention or daily best failed")
	print("SW_BALANCE ranking high=", high + 13, " top=", board.all.size())

func _rankings() -> void:
	var settings := get_tree().root.get_node("GameSettings")
	var events := get_tree().root.get_node("Events")
	if ArenaRun.quota(1, 0.5) != 3 or ArenaRun.quota(1, 1.5) != 8 or ArenaRun.quota(99, 1.5) != 30 or ArenaRun.quota(99, 0.5) != 15:
		failures.append("Arena quota did not scale and cap")
	var stats := RunStats.new()
	get_tree().root.add_child(stats)
	var enemy := Node.new()
	enemy.add_to_group(&"enemy")
	get_tree().root.add_child(enemy)
	for preset in [0, 2, 1]:
		stats.begin(1)
		settings.apply_difficulty(preset, false)
		var push := PushRun.new()
		get_tree().root.add_child(push)
		if push.ranked != (preset == 1):
			failures.append("Wrong eligibility at start for preset %d" % preset)
		settings.set_value(&"difficulty_regen", 1.05, false)
		settings.apply_difficulty(1, false)
		events.skillshot.emit({"points": 100})
		events.encounter_tier_changed.emit(ArenaUnlock.ROOMS_NEEDED - 1, 1)
		events.player_died.emit()
		var final_stats := stats.data.duplicate(true)
		# A delayed explosion can still land in the gap between death and the summary.
		events.killed.emit(enemy, {"source": "explosion"})
		events.skillshot.emit({"id": &"fireworks", "points": 50, "total": 150})
		if stats.data != final_stats or stats.data.score != 100 or push.result.score != 100:
			failures.append("Late kill or award changed a finished run")
		if push.ranked or push.result.ranked or push.result.new_best or push.result.all_rank != 0 or FileAccess.file_exists(PushBoard.PATH):
			failures.append("Nonstandard run gained a rank or wrote to the Push board")
		push.free()
	stats.reset_run()
	if not stats.alive or stats.data.score != 0:
		failures.append("Restart did not reactivate fresh statistics")
	stats.free()
	enemy.free()
	var rec := RunRecords.new_records()
	RunRecords.merge_run(rec, {"score": 50, "room": 1})
	var before := rec.duplicate(true)
	var run := {"score": 900, "room": 5, "daily": "2026-12-17", "ranked": false}
	var news := RunRecords.merge_run(rec, run, ["dome_shot"])
	if rec.best != before.best or rec.top != before.top or not rec.daily.is_empty() or not news.is_empty() or rec.last_rank != 0:
		failures.append("Nonstandard run changed records")
	var path := "user://sw_balance_records.cfg"
	if RunRecords.save_records(rec, path) != OK or not ArenaUnlock.is_arena_unlocked(path) or RunRecords.load_records(path).codex.get("dome_shot") != 1:
		failures.append("Nonstandard run lost arena unlock or codex")
	print("SW_BALANCE unranked presets=3 late kills ignored, progress retained")

func _daily() -> bool:
	var settings := get_tree().root.get_node("GameSettings")
	settings.apply_difficulty(2, false)
	var seed_value := DailySeed.begin(get_tree())
	var world := (load("res://game/world/gen/push.tscn") as PackedScene).instantiate()
	world.seed_override = seed_value + 1
	world.enemies = false
	get_tree().root.add_child(world)
	await get_tree().physics_frame
	var push := world.get_node("Push") as PushRun
	var ui := world.get_node("UI")
	if ui.get("bounty") == null or ui.get("stats") == null or ui.get("best_watch") == null:
		world.queue_free()
		DailySeed.clear(get_tree())
		return false
	if world.streamer.gen.seed_ != seed_value or ui.bounty.rng.seed != seed_value:
		failures.append("Daily seed did not override debug seed for level or bounty")
	settings.apply_difficulty(0, false)
	get_tree().root.get_node("Events").skillshot.emit({"points": 100, "id": &"dome_shot"})
	push._on_died()
	ui.finish_run()
	var rec := RunRecords.load_records()
	var daily_records := RunRecords.load_records(push.records_path())
	if push.mode != &"push" or not push.ranked or not push.result.ranked or push.result.daily_rank != 1 or push.result.all_rank != 1 \
			or PushBoard.day_best(PushBoard.load_board(push.board_path()), push.day_key) != 100 or daily_records.daily.get(push.day_key) != 100:
		failures.append("Daily failed to rank while custom settings were saved")
	print("SW_BALANCE daily seed=", seed_value, " generated=", world.streamer.gen.seed_, " score=", push.result.score)
	# Reuse the loaded world and its actual UI listeners to test a paused settings change.
	push.free()
	DailySeed.clear(get_tree())
	settings.apply_difficulty(1, false)
	ui.stats.begin(1)
	var next := PushRun.new()
	next.name = "Push"
	world.add_child(next)
	ui.best_watch.left = 1.0
	get_tree().paused = true
	settings.set_value(&"difficulty_ammo", 1.25, false)
	settings.apply_difficulty(1, false)
	get_tree().paused = false
	ui.best_watch._process(0.1)
	get_tree().root.get_node("Events").skillshot.emit({"points": 1000, "id": &"skeet"})
	var events := get_tree().root.get_node("Events")
	events.encounter_tier_changed.emit(ArenaUnlock.ROOMS_NEEDED - 1, 1)
	if ArenaUnlock.is_arena_unlocked() or not ui._arena_button.disabled:
		failures.append("Arena unlocked before hall five")
	events.encounter_tier_changed.emit(ArenaUnlock.ROOMS_NEEDED, 1)
	var checkpoint := RunRecords.load_records()
	if not ArenaUnlock.is_unlocked_in(checkpoint) or not ui._arena_available() or ui._arena_button.disabled or ui._arena_button.focus_mode != Control.FOCUS_ALL:
		failures.append("Arena must be saved and selectable before the Push run ends")
	var expected := rec.duplicate(true)
	expected.arena_room = ArenaUnlock.ROOMS_NEEDED
	events.encounter_tier_changed.emit(ArenaUnlock.ROOMS_NEEDED + 1, 2)
	if checkpoint != expected or RunRecords.load_records() != expected:
		failures.append("Live Arena unlock must persist once without ranking or counting the unfinished run")
	var input := world.player.input as LocalInputSource
	input.dash_edge(10, true, true, false)
	ui.open_pause()
	if not input.menu_open or ui._arena_button.disabled or ui._arena_button.text != "ARENA":
		failures.append("Pause must mute offline input and expose the unlocked Arena")
	ui.resume()
	if input.menu_open or input.dash_edge(11, false, true, true):
		failures.append("An offline dash crossed the pause boundary")
	next._on_died()
	ui.finish_run()
	var after := RunRecords.load_records()
	if next.ranked or ui.best_watch.left > 0.0 or after.best != rec.best or after.top != rec.top \
			or RunRecords.load_records(next.records_path()).best != daily_records.best or PushBoard.best_score(PushBoard.load_board(next.board_path())) != 100 or not ArenaUnlock.is_arena_unlocked() or after.codex.get("skeet") != 1:
		failures.append("Pause settings change did not isolate ranks from progress")
	print("SW_BALANCE pause ranked=", next.ranked, " best=", after.best.score, " arena=", ArenaUnlock.is_arena_unlocked())
	next.free()
	ui.stats.begin(1)
	ui.stats.data.score = 99999
	ui.stats.data.room = 99
	ui.finish_run()
	var practice := RunRecords.load_records()
	if practice.best != after.best or practice.top != after.top or practice.arena_room != after.arena_room:
		failures.append("A practice session wrote a solo best, rank or Arena progress")
	if not _resupply(world.player):
		failures.append("Weapon slots missing or Resupply check aborted")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return true

func _resupply(player: Node3D) -> bool:
	var holder: Node = player.get("weapon_holder")
	if holder == null or holder.states.is_empty():
		return false
	var settings := get_tree().root.get_node("GameSettings")
	settings.set_value(&"difficulty_ammo", 0.5, false)
	ArenaRun.begin(get_tree(), 42)
	var wave := ArenaRun.new()
	var arena := EnemyArena.new()
	wave.arena = arena
	get_tree().root.add_child(wave)
	wave._player = player
	for slot in holder.states:
		slot.reserve = 0
	wave._apply_effects(UpgradePool.apply(&"ammo_refill", wave.mods))
	for slot in holder.states:
		if slot.reserve != mini(roundi(1.5 * slot.mag_cap()), slot.def.reserve_max):
			failures.append("Fixed Resupply upgrade inherited loot modifiers")
	print("SW_BALANCE Resupply slots=", holder.states.size(), " drop scale=", holder._ammo_scale())
	wave.free()
	arena.free()
	ArenaRun.end(get_tree())
	settings.apply_difficulty(1, false)
	return true
