extends "res://game/net/duel.gd"
## Both clients receive their own score at index 1. The first client owns
## the south spawn, so mirror only the local round-reset transform.
func _spawn() -> void:
	if net.net_id == 1:
		players[0] = players[1]
		players[1] = null
	super()
	if net.net_id == 1:
		players[1] = players[0]
		players[0] = null
