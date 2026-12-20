class_name NetSlot
extends RefCounted
## One player of a session, as seen by this peer.

var net_id := 0                 ## NetIds player id, the same on every peer
var peer := 0                   ## transport peer id (1 = the host)
var name := ""
var is_local := false           ## the player this machine controls
var player: Player              ## local player, or on the host the simulated body of a remote peer
var sim: HostPlayer             ## host only: drives `player` from the peer's commands
var remote: RemotePlayer        ## client only: presentation of another player
var welcomed := false
var spawn_state: Dictionary = {}   ## the initial sim state the client imports (host keeps it for the log)

func is_sim() -> bool:
	return sim != null
