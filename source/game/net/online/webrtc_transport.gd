extends PeerTransport
## The lobby server introduces two PCs to each other (TLS). Game packets travel only over WebRTC, so losing the lobby later
## costs nothing: the guest forgets it, the host opens a new code in the background.
signal lobby_ready(code: String)             ## host: also again when the code had to change
signal failed(id: StringName, text: String)

## The shared lobby service has its own version, unchanged since 0.3.4. NetLink compares game version and Wire.PROTOCOL.
const LOBBY_VERSION := "0.3.4"
const ENDPOINT := "wss://dashboard.relicstech.site/oms/ws"
const CHANNEL_CONFIG := [MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, MultiplayerPeer.TRANSFER_MODE_RELIABLE]
const SEATS := 4                              ## places in the lobby. More than players, so an old place never blocks a rejoin
const REOPEN := [1.0, 2.0, 5.0, 10.0, 20.0, 40.0]
const SOCKET_TIMEOUT := 10000
const ERRORS := {
	"full": [&"full", "Two players are already in this session."],
	"in_match": [&"busy_playing", "This session is closed for new players."],
	"version": [&"version", "This version of the game can no longer use the online service. Please update."],
	"not_found": [&"not_found", "No open session with this code. Ask your friend for the current one."],
	"rate_limited": [&"no_service", "Too many attempts. Wait a minute and try again."],
	"busy": [&"no_service", "The online service is full right now. Try again in a few minutes."],
}
const NO_SERVICE := "The online service does not answer. Check your internet connection and try again."
const NO_CONNECTION := "Your PCs could not reach each other. A firewall or the router may block it."


var code := ""
var healthy := Callable()                     ## func(peer: int) -> bool, asked before a place is reused
var _host := false
var _ws := WebSocketPeer.new()
var _rtc := WebRTCMultiplayerPeer.new()
var _request := {}
var _ice := {}
var _early: Array[Dictionary] = []
var _greeted := false
var _closed := false
var _deadline := 0                            ## ms, answer of the service expected until then
var _next_ping := 0
var _last_poll := 0
var _socket := false                          ## the lobby connection is in use
var _reopen_at := 0
var _reopen_n := 0
var _remote_sdp := {}
var _candidates := {}
var _opening := {}                            ## peer -> ms until the attempt counts as failed

func open_host(cfg: Dictionary) -> Error:
	_host = true
	_request = {"t": "create", "max": SEATS}
	peer_disconnected.connect(_forget)
	var err := _rtc.create_server(CHANNEL_CONFIG)
	if err != OK:
		return err
	_adopt(_rtc)
	return _open_socket()

func open_client(cfg: Dictionary) -> Error:
	_request = {"t": "join", "code": str(cfg.get("code", ""))}
	return _open_socket()

func _open_socket() -> Error:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	_greeted = false
	_socket = true
	_ice = {}
	_early.clear()
	_last_poll = Time.get_ticks_msec()
	_deadline = _last_poll + SOCKET_TIMEOUT
	return _ws.connect_to_url(ENDPOINT)

func _write(msg: Dictionary) -> void:
	if _socket and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))

func _fail(id: StringName, text: String) -> void:
	if _closed:
		return
	close()
	failed.emit(id, text)

func _linked() -> bool:
	return not _host and mp != null and _rtc.has_peer(1) and _rtc.get_peer(1).connected

## The lobby connection broke. Only somebody who still needs it has a problem.
func _lost_socket() -> void:
	_socket = false
	if _host and not code.is_empty():
		var wait: float = REOPEN[mini(_reopen_n, REOPEN.size() - 1)]
		_reopen_n += 1
		_reopen_at = Time.get_ticks_msec() + int(wait * 1000.0)
	elif not _linked():
		_fail(&"no_service", NO_SERVICE)

func poll() -> void:
	if _closed:
		return
	var now := Time.get_ticks_msec()
	# Loading blocks this PC. Nobody read the answers in that time, so it does not count against the deadlines.
	var stall := now - _last_poll
	_last_poll = now
	if stall > 250:
		_deadline += stall
		for id: int in _opening:
			_opening[id] += stall
	if _socket:
		_poll_socket(now)
	elif _reopen_at > 0 and now >= _reopen_at:
		_reopen_at = 0
		if _open_socket() != OK:
			_lost_socket()
	if _closed:
		return
	super.poll()
	for id: int in _opening.keys():
		if _rtc.has_peer(id) and _rtc.get_peer(id).connected:
			_opening.erase(id)
		elif now >= _opening[id]:
			_reject(id)

func _poll_socket(now: int) -> void:
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _greeted:
		_greeted = true
		_write({"t": "hello", "game": "oms", "proto": 1, "v": LOBBY_VERSION})
	while _socket and not _closed and _ws.get_available_packet_count() > 0:
		var frame := _ws.get_packet()
		var msg: Variant = JSON.parse_string(frame.get_string_from_utf8()) if frame.size() <= 16384 else null
		if msg is Dictionary:
			_handle(msg)
	if _closed or not _socket:
		return
	if state == WebSocketPeer.STATE_CLOSED or (_ice.is_empty() and now >= _deadline):
		_ws.close()
		_lost_socket()
	elif not _ice.is_empty() and now >= _next_ping:
		_next_ping = now + 60000
		_write({"t": "ping"})

func _handle(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"hello_ok":
			_write(_request)
		"created", "joined":
			code = str(msg.get("code", ""))
			if not _host:
				if mp != null or _rtc.create_client(int(msg.get("peer", 0)), CHANNEL_CONFIG) != OK:
					_fail(&"no_connection", NO_CONNECTION)
					return
				_adopt(_rtc)
			_write({"t": "turn"})
		"ice":
			_ice = {"iceServers": _servers(msg)}
			_next_ping = Time.get_ticks_msec() + 60000
			_reopen_n = 0
			if not _host:
				_add(1)
			var list := _early
			_early = []
			for pending in list:
				if not _closed:
					_handle(pending)
			if not _closed:
				lobby_ready.emit(code)
		"peer_joined", "sig":
			if _ice.is_empty():
				if _early.size() < 64:
					_early.append(msg)
			elif msg["t"] == "sig":
				_signal_from(int(msg.get("from", 0)), str(msg.get("kind", "")), str(msg.get("data", "")))
			elif _host:
				_joined(int(msg.get("peer", 0)))
		"error":
			var why: Array = ERRORS.get(msg.get("code", ""), [])
			if msg.get("code") == "no_such_peer":
				return
			if _host and not code.is_empty():
				_ws.close()
				_lost_socket()
			elif not _linked():
				_fail(why[0] if why else &"no_service", why[1] if why else NO_SERVICE)
		"kicked", "closed":
			# `closed` also comes when the lobby gets too old. A running connection does not care.
			_ws.close()
			_lost_socket()

static func _servers(msg: Dictionary) -> Array:
	var servers := []
	if msg.get("stun") is Array and not msg["stun"].is_empty():
		servers.append({"urls": msg["stun"]})
	if msg.get("turn") is Array:
		# The shipped libjuice backend supports TURN over UDP only.
		var udp: Array = msg["turn"].filter(func(url: Variant) -> bool: return url is String and url.begins_with("turn:") and not "transport=tcp" in url)
		if not udp.is_empty():
			servers.append({"urls": udp, "username": msg.get("username", ""), "credential": msg.get("credential", "")})
	return servers

func _joined(id: int) -> void:
	if id < 2:
		return
	if _rtc.has_peer(id):
		# A new lobby counts from 2 again. A living connection keeps its number, the newcomer has to try once more.
		if _rtc.get_peer(id).connected and healthy.is_valid() and healthy.call(id):
			_write({"t": "kick", "peer": id})
			return
		disconnect_peer(id, false)
	_add(id)

func _add(id: int) -> void:
	needs_hard_exit = true
	var pc := WebRTCPeerConnection.new()
	if pc.initialize(_ice) != OK or _rtc.add_peer(pc, id) != OK:
		_reject(id)
		return
	_opening[id] = Time.get_ticks_msec() + int(NetRules.DIAL_TIMEOUT * 1000.0)
	_candidates[id] = []
	pc.session_description_created.connect(_description.bind(id))
	pc.ice_candidate_created.connect(_candidate.bind(id))
	if _host and pc.create_offer() != OK:
		_reject(id)

func _description(kind: String, data: String, id: int) -> void:
	if _closed or not _rtc.has_peer(id):
		return
	var pc: WebRTCPeerConnection = _rtc.get_peer(id)["connection"]
	if pc.set_local_description(kind, data) != OK:
		_reject(id)
		return
	_write({"t": "sig", "to": id, "kind": kind, "data": data})

func _candidate(mid: String, index: int, candidate: String, id: int) -> void:
	if not _closed and _opening.has(id):
		_write({"t": "sig", "to": id, "kind": "ice", "data": JSON.stringify([mid, index, candidate])})

func _signal_from(id: int, kind: String, data: String) -> void:
	if not _opening.has(id) or not _rtc.has_peer(id):
		return
	var pc: WebRTCPeerConnection = _rtc.get_peer(id)["connection"]
	if kind == "ice":
		var parts: Variant = JSON.parse_string(data)
		if not parts is Array or parts.size() != 3 or not parts[0] is String or not parts[1] is float or not parts[2] is String \
				or parts[1] < 0 or parts[1] > 65535 or _candidates[id].size() >= 48:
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
		_fail(&"no_connection", NO_CONNECTION)

func _forget(id: int) -> void:
	_opening.erase(id)
	_candidates.erase(id)
	_remote_sdp.erase(id)

func disconnect_peer(id: int, tell := true) -> void:
	if _host and tell:
		_write({"t": "kick", "peer": id})
	_forget(id)
	if _rtc.has_peer(id):
		_rtc.remove_peer(id)

func close() -> void:
	if _closed:
		return
	_closed = true
	if _socket and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text('{"t":"leave"}')
		_ws.poll()
	_ws.close()
	_socket = false
	_opening.clear()
	super.close()
