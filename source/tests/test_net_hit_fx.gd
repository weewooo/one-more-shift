extends RefCounted

const Hits := preload("res://game/net/net_hit_fx.gd")

func run() -> Array:
	var failures := []
	for mine in 2:
		if Hits.recipient(mine, mine, false, false) != &"player" or Hits.recipient(mine, 1-mine, false, false) != &"self":
			failures.append("duel recipient on peer %d" % mine)
		for shooter in 2:
			if Hits.recipient(mine, shooter, true, false) != &"guard":
				failures.append("guard hit redirected to player")
		if Hits.recipient(mine, mine, true, true) != &"self" or Hits.recipient(mine, 1-mine, true, true) != &"player":
			failures.append("guard shot victim on peer %d" % mine)
	if Hits.eligible(&"self", true, true, 1.0) or Hits.eligible(&"guard", true, false, 1.0) or Hits.eligible(&"player", false, true, 1.0):
		failures.append("self or hidden body emitted world blood")
	if Hits.eligible(&"guard", true, true, 0.0) or not Hits.eligible(&"player", true, true, 1.0):
		failures.append("local gore level ignored")
	if Hits.pulse(true, true) != 0.0 or Hits.pulse(false, true) != 0.0 or Hits.pulse(true, false) <= Hits.pulse(false, false):
		failures.append("flash reduction or lethal cue")
	var parts := {"Head": &"head", "LeftForeArm": &"arm", "RightUpLeg": &"leg", "Spine2": &"body"}
	for bone in parts:
		if Hits.region(bone) != parts[bone]:
			failures.append("wrong rendered region " + str(bone))
	var fx := Hits.new()
	var event := Vector3i(100, 1, 45)
	if not fx.admit(0, event, false, 0) or fx.admit(0, event, false, 1) or not fx.admit(1, event, false, 1):
		failures.append("duplicate hit or peer alias")
	if fx.admit(0, event, false, 2):
		failures.append("other actor reset duplicate guard")
	for i in range(2, Hits.BURSTS):
		if not fx.admit(0, Vector3i(i, 1, 1), false, 2):
			failures.append("early throttling")
	if fx.admit(0, Vector3i(20, 1, 1), false, 999):
		failures.append("burst budget overflow")
	for i in Hits.FINISHERS:
		if not fx.admit(0, Vector3i(30+i, 1, 1), true, 999):
			failures.append("no reserved finisher slot")
	if fx.admit(0, Vector3i(40, 1, 1), true, 999) or not fx.admit(0, Vector3i(41, 1, 1), false, 1002):
		failures.append("finisher cap or burst window expiry")
	return failures
