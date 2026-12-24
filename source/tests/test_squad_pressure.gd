extends RefCounted

func run() -> Array:
	var f := []
	for i in SquadBoard.MAX_DECISIONS:
		if not SquadBoard.navigation_slot(401, true):
			f.append("Tactical allowance ran out early")
	if SquadBoard.navigation_slot(401, true):
		f.append("Too many tactical evaluations on one frame")
	for i in SquadBoard.MAX_GOALS:
		if not SquadBoard.navigation_slot(401, false):
			f.append("Cover shortlist exhausted steering allowance")
	if SquadBoard.navigation_slot(401, false):
		f.append("Too many goal changes on one frame")
	if not SquadBoard.navigation_slot(402, true) or not SquadBoard.navigation_slot(402, false):
		f.append("Deferred actors cannot resume on the next frame")

	if not SquadBoard.reserve_knife(11, 51, 101, 6):
		f.append("First attacker lost an empty lane")
	if SquadBoard.reserve_knife(12, 51, 101, 6) or not SquadBoard.reserve_knife(12, 52, 101, 6):
		f.append("Concurrent windups should be exclusive per target")
	if not SquadBoard.reserve_knife(11, 51, 106, 4) or SquadBoard.reserve_knife(13, 51, 109, 4):
		f.append("Slow windup lost its lane")
	SquadBoard.release_knife(11)
	if not SquadBoard.reserve_knife(13, 51, 109, 4) or not SquadBoard.reserve_knife(14, 51, 113, 4):
		f.append("Stagger or expiry failed to open the lane")
	for id in [11, 12, 13, 14]:
		SquadBoard.release_knife(id)

	return f
