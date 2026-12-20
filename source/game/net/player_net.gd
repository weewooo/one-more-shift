class_name PlayerNet
extends RefCounted
## The owning client of a networked player: client-side prediction with server reconciliation.
##
## The player simulates every command at once (NetLocalSource normalises it to wire resolution first). Commands are kept
## in `hist` with the state they produced. Every ~16 ms a packet carries the last REDUNDANCY commands (unreliable, the
## host drops duplicates). Each host snapshot names the last command the host executed (`ack_seq`) and the state after it:
## when that matches what this client had after the same command (2 cm, 5 cm/s, same locomotion state and grapple phase)
## the history up to it is dropped and nothing else happens; otherwise the host state is imported and the newer commands
## are replayed on top (cosmetic signals muted), and the visual difference is carried by a decaying camera offset.

const SEND_EVERY := 2          ## ticks between command packets (60 Hz)
const REDUNDANCY := 8          ## commands per packet
const POS_TOL := 0.02
const VEL_TOL := 0.05
const SNAP_DIST := 1.5         ## beyond this the correction is a hard snap, no glide
const REPLAY_CAP := 120        ## older than this: the host state is taken without replay
const OFFSET_TIME := 0.1       ## seconds the view offset takes to fade
const HIST_CAP := 512

var player: Player
var source: NetLocalSource
var hist := {}                 ## seq -> {cmd, pos, vel, flags}
var latest: Snapshot
var host_ack := -1
var _blocked_ticks := 0
var hook := Callable()         ## (player, seq) before a command is sampled or replayed (test teleports)
var stats := {"reconciles": 0, "causes": {}, "max_snap": 0.0, "replay_ticks": 0, "snapshots": 0, "hard_snaps": 0,
	"last_err": 0.0, "max_err": 0.0, "events": []}
var _stamp_dt := 1.0 / 120.0

func _init(p: Player, src: NetLocalSource) -> void:
	player = p
	source = src
	source.sink = _on_cmd

func _on_cmd(c: InputCmd) -> void:
	hist[c.seq] = {"cmd": c}

func on_snapshot(s: Snapshot) -> void:
	if latest == null or s.host_tick > latest.host_tick:
		latest = s

## Runs at the start of each physics tick, before the player samples its next command.
func pre_tick(dt: float, session: NetSession) -> void:
	_stamp_dt = dt
	_record()
	_apply_latest()
	_decay_offset(dt)
	if not NetInputSource.can_predict(player.tick, host_ack):
		if _blocked_ticks == 0:
			player.set_physics_process(false)
		# Retry the final input batch at 10 Hz. Polling, snapshots and pings stay live.
		if _blocked_ticks % 12 == 0:
			_send(session)
		_blocked_ticks += 1
		return
	resume_prediction()
	if hook.is_valid():
		hook.call(player, player.tick)
	_send(session)

func resume_prediction() -> void:
	if _blocked_ticks > 0:
		player.set_physics_process(true)
		_blocked_ticks = 0

func _record() -> void:
	var seq := player.tick - 1
	var h: Dictionary = hist.get(seq, {})
	if h.is_empty() or h.has("pos"):
		return
	h["pos"] = player.global_position
	h["vel"] = player.velocity
	h["flags"] = _flags()
	if hist.size() > HIST_CAP:
		var keys := hist.keys()
		keys.sort()
		for i in hist.size() - HIST_CAP:
			hist.erase(keys[i])

func _flags() -> Vector2i:
	return Vector2i(int(player.locomotion.state), int(player.grapple.phase))

func _apply_latest() -> void:
	var s := latest
	latest = null
	if s == null or s.owner_state.is_empty() or s.ack_seq < 0:
		return
	stats["snapshots"] += 1
	host_ack = maxi(host_ack, s.ack_seq)
	var h: Dictionary = hist.get(s.ack_seq, {})
	if h.is_empty() or not h.has("pos"):
		return   # the ack is for a command this client no longer (or not yet) holds
	var host_flags := SimCodec.flags_of(s.owner_state)
	var ep: float = (h["pos"] as Vector3).distance_to(s.owner_state["pos"])
	var ev: float = (h["vel"] as Vector3).distance_to(s.owner_state["vel"])
	stats["last_err"] = ep
	stats["max_err"] = maxf(stats["max_err"], ep)
	var cause := ""
	if ep > POS_TOL:
		cause = "pos"
	elif ev > VEL_TOL:
		cause = "vel"
	elif h["flags"] != host_flags:
		cause = "state"
	if cause == "":
		_trim(s.ack_seq)
		return
	_reconcile(s, cause, ep)

func _trim(ack: int) -> void:
	for k in hist.keys():
		if int(k) <= ack:
			hist.erase(k)

func _reconcile(s: Snapshot, cause: String, err: float) -> void:
	var ack := s.ack_seq
	var next_tick := player.tick
	var old_pos := player.global_position
	stats["reconciles"] += 1
	stats["causes"][cause] = int(stats["causes"].get(cause, 0)) + 1
	var n := next_tick - 1 - ack
	player.locomotion.muted = true
	player.import_sim_state(s.owner_state)   # also sets player.tick = ack + 1
	if n > REPLAY_CAP:
		stats["hard_snaps"] += 1
		player.tick = next_tick
		_trim(next_tick)
	else:
		for seq in range(ack + 1, next_tick):
			var h: Dictionary = hist.get(seq, {})
			if h.is_empty():
				break
			if hook.is_valid():
				hook.call(player, seq)
			player.run_cmd(h["cmd"], _stamp_dt)
			h["pos"] = player.global_position
			h["vel"] = player.velocity
			h["flags"] = _flags()
			stats["replay_ticks"] += 1
		player.tick = next_tick
		_trim(ack)
	player.locomotion.muted = false
	var moved := old_pos - player.global_position
	stats["max_snap"] = maxf(stats["max_snap"], moved.length())
	var ev := stats["events"] as Array
	if ev.size() < 40:
		ev.append("%s err=%.3f snap=%.3f replay=%d ack=%d" % [cause, err, moved.length(), n, ack])
	player.reset_physics_interpolation()
	if moved.length() > SNAP_DIST:
		player.camera_rig.net_offset = Vector3.ZERO
	else:
		player.camera_rig.net_offset += moved

func _decay_offset(dt: float) -> void:
	var o := player.camera_rig.net_offset
	if o != Vector3.ZERO:
		o = o * maxf(0.0, 1.0 - dt / OFFSET_TIME)
		player.camera_rig.net_offset = o if o.length() > 0.0005 else Vector3.ZERO

func _send(session: NetSession) -> void:
	if player.tick == 0 or (_blocked_ticks == 0 and player.tick % SEND_EVERY != 0):
		return
	var last := player.tick - 1
	var first := maxi(0, last - REDUNDANCY + 1)
	var list: Array = []
	for seq in range(first, last + 1):
		var h: Dictionary = hist.get(seq, {})
		if h.has("cmd"):
			list.append(h["cmd"])
	if list.is_empty():
		return
	session.send_unreliable(1, Wire.encode_cmds(list))

func last_sent_seq() -> int:
	return player.tick - 1
