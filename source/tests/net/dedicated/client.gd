extends Node
## Controlled by run.ps1. Only the local player's normal command source is replaced.
const Updates := preload("res://game/ui/update_check.gd")
const Link := preload("res://game/net/dedicated/friends_transport.gd")
const Lobby := preload("res://game/ui/online_lobby.gd")
const ADDRESS := "127.0.0.1"

class Trigger extends InputSource:
	var enabled := false
	var last_shot := -100
	var shots := 0

	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		c.yaw = 0.0 if Net.net_id == 1 else PI
		var d := Net.duel_game
		if enabled and is_instance_valid(d) and d.winner < 0 and d.ready_at > 0 and Net.tick >= d.ready_at + 36 and tick - last_shot >= 84:
			c.buttons = InputCmd.B.FIRE
			c.edges = InputCmd.B.FIRE
			last_shot = tick
			shots += 1
		return c

var role := ""
var phase := ""
var folder := ""
var drive := Trigger.new()
var admitted := false
var rejected := ""
var done := false
var started := false
var driving := false
var scored := 0
var finished := false
var loss_expected := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() < 4 or DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy":
		_finish(false, "invalid test environment")
		return
	role = args[0]
	phase = args[1]
	folder = args[2]
	var port := int(args[3])
	var invite := OS.get_environment("OMS_FRIENDS_TOKEN")
	OS.unset_environment("OMS_FRIENDS_TOKEN")
	if invite.length() != 32 or not invite.is_valid_hex_number(false) or not DirAccess.dir_exists_absolute(folder):
		_finish(false, "invalid fixture")
		return
	# Remain alive through the real join and title transitions. Avoid an external
	# update lookup on returning to title during this loopback-only check.
	get_tree().current_scene = null
	get_tree().root.add_child(Updates.create_session())
	Net.refused.connect(func(reason: String): rejected = reason)
	Net.joined.connect(func(_id: int): admitted = true)
	Net.set_display_name("Copper" if role == "a" else "River")
	if role == "invalid":
		for rejected_address: String in ["", "0.0.0.0", "127.0.0.2", "192.0.2.1", "172.32.0.1", "::", "localhost"]:
			if Link.valid_ip(rejected_address):
				_finish(false, "listener accepted an unsupported address")
				return
		for allowed: String in [ADDRESS, "192.168.10.1", "10.1.1.2", "172.16.0.1", "172.31.255.1"]:
			if not Link.valid_ip(allowed):
				_finish(false, "private address rejected")
				return
		for malformed: String in ["", invite.left(31), invite + "0", "z".repeat(32)]:
			if Net.join_friends(ADDRESS, port, malformed) != ERR_INVALID_PARAMETER or Net.active:
				_finish(false, "malformed invite accepted")
				return
	if role == "b":
		# Exercise the UI parser and submit path without accessing the system clipboard.
		var lobby := Lobby.new()
		add_child(lobby)
		lobby.entry.text = "%s:%d#%s" % [ADDRESS, port, invite]
		lobby.entry.text_changed.emit(lobby.entry.text)
		if not lobby.entry.secret:
			_finish(false, "invite not masked")
			return
		lobby.entry.text_submitted.emit(lobby.entry.text)
		if not Net.active or not Net.is_friends or not lobby.entry.text.is_empty() or invite in lobby.status.text:
			_finish(false, "private invite form")
			return
		lobby.queue_free()
	elif Net.join_friends(ADDRESS, port, invite) != OK:
		_finish(false, "could not start connection")
		return
	started = true
	await get_tree().create_timer(85.0, true, false, true).timeout
	_finish(false, "timed out")

func _mark(kind: String) -> void:
	var file := FileAccess.open(folder.path_join(phase + "-" + role + "-" + kind), FileAccess.WRITE)
	if file == null:
		_finish(false, "could not write synchronization marker")
		return
	file.store_string(str(Net.net_id))
	file.close()

func _flag(kind: String) -> bool:
	return FileAccess.file_exists(folder.path_join(phase + "-" + kind))

func _physics_process(_dt: float) -> void:
	if not started or finished:
		return
	if role in ["invalid", "full"]:
		if admitted or Net.in_session() or not Net.slots.is_empty():
			_finish(false, "uninvited participant received game state")
		elif not Net.active:
			var expected := "Invalid or expired invite." if role == "invalid" else "Lobby is full."
			_finish(rejected == expected, "explicit refusal")
		return
	if done:
		if _flag("leave"):
			_finish(true, "agreed score")
		return
	if loss_expected and not Net.active:
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == "res://game/ui/title_screen.tscn":
			_finish(Net.slots.is_empty() and Net.duel_game == null and Net.player_net == null, "returned to title")
		return
	if not Net.active:
		_finish(false, "unexpected disconnect")
		return
	if not admitted or not is_instance_valid(Net.duel_game) or Net.player_net == null:
		return
	var d := Net.duel_game
	if d.ready_at <= 0 or Net.player_net.host_ack < 1:
		return
	if not Net.is_client() or not Net.is_friends or not Net.in_session() or Net.net_id not in [1, 2] or Net.slots.size() != 2 or d.mine != 1 or Net.map_id != 0:
		_finish(false, "dedicated client or roster invariant")
		return
	var other: NetSlot = Net.slots.get(3 - Net.net_id)
	if other == null or other.is_local or other.name != ("River" if role == "a" else "Copper") or not is_instance_valid(other.remote):
		_finish(false, "remote operator identity")
		return
	if not driving:
		if d.score != [0, 0] or d.hp != [100, 100] or d.winner >= 0:
			_finish(false, "stale match state")
			return
		driving = true
		drive.drives_look = true
		Net.player_net.source.set_inner(drive)
		_mark("ready")
	if phase == "rejoin":
		loss_expected = true
		return
	drive.enabled = Net.net_id == 1 and _flag("fire")
	var mine := 1 if Net.net_id == 1 else 0
	if d.score[1 - mine] != 0 or d.score[mine] < scored:
		_finish(false, "score diverged")
		return
	scored = d.score[mine]
	if d.winner < 0:
		return
	if d.winner != mine or scored != 5 or d.hp[1 - mine] != 0 or (Net.net_id == 1 and drive.shots < 10):
		_finish(false, "wrong local result")
		return
	done = true
	print("FRIEND QA result id=", Net.net_id, " score=", d.score, " winner=", d.winner, " shots=", drive.shots)
	_mark("result")

func _finish(ok: bool, detail: String) -> void:
	if finished:
		return
	finished = true
	if Net.active:
		Net.shutdown()
	print("FRIEND QA ", "PASS" if ok else "FAIL", " ", phase, " ", role, " ", detail)
	AudioDirector.quit_game(0 if ok else 1)
