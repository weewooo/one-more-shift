class_name NetTransport
extends RefCounted
## Packet transport interface of the net layer. Implementations: EnetTransport (dev, localhost), a WebRTC transport
## (MP-6, wraps a WebRTCMultiplayerPeer through PeerTransport) and SimLink (a wrapper that adds latency, jitter, loss).
## The game never touches SceneMultiplayer or RPCs: it sends raw packets on three channels and parses them with Wire.
## Peer ids follow MultiplayerPeer: the host is 1, a client gets a random positive id.

signal peer_connected(id: int)
signal peer_disconnected(id: int)

const CH_RELIABLE := 0     ## ordered, lobby / spawn / handshake events
const CH_UNRELIABLE := 1   ## commands and snapshots
const CH_BULK := 2         ## reliable bulk (world manifest, reconnect baseline)
const CHANNELS := 3

var local_id := 0
## True when closing the peer can hang the process at exit (GDExtension teardown). Net then ends the process itself.
var needs_hard_exit := false
var tx_bytes := 0
var rx_bytes := 0
var tx_packets := 0
var rx_packets := 0

func open_host(_cfg: Dictionary) -> Error:
	return ERR_UNAVAILABLE

func open_client(_cfg: Dictionary) -> Error:
	return ERR_UNAVAILABLE

## Pump the connection; connection signals fire from here.
func poll() -> void:
	pass

## peer 0 broadcasts to every connected peer (host only).
func send(_peer: int, _channel: int, _reliable: bool, _data: PackedByteArray) -> void:
	pass

## Drains received packets as [peer, channel, data] triplets.
func take_packets() -> Array:
	return []

func disconnect_peer(_id: int) -> void:
	pass

func close() -> void:
	pass

func is_open() -> bool:
	return false

## MultiplayerPeer.ConnectionStatus of the local end.
func status() -> int:
	return MultiplayerPeer.CONNECTION_DISCONNECTED

func stats() -> Dictionary:
	return {"tx_bytes": tx_bytes, "rx_bytes": rx_bytes, "tx_packets": tx_packets, "rx_packets": rx_packets}
