extends NetTransport
## Direct ENet, no relay or discovery. A fresh challenge binds both proofs to
## this connection. Gameplay packets are authenticated but not encrypted.
enum Frame { CHALLENGE = 41, PROOF, ACCEPT, DENY, CLIENT, SERVER }
const NONCE := 32
const TAG := 32
const AUTH_MS := 5000
const MAX_FRAME := 4096 + TAG + 6
var failure := ""
var _server := false
var _peer: ENetMultiplayerPeer
var _secret := PackedByteArray()
var _crypto := Crypto.new()
var _pending := {}
var _keys := {}
var _inbox: Array = []

static func valid_ip(address: String) -> bool:
	if not address.is_valid_ip_address() or address.contains(":"):
		return false
	var octets := address.split(".")
	if octets.size() != 4:
		return false
	for part in octets:
		if str(int(part)) != part:
			return false
	return address == "127.0.0.1" or octets[0] == "10" or address.begins_with("192.168.") or (
		octets[0] == "172" and int(octets[1]) >= 16 and int(octets[1]) <= 31)

static func valid_token(token: String) -> bool:
	if token.length() != 32:
		return false
	for i in token.length():
		if token[i].to_lower() not in "0123456789abcdef":
			return false
	return true

func open_host(cfg: Dictionary) -> Error:
	return _open(cfg, true)

func open_client(cfg: Dictionary) -> Error:
	return _open(cfg, false)

func _open(cfg: Dictionary, serving: bool) -> Error:
	var ip := str(cfg.get("address", ""))
	var token := str(cfg.get("invite", ""))
	var port := int(cfg.get("port", 0))
	if not valid_ip(ip) or not valid_token(token) or port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	# Never allow a wildcard or fall back from a missing adapter to all NICs.
	if serving and ip != "127.0.0.1" and ip not in IP.get_local_addresses():
		return ERR_INVALID_PARAMETER
	_server = serving
	_secret = token.hex_decode()
	_peer = ENetMultiplayerPeer.new()
	var result: Error
	if serving:
		_peer.set_bind_ip(ip)
		# Allow a few handshakes beyond the two seats to signal FULL.
		result = _peer.create_server(port, 6, CHANNELS)
	else:
		result = _peer.create_client(ip, port, CHANNELS)
	if result != OK:
		close()
		return result
	local_id = _peer.get_unique_id()
	_peer.peer_connected.connect(_begin)
	_peer.peer_disconnected.connect(_lost)
	return OK

func _begin(id: int) -> void:
	if _server:
		# A private bind alone would still accept a public source forwarded
		# by a router. Reject it before issuing a challenge or allocating a slot.
		var connection := _peer.get_peer(id)
		if connection == null or not valid_ip(connection.get_remote_address().trim_prefix("::ffff:")):
			disconnect_peer(id)
			return
	if not _server and id != 1:
		return
	var challenge := _crypto.generate_random_bytes(NONCE)
	if challenge.size() != NONCE:
		disconnect_peer(id)
		return
	_pending[id] = {"challenge": challenge, "until": Time.get_ticks_msec() + AUTH_MS}
	if _server:
		_raw(id, CH_RELIABLE, true, PackedByteArray([Frame.CHALLENGE]) + challenge)

func _lost(id: int) -> void:
	_pending.erase(id)
	if _keys.erase(id):
		peer_disconnected.emit(id)

func _mac(key: PackedByteArray, payload: PackedByteArray) -> PackedByteArray:
	return _crypto.hmac_digest(HashingContext.HASH_SHA256, key, payload)

func _authenticate(id: int, data: PackedByteArray) -> void:
	if not _pending.has(id) or data.is_empty():
		return
	var request: Dictionary = _pending[id]
	if request.has("denied"):
		return
	var nonce: PackedByteArray = request.challenge
	var key: PackedByteArray
	if _server:
		if data[0] != Frame.PROOF or data.size() != 1 + NONCE + TAG:
			return
		key = _mac(_secret, nonce + data.slice(1, 1 + NONCE))
		if not _crypto.constant_time_compare(_mac(key, PackedByteArray([Frame.PROOF])), data.slice(1 + NONCE)):
			_raw(id, CH_RELIABLE, true, PackedByteArray([Frame.DENY]))
			request.until = Time.get_ticks_msec() + 300
			request.denied = true
			return
		_raw(id, CH_RELIABLE, true, PackedByteArray([Frame.ACCEPT]) + _mac(key, PackedByteArray([Frame.ACCEPT])))
	else:
		if data[0] == Frame.DENY:
			failure = "Invalid or expired invite."
			return
		if data[0] == Frame.CHALLENGE and data.size() == 1 + NONCE and not request.has("key"):
			key = _mac(_secret, data.slice(1) + nonce)
			request.key = key
			_raw(id, CH_RELIABLE, true, PackedByteArray([Frame.PROOF]) + nonce + _mac(key, PackedByteArray([Frame.PROOF])))
			return
		if data[0] != Frame.ACCEPT or not request.has("key") or data.size() != 1 + TAG:
			return
		key = request.key
		if not _crypto.constant_time_compare(_mac(key, PackedByteArray([Frame.ACCEPT])), data.slice(1)):
			failure = "Invalid or expired invite."
			return
	_pending.erase(id)
	_keys[id] = {"key": key, "tx": [0,0,0], "rx": [0,0,0]}
	peer_connected.emit(id)

func _raw(id: int, channel: int, reliable: bool, packet: PackedByteArray) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_peer.transfer_channel = channel
	_peer.set_target_peer(id)
	if _peer.put_packet(packet) == OK:
		tx_bytes += packet.size()
		tx_packets += 1

func send(id: int, channel: int, reliable: bool, data: PackedByteArray) -> void:
	if id == 0 and _server:
		for target: int in _keys:
			send(target, channel, reliable, data)
		return
	if not _keys.has(id) or channel < 0 or channel >= CHANNELS:
		return
	var record: Dictionary = _keys[id]
	record.tx[channel] += 1
	var packet := PackedByteArray([Frame.SERVER if _server else Frame.CLIENT, channel, 0, 0, 0, 0])
	packet.encode_u32(2, record.tx[channel])
	packet.append_array(data)
	_raw(id, channel, reliable, packet + _mac(record.key, packet))

func poll() -> void:
	if _peer == null:
		return
	_peer.poll()
	for id: int in _pending.keys():
		if Time.get_ticks_msec() >= _pending[id].until:
			disconnect_peer(id)
	for i in mini(_peer.get_available_packet_count(), 128):
		var id := _peer.get_packet_peer()
		var ch := _peer.get_packet_channel()
		var data := _peer.get_packet()
		rx_packets += 1
		rx_bytes += data.size()
		if data.size() > MAX_FRAME or ch < 0 or ch >= CHANNELS:
			continue
		if not _keys.has(id):
			if ch == CH_RELIABLE:
				_authenticate(id, data)
			continue
		if data.size() <= TAG + 6 or data[0] != (Frame.CLIENT if _server else Frame.SERVER) or data[1] != ch:
			continue
		var record: Dictionary = _keys[id]
		var seq := data.decode_u32(2)
		if seq <= record.rx[ch]:
			continue
		var payload := data.slice(0, data.size() - TAG)
		if not _crypto.constant_time_compare(_mac(record.key, payload), data.slice(data.size() - TAG)):
			continue
		record.rx[ch] = seq
		_inbox.append([id, ch, payload.slice(6)])

func take_packets() -> Array:
	var result := _inbox
	_inbox = []
	return result

func disconnect_peer(id: int) -> void:
	_pending.erase(id)
	_keys.erase(id)
	if _peer != null:
		_peer.disconnect_peer(id)

func close() -> void:
	if _peer:
		_peer.close()
	_peer = null
	_pending.clear()
	_keys.clear()
	_inbox.clear()
	_secret.clear()

func is_open() -> bool:
	return _peer != null

func status() -> int:
	return _peer.get_connection_status() if _peer else MultiplayerPeer.CONNECTION_DISCONNECTED
