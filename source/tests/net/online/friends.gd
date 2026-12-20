extends Node
## One invite covers admission timeout, rejection, a crash and a fresh match.
const Lobby := preload("res://game/ui/online_lobby.gd")
var role := ""
var key_path := ""
var original := ""
var requests := 0
var connections := 0
var finished := false
var previous_peer := 1
const RTC := preload("res://game/net/online/webrtc_transport.gd")
var interrupted := false
var resuming := false
var original_player := 0
var original_peer := 0
var original_round := 0
var original_match := 0
var ack_after_resume := -1

func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	if not OS.has_feature("editor") or DisplayServer.get_name() != "headless" or not args.has("--oms-local-lobby"):
		_finish(false, "loopback only")
		return
	role = args[0]
	key_path = args[1]
	if role == "host":
		var title := preload("res://game/ui/title_screen.tscn").instantiate() as TitleScreen
		title.background = false
		get_tree().root.add_child(title)
		get_tree().current_scene = title
		title.open_lobby()
		var lobby := title._root.get_child(-1) as Lobby
		lobby.keep_code.button_pressed = true
		Net.lobby_ready.connect(func(code: String):
			original = code
			_mark("", code))
		Net.guest_requested.connect(_review)
		Net.peer_joined.connect(_joined)
		lobby.duel.pressed.emit()
	else:
		Net.set_display_name(role)
		Net.ended.connect(func(_reason: String): _finish(role in ["timeout", "reject"], "removed"))
		if Net.join_online(FileAccess.get_file_as_string(key_path)) != OK:
			_finish(false, "join")
			return
	await get_tree().create_timer(80).timeout
	_finish(false, "timeout")

func _mark(suffix: String, value := "ok") -> void:
	var file := FileAccess.open(key_path + suffix, FileAccess.WRITE)
	file.store_string(value)
	file.close()

func _review(nickname: String) -> void:
	requests += 1
	await get_tree().process_frame
	var title := get_tree().current_scene as TitleScreen
	if not title:
		_finish(false, "no title")
		return
	var lobby := title._root.get_child(-1) as Lobby
	if not lobby or not lobby.approval.visible or not lobby.pending or Net.invite_code() != original or requests > 4 or nickname != ["timeout", "reject", "drop", "next"][requests-1]:
		_finish(false, "approval UI")
		return
	if requests == 1:
		# No response must release the seat without entering gameplay.
		return
	lobby.approval.get_child(1 if requests == 2 else 0).pressed.emit()
	print("FRIENDS reviewed ", requests)

func _joined(_id: int, nickname: String) -> void:
	connections += 1
	var peer: int = Net.session.admitted_peers()[0]
	if not Net.deathmatch or not Net.duel_game or Net.duel_game.score != [0,0] or Net.invite_code() != original or peer <= previous_peer or nickname in ["timeout", "reject"]:
		_finish(false, "fresh duel")
		return
	previous_peer = peer

func _physics_process(_dt: float) -> void:
	if finished:
		return
	if role == "host":
		if connections > 0 and not Net.in_session() and get_tree().current_scene is TitleScreen:
			var title := get_tree().current_scene as TitleScreen
			var lobby := title._root.get_child(-1) as Lobby
			if lobby and lobby.pending and lobby.invite.visible and lobby.code_label.text == original:
				if connections == 1 and not FileAccess.file_exists(key_path + ".ready"):
					_mark(".ready")
				elif connections == 2:
					_finish(requests == 4, "same code, two fresh matches")
		return
	if not Net.in_session() or not Net.duel_game or Net.player_net == null or Net.player_net.host_ack < 80:
		return
	if role == "drop":
		print("FRIENDS PASS abrupt exit")
		OS.kill(OS.get_process_id())
	elif role == "next":
		_resume_guest()
	else:
		_finish(false, "unexpected admission")

# Only this suite's loopback guest drops its own signaling socket. The data
# channel must continue delivering commands to the very same duel instance.
func _resume_guest() -> void:
	var link := Net.session.transport as RTC
	if link == null:
		_finish(false, "wrong transport")
		return
	if not interrupted:
		if link._ws.get_connected_host() != "127.0.0.1" or link._ws.get_connected_port() != 18787:
			_finish(false, "not a local test socket")
			return
		if Net.duel_game.ready_at == 0:
			return
		original = link.code
		original_player = Net.net_id
		original_peer = link.local_id
		original_round = Net.duel_game.ready_at
		original_match = Net.duel_game.get_instance_id()
		interrupted = true
		link._ws.close()
		return
	if link.code != original or link.local_id != original_peer or Net.net_id != original_player or Net.duel_game.get_instance_id() != original_match or Net.duel_game.ready_at != original_round:
		_finish(false, "identity or round changed")
		return
	if link.is_resuming():
		resuming = true
		return
	if not resuming:
		return
	if link._ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_finish(false, "socket was not restored")
		return
	if ack_after_resume < 0:
		ack_after_resume = Net.player_net.host_ack
	elif Net.player_net.host_ack >= ack_after_resume + 40:
		_finish(true, "same guest and round after signaling recovery")

func _finish(ok: bool, why: String) -> void:
	if finished:
		return
	finished = true
	print("FRIENDS ", "PASS" if ok else "FAIL", " ", why)
	if Net.active:
		Net.shutdown()
	AudioDirector.quit_game(int(not ok))
