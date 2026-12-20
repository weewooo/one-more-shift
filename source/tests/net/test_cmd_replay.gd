extends Node
## MP-1 acceptance: a scripted command stream (900 ticks: sprint, slide, slide-hop, double jump, wallrun, walljump, mantle,
## roll, grapple) in the real test room, run twice, must end at the same position (1e-4). Then export_sim_state at tick 860,
## import it and replay the last 40 commands: the end position must match within 2 cm.
## godot --headless --path . res://tests/smoke_cmd_replay.tscn   (picked up by tools/test.ps1)

const B := InputCmd.B
const TOTAL := 900
const EXPORT_TICK := 860

var fails: Array = []
var player: Player
var loco: Locomotion
var cmds: Array[InputCmd] = []
var teleports := {}          ## tick -> [pos, vel]
var baseline: Dictionary
var src: ScriptedInputSource
var n := 0                   ## ticks executed in the current run (== index of the command Player samples next)
var running := false
var export_at := -1
var exported := {}
var trace := {"states": {}, "rope": false, "air_jump": false, "wall_jump": false}
var quiet := true

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		printerr("  CHECK FAILED: ", msg)

# --- script building -----------------------------------------------------------------

func _add(ticks: int, move := Vector2.ZERO, buttons := 0, yaw := 0.0, pitch := 0.0) -> void:
	for i in ticks:
		var c := InputCmd.new()
		c.move = move
		c.buttons = buttons
		c.yaw = yaw
		c.pitch = pitch
		cmds.append(c)

func _tp(pos: Vector3, vel := Vector3.ZERO) -> void:
	teleports[cmds.size()] = [pos, vel]

const FWD := Vector2(0.0, -1.0)

func _build() -> void:
	cmds.clear()
	teleports.clear()
	# A: sprint, slide, slide-hop
	_tp(Vector3(0, 0.1, 18))
	_add(6)
	_add(60, FWD, B.SPRINT)
	_add(30, FWD, B.SPRINT | B.CROUCH)
	_add(2, FWD, B.SPRINT | B.CROUCH | B.JUMP)
	_add(30, FWD, B.SPRINT)
	_add(22)
	# B: double jump
	_tp(Vector3(0, 0.1, 14))
	_add(6)
	_add(30, FWD)
	_add(2, FWD, B.JUMP)
	_add(20, FWD)
	_add(2, FWD, B.JUMP)
	_add(40, FWD)
	# C: wallrun, walljump, air jump
	_tp(Vector3(-5.2, 3.2, 10.8), Vector3(0, 0, -6.5))
	_add(50, FWD)
	_add(2, FWD, B.JUMP)
	_add(25, FWD)
	_add(2, FWD, B.JUMP)
	_add(51, FWD)
	# D: mantle
	_tp(Vector3(6, 0.1, 17.5))
	_add(6)
	_add(36, FWD)
	_add(2, FWD, B.JUMP)
	_add(86, FWD)
	# E: roll
	_tp(Vector3(0, 0.1, 10))
	_add(6)
	_add(20, FWD)
	_add(2, FWD, B.ROLL)
	_add(52, FWD)
	# F: grapple to the beam, rope jump
	_tp(Vector3(3, 0.1, 6))
	_add(10)
	_add(80, Vector2.ZERO, B.GRAPPLE, 0.0, 0.9566)
	_add(2, Vector2.ZERO, B.GRAPPLE | B.JUMP, 0.0, 0.9566)
	_add(68, FWD, 0, 0.0, 0.0)
	# G: sprint, slide, jumps (the last 40 ticks are the replay window)
	_tp(Vector3(0, 0.1, 18))
	_add(6)
	_add(60, FWD, B.SPRINT)
	_add(20, FWD, B.SPRINT | B.CROUCH)
	_add(2, FWD, B.SPRINT | B.CROUCH | B.JUMP)
	_add(20, FWD, B.SPRINT)
	_add(2, FWD, B.SPRINT | B.JUMP)
	var rest := TOTAL - cmds.size()
	_add(maxi(rest, 0), FWD, B.SPRINT)
	_check(cmds.size() == TOTAL, "script has %d ticks, wanted %d" % [cmds.size(), TOTAL])

# --- driver ---------------------------------------------------------------------------

func _physics_process(_dt: float) -> void:
	if not running:
		return
	if n >= TOTAL:
		running = false
		player.set_physics_process(false)   # no tick beyond the script
		return
	_observe()
	if teleports.has(n):
		var t: Array = teleports[n]
		player.global_position = t[0]
		player.velocity = t[1]
		loco.reset_traversal()
		player.grapple.interrupt()
		player.reset_physics_interpolation()
	if n == export_at:
		exported = player.export_sim_state()
	n += 1

func _observe() -> void:
	trace["states"][loco.state] = true
	if player.grapple.is_attached():
		trace["rope"] = true

func _on_jumped() -> void:
	if loco.jump_kind == &"air":
		trace["air_jump"] = true
	elif loco.jump_kind == &"wall":
		trace["wall_jump"] = true

func _run(export_tick := -1) -> Vector3:
	player.import_sim_state(baseline)
	player.tick = 0
	src = ScriptedInputSource.new(cmds)
	player.input = src
	n = 0
	export_at = export_tick
	running = true
	player.set_physics_process(true)
	while running:
		await get_tree().physics_frame
	return player.global_position

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 30:
		await get_tree().physics_frame
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = main.get_node("Player") as Player
	loco = player.locomotion
	loco.jumped.connect(_on_jumped)
	player.global_position = Vector3(0, 0.1, 18)
	player.velocity = Vector3.ZERO
	loco.reset_traversal()
	for i in 20:
		await get_tree().physics_frame
	baseline = player.export_sim_state()
	_build()

	var p1 := await _run(EXPORT_TICK)
	var end_state := player.export_sim_state()
	print("run 1 end ", p1, " ticks sampled ", player.tick, " scripted misses ", src.misses)
	var states: Array = trace["states"].keys()
	states.sort()
	print("states seen: ", states, " rope ", trace["rope"], " air jump ", trace["air_jump"], " wall jump ", trace["wall_jump"])
	for s in [Locomotion.State.SPRINT, Locomotion.State.SLIDE, Locomotion.State.WALLRUN, Locomotion.State.MANTLE, Locomotion.State.ROLL, Locomotion.State.AIR]:
		_check(trace["states"].has(s), "script never reached locomotion state %d" % s)
	_check(trace["rope"], "script never attached the grapple")
	_check(trace["air_jump"], "script never double-jumped")
	_check(trace["wall_jump"], "script never wall-jumped")

	var p2 := await _run()
	print("run 2 end ", p2)
	_check(p1.distance_to(p2) < 1e-4, "two runs of the same commands ended %.6f m apart" % p1.distance_to(p2))
	_check(exported.has("pos"), "no state exported at tick %d" % EXPORT_TICK)

	# export / import / replay of the last 40 ticks
	if exported.has("pos"):
		player.input = ScriptedInputSource.new(cmds)
		player.import_sim_state(exported)
		src = player.input as ScriptedInputSource
		src.rewind(EXPORT_TICK)
		src._prev_buttons = cmds[EXPORT_TICK - 1].buttons
		n = EXPORT_TICK
		export_at = -1
		running = true
		player.set_physics_process(true)
		while running:
			await get_tree().physics_frame
		var p3 := player.global_position
		print("replay end ", p3, " vs ", p1, " err ", p3.distance_to(p1))
		_check(p3.distance_to(p1) < 0.02, "replay of the last 40 ticks ended %.4f m from the original" % p3.distance_to(p1))
		_check(end_state["vel"].distance_to(player.velocity) < 0.05, "replay velocity differs by %.3f" % end_state["vel"].distance_to(player.velocity))

	if fails.is_empty():
		print("CMD REPLAY PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("CMD REPLAY FAIL ", m)
		get_node("/root/AudioDirector").quit_game(1)
