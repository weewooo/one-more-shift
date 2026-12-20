extends NetSession
## A waiting player can spend longer than the ordinary HELLO timeout in
## matchmaking. Only authenticated server heartbeats extend that timeout.
func _check_timeouts(now: float) -> void:
	if not is_host and state in [State.CONNECTING, State.SYNCING]:
		var reason := str(transport.get("failure"))
		if reason != "":
			refuse_reason = reason
			refused.emit(Wire.Refuse.BAD_HELLO, reason)
			close("refused")
			return
		if state == State.SYNCING and peers.has(1):
			_t_hello_sent = maxf(_t_hello_sent, (peers[1] as PeerInfo).t_rx)
	super(now)
