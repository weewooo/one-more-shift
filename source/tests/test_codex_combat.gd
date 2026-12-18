extends RefCounted

func run() -> Array:
	var failures := []
	for kicked in [false, true]:
		var tags := ["environment:electric"]
		if kicked:
			tags.append("kick")
		var electric := []
		for award in SkillshotScorer.new().score({"tags": tags}, 0.0):
			if award.id in [&"live_wire", &"short_circuit"]:
				electric.append(award.id)
		if electric != [ &"live_wire" if kicked else &"short_circuit" ]:
			failures.append("Wrong electric awards for %s: %s" % [tags, electric])

	var pump := load("res://game/data/weapons/pump.tres") as WeaponDef
	var rifleman := load("res://game/data/enemies/rifleman.tres") as EnemyConfig
	# Centred hip shot against the rifleman's 115 mm head radius.
	for distance in [7.9, 15.0]:
		var damage := 0.0
		for i in pump.pellets:
			var radius := pump.pellet_polar(i, 0.0).y
			if distance * tan(deg_to_rad(pump.spread_hip) * radius) <= 0.115:
				damage += pump.damage_at(WeaponDef.Zone.HEAD, distance)
		if (damage >= rifleman.max_health) != (distance < 8.0):
			failures.append("Unexpected centred pump head damage at %s m: %s" % [distance, damage])
	return failures
