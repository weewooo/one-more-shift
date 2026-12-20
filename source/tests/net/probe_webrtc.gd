extends SceneTree
# Probe: the webrtc-native GDExtension loads and two in-process peers connect and
# exchange a packet over a negotiated data channel (host candidates only, no server).
# Run: godot --headless --path . -s res://tests/net/probe_webrtc.gd
# Prints "OK ..." on success (exit 0) or "FAIL: ..." (exit 1).
#
# KNOWN ISSUE (Godot 4.8 + webrtc-native 1.2.2, Windows): once a peer connection has
# been established, normal process exit hangs (extension teardown). The probe therefore
# ends the process itself with OS.kill after printing the result. Game code that quits
# an MP session needs the same fallback (see docs/TOOLCHAIN.md).

func _init() -> void:
	call_deferred("_run")

func _finish(ok: bool) -> void:
	# The result line is already printed. Exit hard, a normal quit() hangs after a connect.
	if ok:
		OS.kill(OS.get_process_id())
	else:
		quit(1)

func _run() -> void:
	var a := WebRTCPeerConnection.new()
	var b := WebRTCPeerConnection.new()
	if a.initialize({}) != OK or b.initialize({}) != OK:
		print("FAIL: initialize (no WebRTC implementation registered)")
		_finish(false)
		return
	var ca := a.create_data_channel("t", {"negotiated": true, "id": 1})
	var cb := b.create_data_channel("t", {"negotiated": true, "id": 1})
	if ca == null or cb == null:
		print("FAIL: create_data_channel")
		_finish(false)
		return
	a.session_description_created.connect(func(t, s):
		a.set_local_description(t, s)
		b.set_remote_description(t, s))
	b.session_description_created.connect(func(t, s):
		b.set_local_description(t, s)
		a.set_remote_description(t, s))
	a.ice_candidate_created.connect(func(m, i, n): b.add_ice_candidate(m, i, n))
	b.ice_candidate_created.connect(func(m, i, n): a.add_ice_candidate(m, i, n))
	a.create_offer()
	var t0 := Time.get_ticks_msec()
	var sent := false
	var got := ""
	while Time.get_ticks_msec() - t0 < 10000:
		a.poll()
		b.poll()
		if not sent and ca.get_ready_state() == WebRTCDataChannel.STATE_OPEN \
				and cb.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
			ca.put_packet("ping".to_utf8_buffer())
			sent = true
		if sent and cb.get_available_packet_count() > 0:
			got = cb.get_packet().get_string_from_utf8()
			break
		OS.delay_msec(5)
	if got == "ping":
		print("OK webrtc loopback in %d ms" % (Time.get_ticks_msec() - t0))
		_finish(true)
	else:
		print("FAIL: no packet (sent=%s, state a=%d b=%d)" % [sent, a.get_connection_state(), b.get_connection_state()])
		_finish(false)
