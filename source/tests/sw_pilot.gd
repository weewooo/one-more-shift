extends Node
## Regression for the central pillar in corridor_straight with no nav connection.
## godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/sw_pilot.tscn
## Append -- --seed=1234 for a 40 s Endless run without combat.
var streamer: ChunkStreamer

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_run_seed()
			return
	ChunkMats.warm()
	var corridor := (load(ChunkLibrary.scene_path(&"corridor_straight")) as PackedScene).instantiate() as ChunkBase
	corridor.build_static()
	add_child(corridor)
	# Continue the floor past the exit so the bot need not jump over a missing room.
	corridor.floor_(-2, 2, -16, -12, 0, &"concrete")
	var def := corridor.make_def(&"corridor_straight", &"corridor", 1.0, PackedStringArray(["start"]))
	streamer = ChunkStreamer.new()
	streamer.gen = ChunkGenerator.new(1234, [def])
	var player := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(0, 0.1, -1.0)
	add_child(player)
	var bot := TestBot.new()
	bot.duration = 6.0
	bot.autoquit = false
	bot.out_path = "user://bot/sw_pilot.json"
	add_child(bot)
	while bot.t < 3.5 and player.position.z > -11.5:
		await get_tree().physics_frame
	var passed := player.position.z <= -11.5 and bot.jumps == 0 and bot.errors.is_empty()
	print("PILOT ", "PASSED" if passed else "FAILED", " t=", bot.t, " at=", player.position, " jumps=", bot.jumps, " stuck=", bot.stuck_total)
	bot._done = true
	bot._release_all()
	streamer.free()
	get_node("/root/AudioDirector").quit_game(0 if passed else 1)

func _run_seed() -> void:
	var endless := (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate()
	endless.set("seed_override", 1234)
	endless.set("enemies", false)
	add_child(endless)
	var bot := TestBot.new()
	bot.duration = 40.0
	bot.autoquit = false
	bot.out_path = "user://bot/sw_pilot.json"
	add_child(bot)
	var s := endless.get("streamer") as ChunkStreamer
	var last_depth := -1
	var reversals := 0
	while not bot._done:
		await get_tree().physics_frame
		if s.cur_depth() != last_depth:
			var p := s.gen.placed[s.cur] as ChunkGenerator.Placed
			if p.depth < last_depth:
				reversals += 1
			last_depth = p.depth
			print("PILOT %.2fs depth %d %s %s" % [bot.t, p.depth, p.def.id, p.lane])
	var r := bot.report()
	var ok := int(r.exit_code) == 0 and bot.best_depth >= 6 and reversals <= 1 and bot.falls == 0 and bot.errors.is_empty()
	print("PILOT ", "PASSED" if ok else "FAILED", " depth=", bot.best_depth, " reversals=", reversals, " falls=", bot.falls, " stuck=", r.stuck_fraction)
	get_node("/root/AudioDirector").quit_game(0 if ok else 1)
