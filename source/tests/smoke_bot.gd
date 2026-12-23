extends Node
## Headless smoke (30 s): Endless + the silent test bot. Passes when the bot walks forward, crosses chunks and nothing errors.
var SECONDS := 30.0

func _ready() -> void:
	var endless := (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate()
	endless.set("seed_override", 7)
	add_child(endless)
	# A death reloads this scene. The original bot and its clock live under root.
	if get_tree().root.has_node("TestBot"):
		return
	var bot := TestBot.new()
	bot.duration = SECONDS
	bot.autoquit = false
	bot.out_path = "user://bot/smoke.json"
	bot.name = "TestBot"
	get_tree().root.add_child.call_deferred(bot)
	_monitor(bot, get_tree())

static func _monitor(bot: TestBot, tree: SceneTree) -> void:
	while not bot._done:
		await tree.process_frame
	var r := bot.report()
	print("smoke_bot report: ", JSON.stringify({"dist": r["distance_m"], "chunks": r["chunks_passed"], "kills": r["kills"], "deaths": r["deaths"], "stuck": r["stuck_fraction"], "falls": r["falls"], "frame": r["frame"]}))
	var ok: bool = r["distance_m"] > 30.0 and r["chunks_passed"] >= 2 and r["stuck_fraction"] <= 0.3 and (r["errors"] as Array).is_empty() and int(r["exit_code"]) == 0
	print("SMOKE BOT ", "PASSED" if ok else "FAILED")
	tree.root.get_node("AudioDirector").quit_game(0 if ok else 1)
