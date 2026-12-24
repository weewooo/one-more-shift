class_name PeerTransport
extends NetTransport
## NetTransport over any MultiplayerPeer used directly (no SceneMultiplayer, no RPC). A WebRTC transport only has to
## create its WebRTCMultiplayerPeer and assign it to `mp`.

var mp: MultiplayerPeer
var _in: Array = []

func _adopt(peer: MultiplayerPeer) -> void:
	mp = peer
	local_id = mp.get_unique_id()
	mp.peer_connected.connect(func(id: int) -> void: peer_connected.emit(id))
	mp.peer_disconnected.connect(func(id: int) -> void: peer_disconnected.emit(id))

func poll() -> void:
	if not _alive():
		return
	mp.poll()
	if mp == null:
		return
	while mp.get_available_packet_count() > 0:
		var ch := mp.get_packet_channel()
		var from := mp.get_packet_peer()
		var d := mp.get_packet()
		rx_bytes += d.size()
		rx_packets += 1
		_in.append([from, ch, d])

## A peer whose other side has gone answers every call with an engine error.
func _alive() -> bool:
	return mp != null and mp.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED

func send(peer: int, channel: int, reliable: bool, data: PackedByteArray) -> void:
	if not _alive():
		return
	mp.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	mp.transfer_channel = channel
	mp.set_target_peer(peer)
	if mp.put_packet(data) == OK:
		tx_bytes += data.size()
		tx_packets += 1

func take_packets() -> Array:
	var out := _in
	_in = []
	return out

func disconnect_peer(id: int) -> void:
	if mp != null:
		mp.disconnect_peer(id)

func close() -> void:
	if mp != null:
		mp.close()
		mp = null
	_in.clear()

func is_open() -> bool:
	return mp != null

func status() -> int:
	return mp.get_connection_status() if mp != null else MultiplayerPeer.CONNECTION_DISCONNECTED
