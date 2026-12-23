class_name EnetTransport
extends PeerTransport
## Dev transport over ENetMultiplayerPeer. Binds 127.0.0.1 only unless cfg["lan"] is set (Net honours that in debug
## builds only), so a dev host is never reachable from outside the machine.

const DEFAULT_PORT := 7777
const MAX_PEERS := 4

func open_host(cfg: Dictionary) -> Error:
	var p := ENetMultiplayerPeer.new()
	p.set_bind_ip("*" if bool(cfg.get("lan", false)) else "127.0.0.1")
	var err := p.create_server(int(cfg.get("port", DEFAULT_PORT)), int(cfg.get("max_peers", MAX_PEERS)), CHANNELS)
	if err != OK:
		return err
	_adopt(p)
	_be_patient(p)
	return OK

## ENet drops a peer after 5 s without an answer. WebRTC does not, and a PC that loads a room blocks longer than that.
## NetSession decides when a silent peer is gone.
func _be_patient(p: ENetMultiplayerPeer) -> void:
	p.peer_connected.connect(func(id: int) -> void: p.get_peer(id).set_timeout(0, 40000, 60000))

func open_client(cfg: Dictionary) -> Error:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(str(cfg.get("address", "127.0.0.1")), int(cfg.get("port", DEFAULT_PORT)), CHANNELS)
	if err != OK:
		return err
	_adopt(p)
	_be_patient(p)
	return OK
