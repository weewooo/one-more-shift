extends RefCounted
## Headless: Endless Push multiplier math (chain/hall steps, cap, hold + drain to x1) and the local leaderboards.

func run() -> Array:
	var f: Array = []
	var t := load("res://game/data/push_tuning.tres") as PushTuning
	if t == null:
		return ["push_tuning.tres missing"]
	var s := PushScorer.new(t)
	if s.add_points(100) != 100:
		f.append("first award at x1 must score its points")
	if not is_equal_approx(s.mult, 1.0 + t.chain_step):
		f.append("award must raise the multiplier by chain_step: %f" % s.mult)
	if s.add_points(100) != roundi(100.0 * (1.0 + t.chain_step)):
		f.append("second award must use the raised multiplier")
	if not s.reach_hall(2) or not is_equal_approx(s.mult, 1.0 + 2.0 * t.chain_step + t.hall_step):
		f.append("new hall must add hall_step: %f" % s.mult)
	if s.reach_hall(2) or s.reach_hall(1):
		f.append("old hall must not add again")
	# hold, then drain
	s.tick(t.hold_time * 0.5)
	if s.decay01() <= 0.4 or s.decay01() >= 0.6:
		f.append("ring at half hold must be ~0.5: %f" % s.decay01())
	var held := s.mult
	s.tick(t.hold_time * 0.5 - 0.01)
	if not is_equal_approx(s.mult, held):
		f.append("multiplier must hold during hold_time")
	s.action()
	s.tick(t.hold_time - 0.01)
	if not is_equal_approx(s.mult, held):
		f.append("action must refresh the hold")
	s.tick(0.01 + t.drain_time * 0.5)
	if not (s.mult < held and s.mult > 1.0):
		f.append("multiplier must drain after hold: %f" % s.mult)
	s.tick(t.drain_time)
	if not is_equal_approx(s.mult, 1.0) or s.chain != 0:
		f.append("multiplier must end at x1 with the chain reset: %f chain %d" % [s.mult, s.chain])
	if s.max_mult < held - 0.001:
		f.append("max_mult must remember the peak")
	# cap
	var c := PushScorer.new(t)
	for i in 200:
		c.add_points(10)
	c.reach_hall(40)
	if c.mult > t.max_mult + 0.0001:
		f.append("multiplier must cap at %f: %f" % [t.max_mult, c.mult])
	# boards
	var b := PushBoard.new_board()
	var r1 := PushBoard.add_run(b, {"score": 500, "halls": 3}, "", t)
	if int(r1["all_rank"]) != 1 or int(r1["daily_rank"]) != 0 or int(r1["best"]) != 0:
		f.append("first normal run: all rank 1, no daily rank: %s" % r1)
	var r2 := PushBoard.add_run(b, {"score": 900, "halls": 5}, "2026-12-17", t)
	if int(r2["all_rank"]) != 1 or int(r2["daily_rank"]) != 1 or int(r2["best"]) != 500:
		f.append("daily run beating the best: %s" % r2)
	var r3 := PushBoard.add_run(b, {"score": 700}, "2026-12-17", t)
	if int(r3["all_rank"]) != 2 or int(r3["daily_rank"]) != 2 or int(r3["daily_best"]) != 900:
		f.append("second daily run ranks 2: %s" % r3)
	if int(PushBoard.add_run(b, {"score": 0}, "", t)["all_rank"]) != 0:
		f.append("score 0 never ranks")
	for i in 20:
		PushBoard.add_run(b, {"score": 1000 + i}, "", t)
	if (b["all"] as Array).size() != t.board_size:
		f.append("all-time board keeps board_size entries")
	for d in 20:
		PushBoard.add_run(b, {"score": 10}, "2027-01-%02d" % (d + 1), t)
	if (b["days"] as Dictionary).size() != t.board_days:
		f.append("only board_days daily boards are kept")
	var path := "user://test_push_board.cfg"
	PushBoard.save_board(b, path)
	var back := PushBoard.load_board(path)
	if PushBoard.best_score(back) != PushBoard.best_score(b):
		f.append("board must round-trip through the file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if PushMeter.group(1234567) != "1,234,567" or PushMeter.group(-1240) != "-1,240" or PushMeter.group(12) != "12":
		f.append("thousands grouping")
	var g := PushScorer.new(t)
	if not PushMeter.goal_line(g).begins_with("HALL 01"):
		f.append("goal line at x1 names the hall")
	if not PushMeter.goal_line(g).contains("hall 02") or PushMeter.goal_line(g).contains("Kill"):
		f.append("goal line at x1 has to name the next hall and must not promise points for any kill")
	g.add_points(10)
	if not PushMeter.goal_line(g).contains("x1.1"):
		f.append("goal line while holding names the multiplier: " + PushMeter.goal_line(g))
	g.tick(t.hold_time + 0.01)
	if not PushMeter.goal_line(g).contains("DROPPING"):
		f.append("goal line warns while draining")
	return f
