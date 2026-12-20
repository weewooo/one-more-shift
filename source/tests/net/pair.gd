extends Node

var replay := preload("res://tests/net/test_cmd_replay.gd").new()
var wall := false
var rope := false
var flat := false

func _ready() -> void:
	var failures: Array = preload("res://tests/test_net_core.gd").new().run()
	if not failures.is_empty():
		printerr(failures)
		get_tree().quit(1)
		return
	await get_tree().process_frame
	if not Net.active:
		print("PASS core and offline") if not Net.is_physics_processing() else printerr("offline polling")
		get_tree().quit(int(Net.is_physics_processing()))
		return
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	replay._build()
	Net.pre_sim_hook = _prepare
	Net.joined.connect(func(_id: int):
		Net.player_net.source.set_inner(ScriptedInputSource.new(replay.cmds)))
	Net.peer_left.connect(func(_id: int, _reason: String): AudioDirector.quit_game())
	add_child(preload("res://game/main.tscn").instantiate())
	await get_tree().create_timer(25).timeout
	printerr("Network test timed out ", Net.report())
	get_tree().quit(1)

func _prepare(p: Player, seq: int) -> void:
	if replay.teleports.has(seq):
		var t: Array = replay.teleports[seq]
		p.global_position = t[0]
		p.velocity = t[1]
		p.locomotion.reset_traversal()
		p.grapple.interrupt()
		p.reset_physics_interpolation()
	if Net.is_client():
		wall = wall or p.locomotion.state == Locomotion.State.WALLRUN
		rope = rope or p.grapple.is_attached()

func _physics_process(_dt: float) -> void:
	if Net.player_net == null:
		return
	var stats := Net.player_net.stats
	var ack := Net.player_net.host_ack
	if ack >= 120 and ack < 150:
		flat = stats.max_err < 0.05 and stats.reconciles < 2
	if ack >= replay.TOTAL + 60:
		var ok: bool = flat and wall and rope and stats.max_snap <= 0.5 and stats.last_err < 0.05 and stats.snapshots >= 150
		print("PAIR flat=", flat, " wall=", wall, " rope=", rope, " ", JSON.stringify(Net.report()))
		Net.shutdown()
		set_physics_process(false)
		AudioDirector.quit_game(int(not ok))

func _exit_tree() -> void:
	replay.free()
