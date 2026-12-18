extends RefCounted
## Headless: personal bests merge, codex, save/load round trip, RunStats award-id tracking.

func run() -> Array:
	var f: Array = []
	var rec := RunRecords.new_records()
	var first := RunRecords.merge_run(rec, {"score": 500, "distance": 120.5, "room": 3, "best_chain": 2, "kills": 9, "time": 80.0},
		["dome_shot", "skeet"])
	if first.size() != 6:
		f.append("first real run must set every best, got %s" % [first])
	var second := RunRecords.merge_run(rec, {"score": 300, "distance": 200.0, "room": 2, "best_chain": 3, "kills": 4, "time": 60.0},
		["dome_shot"])
	if second != ["distance", "best_chain"] or int(rec["last_rank"]) != 2:
		f.append("only distance and chain improved, got %s" % [second])
	if int(rec["best"]["score"]) != 500 or int(rec["runs"]) != 2 or int(rec["total_kills"]) != 13 or int(rec["total_score"]) != 800:
		f.append("totals wrong: %s" % [rec])
	if int(rec["codex"]["dome_shot"]) != 2 or not rec["codex"].has("skeet"):
		f.append("codex counts wrong: %s" % [rec["codex"]])
	if not RunRecords.merge_run(RunRecords.new_records(), {}).is_empty():
		f.append("an empty run (all zero) is no personal best")
	var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
	var cx := RunRecords.codex_count(rec, set)
	if cx.x != 2 or cx.y != set.defs.size():
		f.append("codex count %s" % [cx])
	var board := RunRecords.new_records()
	for i in 14:
		RunRecords.add_to_board(board, {"score": (i + 1) * 100, "date": "d%d" % i})
	if board["top"].size() != RunRecords.TOP_SIZE or int(board["top"][0]["score"]) != 1400:
		f.append("board must keep the best 10, highest first")
	if RunRecords.add_to_board(board, {"score": 50}) != 0 or RunRecords.add_to_board(board, {"score": 1450}) != 1:
		f.append("board rank wrong")
	if RunRecords.add_to_board(board, {"score": 0}) != 0:
		f.append("score 0 never enters the board")
	var dr := RunRecords.new_records()
	var n1 := RunRecords.merge_run(dr, {"score": 300, "daily": "2026-12-17"})
	var n2 := RunRecords.merge_run(dr, {"score": 200, "daily": "2026-12-17"})
	if not n1.has("daily") or n2.has("daily") or int(dr["daily"]["2026-12-17"]) != 300:
		f.append("daily best wrong: %s %s %s" % [n1, n2, dr["daily"]])
	for i in 20:
		RunRecords.add_daily(dr, "2026-11-%02d" % (i + 1), 10)
	if dr["daily"].size() != RunRecords.DAILY_KEEP or dr["daily"].has("2026-11-01"):
		f.append("daily history must keep only the newest days")
	if DailySeed.seed_for("2026-12-17") != DailySeed.seed_for("2026-12-17") or DailySeed.seed_for("2026-12-17") == DailySeed.seed_for("2026-12-18") \
			or DailySeed.seed_for("2026-12-17") < 0:
		f.append("daily seed must be stable per day, differ between days, positive")
	if DailySeed.date_key({"year": 2026, "month": 1, "day": 5}) != "2026-01-05":
		f.append("date key format")
	var lines := SummaryScreen.board_lines(dr, "2026-12-17", true)
	if lines.is_empty() or not lines[0].begins_with("Daily 2026-12-17   best 300") or not lines[0].ends_with("NEW"):
		f.append("summary board lines wrong: %s" % [lines])
	var path := "user://test_records.cfg"
	if RunRecords.save_records(rec, path) != OK:
		f.append("save failed")
	var back := RunRecords.load_records(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if int(back["runs"]) != 2 or int(back["best"]["score"]) != 500 or absf(float(back["best"]["distance"]) - 200.0) > 0.01 \
			or int(back["codex"].get("dome_shot", 0)) != 2 or (back["top"] as Array).size() != 2:
		f.append("round trip lost data: %s" % [back])
	if int(RunRecords.load_records("user://does_not_exist.cfg")["runs"]) != 0:
		f.append("missing file must give empty records")
	if RunRecords.format_value("distance", 12.4) != "12 m" or RunRecords.format_value("best_chain", 0) != "x1":
		f.append("format_value wrong")
	var d := RunStats.new_data()
	RunStats.record_award(d, {"id": &"skeet", "name": "Skeet", "points": 70, "total": 70})
	RunStats.record_award(d, {"id": &"skeet", "name": "Skeet", "points": 40, "total": 110})
	if int(d["awards_seen"].get("skeet", 0)) != 2:
		f.append("RunStats must count award ids: %s" % [d["awards_seen"]])
	if RunStats.ROW_KEYS.size() != RunStats.rows(d).size():
		f.append("ROW_KEYS must match rows()")
	return f
