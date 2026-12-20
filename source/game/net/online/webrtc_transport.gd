extends PeerTransport
## Private lobby signaling uses TLS. Game packets travel only over WebRTC.
signal lobby_ready(code: String)
signal failed(reason: String)

const ENDPOINT := "wss://dashboard.relicstech.site/oms/ws"
const CHANNEL_CONFIG := [MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, MultiplayerPeer.TRANSFER_MODE_RELIABLE]
const ERRORS := {
	"full": "This lobby is full.",
	"in_match": "This lobby is already playing.",
	"version": "Lobby version mismatch. Update the game.",
	"not_found": "Lobby not found. Check the code.",
	"rate_limited": "Too many lobby requests. Wait a minute.",
	"busy": "Lobby service busy. Try again later.",
}
var code := ""
var _host := false
var _version := Wire.MATCH_VERSION
var _ws := WebSocketPeer.new()
var _rtc := WebRTCMultiplayerPeer.new()
var _request := {}
var _ice := {}
var _waiting: Array[Dictionary] = []
var _sent_hello := false
var _closed := false
var _next_ping := 0
var _remote_sdp := {}
var _candidates := {}
var _opening := {}

func open_host(cfg: Dictionary) -> Error:
	_host = true
	_request = {"t": "create", "max": int(cfg.get("max_players", 2))}
	return _open()

func open_client(cfg: Dictionary) -> Error:
	var key := str(cfg.get("code", "")).strip_edges().to_upper()
	if key.length() != 6:
		return ERR_INVALID_PARAMETER
	for c in key:
		if c not in "23456789ABCDEFGHJKMNPQRSTUVWXYZ":
			return ERR_INVALID_PARAMETER
	_request = {"t": "join", "code": key}
	return _open()

func _open() -> Error:
	_next_ping = Time.get_ticks_msec() + 10000
	return _ws.connect_to_url(ENDPOINT)

func _write(msg: Dictionary) -> void:
	if not _closed and _ws.send_text(JSON.stringify(msg)) != OK:
		_fail("Lobby connection lost.")

func _fail(reason: String) -> void:
	if _closed:
		return
	close()
	failed.emit(reason)

func set_locked(locked: bool) -> void:
	if _host and not code.is_empty():
		_write({"t": "lock", "locked": locked})

func poll() -> void:
	if _closed:
		return
	_ws.poll()
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and not _sent_hello:
		_sent_hello = true
		_write({"t": "hello", "game": "oms", "proto": 1, "v": _version})
	while not _closed and _ws.get_available_packet_count() > 0:
		var frame := _ws.get_packet()
		if frame.size() > 16384:
			_fail("Invalid lobby response.")
			return
		var msg: Variant = JSON.parse_string(frame.get_string_from_utf8())
		if not msg is Dictionary:
			_fail("Invalid lobby response.")
			return
		_handle(msg)
	if _closed:
		return
	if _ws.get_ready_state() >= WebSocketPeer.STATE_CLOSING:
		_fail("Lost contact with lobby service.")
		return
	var now := Time.get_ticks_msec()
	if now >= _next_ping:
		if _ice.is_empty():
			_fail("Lobby connection timed out.")
			return
		_next_ping = now + 60000
		_write({"t": "ping"})
	super.poll()
	for id in _opening.keys():
		if _rtc.has_peer(id) and _rtc.get_peer(id).connected:
			_opening.erase(id)
		elif now >= _opening[id]:
			_reject(id)

func _handle(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"hello_ok":
			_write(_request)
		"created", "joined":
			code = str(msg.code)
			var err := _rtc.create_server(CHANNEL_CONFIG) if _host else _rtc.create_client(int(msg.peer), CHANNEL_CONFIG)
			if err != OK:
				_fail("Could not start WebRTC.")
				return
			_adopt(_rtc)
			_write({"t": "turn"})
		"ice":
			var servers := []
			if msg.get("stun") is Array and not msg.stun.is_empty():
				servers.append({"urls": msg.stun})
			if msg.get("turn") is Array and not msg.turn.is_empty():
				# The shipped libjuice backend supports TURN over UDP only.
				var udp: Array = msg.turn.filter(func(url: String): return url.begins_with("turn:") and not "transport=tcp" in url)
				if not udp.is_empty():
					servers.append({"urls": udp, "username": msg.username, "credential": msg.credential})
			_ice = {"iceServers": servers}
			if not _host:
				_add(1)
			for pending in _waiting:
				if not _closed:
					_handle(pending)
			_waiting.clear()
			if not _closed:
				lobby_ready.emit(code)
		"peer_joined", "peer_left", "sig":
			if _ice.is_empty():
				if _waiting.size() >= 64:
					_fail("Too many pending lobby messages.")
					return
				_waiting.append(msg)
			elif msg.t == "sig":
				_signal_from(int(msg.from), msg.kind, msg.data)
			elif _host and msg.t == "peer_joined":
				_add(int(msg.peer))
			elif msg.t == "peer_left":
				_remove(int(msg.peer))
		"error":
			if msg.code != "no_such_peer":
				_fail(ERRORS.get(msg.code, "Lobby request failed."))
		"kicked":
			_fail("The host removed you from the lobby.")
		"closed":
			_fail("The host left or the lobby expired.")

func _add(id: int) -> void:
	if _rtc.has_peer(id):
		return
	needs_hard_exit = true
	var pc := WebRTCPeerConnection.new()
	if pc.initialize(_ice) != OK or _rtc.add_peer(pc, id) != OK:
		_fail("WebRTC initialization failed.")
		return
	_opening[id] = Time.get_ticks_msec() + 10000
	_candidates[id] = []
	pc.session_description_created.connect(_description.bind(id))
	pc.ice_candidate_created.connect(_candidate.bind(id))
	if _host and pc.create_offer() != OK:
		_reject(id)

func _description(kind: String, data: String, id: int) -> void:
	if _closed or not _rtc.has_peer(id):
		return
	var pc: WebRTCPeerConnection = _rtc.get_peer(id).connection
	if pc.set_local_description(kind, data) != OK:
		_reject(id)
		return
	_send_signal(id, kind, data)

func _candidate(mid: String, index: int, candidate: String, id: int) -> void:
	if not _closed and _rtc.has_peer(id):
		_send_signal(id, "ice", JSON.stringify([mid, index, candidate]))

func _send_signal(id: int, kind: String, data: String) -> void:
	_write({"t": "sig", "to": id, "kind": kind, "data": data})

func _signal_from(id: int, kind: String, data: String) -> void:
	if not _opening.has(id) or not _rtc.has_peer(id):
		return
	var pc: WebRTCPeerConnection = _rtc.get_peer(id).connection
	if kind == "ice":
		var parts: Variant = JSON.parse_string(data)
		if not parts is Array or parts.size() != 3 or not parts[0] is String or not parts[1] is float or not parts[2] is String or parts[1] < 0 or parts[1] > 65535:
			_reject(id)
			return
		if _candidates[id].size() >= 48:
			_reject(id)
			return
		_candidates[id].append(parts)
	else:
		if _remote_sdp.has(id) or kind != ("answer" if _host else "offer") or pc.set_remote_description(kind, data) != OK:
			_reject(id)
			return
		_remote_sdp[id] = true
	if _remote_sdp.has(id):
		for ice: Array in _candidates[id]:
			pc.add_ice_candidate(ice[0], int(ice[1]), ice[2])
		_candidates[id].clear()

func _reject(id: int) -> void:
	if _host:
		disconnect_peer(id)
	else:
		_fail("Could not connect to the host.")

func _remove(id: int) -> void:
	_opening.erase(id)
	_candidates.erase(id)
	_remote_sdp.erase(id)
	if _rtc.has_peer(id):
		_rtc.remove_peer(id)

func disconnect_peer(id: int) -> void:
	if _host:
		_write({"t": "kick", "peer": id})
	_remove(id)

func close() -> void:
	if _closed:
		return
	_closed = true
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text('{"t":"leave"}')
		_ws.poll()
	_ws.close()
	_ice.clear()
	_waiting.clear()
	_opening.clear()
	_candidates.clear()
	_remote_sdp.clear()
	super.close()
