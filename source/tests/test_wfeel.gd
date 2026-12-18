extends RefCounted

func run() -> Array:
	var failures := []
	for id in ["revolver", "pump", "smg", "ar", "sniper"]:
		var definition := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
		var feel := definition.feel
		var hip := RecoilSnap.new(feel)
		var aim := RecoilSnap.new(feel)
		for n in 30:
			hip.fire(1.0)
			aim.fire(feel.snap_ads)
			hip.step(feel.snap_rise)
			aim.step(feel.snap_rise)
			if n == 0 and (not is_equal_approx(hip.pos.z, feel.snap_back) or not aim.pos.is_equal_approx(hip.pos * feel.snap_ads)):
				failures.append("%s incorrect hip or ADS impulse" % id)
			if hip.pos.z > feel.snap_back * feel.snap_stack + 0.00001:
				failures.append("%s unbounded recoil" % id)
			hip.step(definition.fire_interval - feel.snap_rise)
			aim.step(definition.fire_interval - feel.snap_rise)
		hip.step(1.0)
		if not hip.settled() or hip.pos != Vector3.ZERO or hip.rot != Vector3.ZERO:
			failures.append("%s recoil did not settle" % id)
	return failures
