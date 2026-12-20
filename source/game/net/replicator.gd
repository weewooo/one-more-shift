class_name Replicator
extends RefCounted
## Host: collects player state and sends each client its snapshot at ~30 Hz (every INTERVAL host ticks).

const INTERVAL := 4   ## 120 Hz / 4 = 30 Hz

var sent := 0
var last_size := 0

## State of a player as other peers see it.
static func entry_of(slot: NetSlot) -> Dictionary:
	var p := slot.player
	if p == null or not is_instance_valid(p):
		return {}
	var yaw := p.cmd.yaw if slot.sim != null else p.camera_rig.yaw
	var pitch := p.cmd.pitch if slot.sim != null else p.camera_rig.pitch
	var grappling := p.grapple.is_attached()
	var e := {
		"id": slot.net_id, "pos": p.global_position, "vel": p.velocity, "yaw": yaw, "pitch": pitch,
		"flags": Wire.pack_flags(p.locomotion.state, p.locomotion.crouching, grappling, not p.dead),
	}
	if grappling:
		e["anchor"] = p.grapple.anchor
	return e

func tick(host_tick: int, slots: Dictionary, session: NetSession) -> void:
	if host_tick % INTERVAL != 0:
		return
	var entries: Dictionary = {}
	for s: NetSlot in slots.values():
		entries[s.net_id] = entry_of(s)
	for s: NetSlot in slots.values():
		if s.sim == null or not s.welcomed:
			continue
		var others: Array = []
		for id in entries:
			if id != s.net_id and not (entries[id] as Dictionary).is_empty():
				others.append(entries[id])
		var d := Snapshot.encode(host_tick, s.sim.src.ack_seq, s.player.export_sim_state(), others)
		last_size = d.size()
		sent += 1
		session.send_unreliable(s.peer, d)
