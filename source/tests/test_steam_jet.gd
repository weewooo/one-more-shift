extends RefCounted

const Jet := preload("res://game/world/hazards/steam_jet.gd")

class Probe extends Jet:
	var blasts := 0
	var last_tags: Array = []

	func _blast() -> void:
		blasts += 1
		last_tags = _tags.duplicate()

func run() -> Array:
	var failures := []
	ChunkMats.warm()
	var axis := Vector3.RIGHT
	var near := Jet.impulse(axis * 2.0, axis)
	var far := Jet.impulse(axis * 7.0, axis)
	if near.x <= far.x or far.x <= 0.0 or near.y <= 0.0 or near.z != 0.0:
		failures.append("Steam must lift and push downrange with falloff")
	for miss in [-axis, axis * (Jet.REACH + 0.01), axis * 2.0 + Vector3.BACK, axis + Vector3.UP * 2]:
		if not Jet.impulse(miss, axis).is_zero_approx():
			failures.append("Steam leaked outside the cone at %s" % miss)
	var valve := Probe.new()
	valve._ready()
	var shot := {"player_shot": true, "tags": ["airborne"]}
	if valve.apply_hit(10) or valve.apply_hit(0, shot) or not valve.apply_hit(10, shot):
		failures.append("A positive player shot must be required")
	if valve.apply_hit(10, shot):
		failures.append("Additional pellets retriggered the same pulse")
	valve._physics_process(0.1)
	if valve.blasts != 1 or valve.last_tags != ["airborne", "valve_shot", "steam_jet"]:
		failures.append("Steam must preserve the shot's tags and add the valve chain")
	valve._physics_process(Jet.RECHARGE - 0.11)
	if valve.apply_hit(1, shot):
		failures.append("Pressure restored too early")
	valve._physics_process(0.02)
	if not valve.apply_hit(1, shot):
		failures.append("Recharged valve failed to reopen")
	valve._physics_process(0.1)
	if valve.blasts != 2:
		failures.append("Expected one impulse per accepted shot")
	valve.free()
	for id in ["pumphouse", "pumping_station"]:
		var room := (load("res://game/world/chunks/%s.tscn" % id) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		var specs := room._dyn_specs.duplicate()
		room._dyn_specs = specs.filter(func(spec: Dictionary) -> bool: return spec.kind == &"steam_jet")
		room.build_dynamic()
		var placed := room._dyn.get_node_or_null("SteamJet") as Jet
		if placed == null or room._dyn_specs.size() != 1:
			failures.append("Missing pressure valve in " + id)
		else:
			var start := placed.position + placed.basis.z * Jet.OUTLET
			var goal := Vector3(7.7, 5.2, -16) if id == "pumphouse" else Vector3(14.82, 1, -21)
			if Jet.impulse(goal - start, placed.basis.z).is_zero_approx():
				failures.append("Steam points away from the gallery or cabinet in " + id)
			for i in 20:
				if room._solid_at(start.lerp(goal, i / 20.0)):
					failures.append("Steam blocked by a wall in " + id)
					break
		room._dyn_specs = specs.filter(func(spec: Dictionary) -> bool: return spec.kind == &"light")
		room.build_dynamic()
		if room._dyn.has_node("SteamJet"):
			failures.append("Co-op lighting-only build retained the offline valve in " + id)
		room.free()
	return failures
