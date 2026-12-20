extends SceneTree
## WSS + WebRTC integration probe. Each role runs in a separate process.

class Probe extends "res://game/net/online/webrtc_transport.gd":
	# Restrict outbound ICE to relay candidates on the host and mapped
	# addresses on the client. This does not prove which pair ICE selects.
	var relay_only := false
	var relay_sent := 0

	func _send_signal(id: int, kind: String, data: String) -> void:
		if relay_only:
			if kind == "ice":
				if not (" typ relay " if _host else " typ srflx ") in data:
					return
				if _host: relay_sent += 1
			else:
				var filtered := PackedStringArray()
				for line in data.split("\n"):
					if not line.begins_with("a=candidate:"):
						filtered.append(line)
				data = "\n".join(filtered)
		super._send_signal(id, kind, data)

var link := Probe.new()
var peer := 0
var failure := ""
var seen := {}
var done := false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var host := args[0] == "host"
	link._version = args[1]
	link.relay_only = "--relay" in args
	link.lobby_ready.connect(func(key: String):
		if host:
			var file := FileAccess.open(args[2], FileAccess.WRITE)
			file.store_string(key)
			file.close())
	link.failed.connect(func(reason: String): failure = reason)
	link.peer_connected.connect(func(id: int): peer = id)
	var err := link.open_host({"max_players": 2}) if host else link.open_client({"code": args[2]})
	var start := Time.get_ticks_msec()
	var sent := 0
	var finish_at := 0
	while err == OK and failure.is_empty() and Time.get_ticks_msec() - start < 17000:
		link.poll()
		if peer > 0 and Time.get_ticks_msec() >= sent:
			sent = Time.get_ticks_msec() + 80
			for i in 3:
				link.send(peer, i, i != 1, PackedByteArray([i, int(host), int(seen.size() == 3)]))
		for p in link.take_packets():
			var d: PackedByteArray = p[2]
			if p[0] == peer and d.size() == 3 and d[1] == int(not host) and d[0] == p[1]:
				seen[d[0]] = true
				if seen.size() == 3 and d[2] == 1:
					done = true
		if done and finish_at == 0:
			finish_at = Time.get_ticks_msec() + 350
		if done and Time.get_ticks_msec() >= finish_at:
			break
		OS.delay_msec(4)
	if link.relay_only and host and link.relay_sent < 1:
		done = false
	print("RTC ", "PASS" if done else "FAIL", " channels=", seen.keys(), " relay_candidates=", link.relay_sent, " reason=", failure, " err=", err)
	link.close()
	OS.delay_msec(150)
	if link.needs_hard_exit:
		OS.kill(OS.get_process_id())
	else:
		quit(1)
