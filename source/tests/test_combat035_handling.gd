extends RefCounted

const PISTOL := preload("res://game/data/weapons/pistol.tres")
const LEGS := preload("res://game/data/default_fp_legs.tres")
const Gore := preload("res://game/fx/gore_parts.gd")
const GoreChunks := preload("res://game/fx/gore/gore_chunks.gd")
const Roller := preload("res://game/world/hazards/scrap_roller.gd")

func run() -> Array:
	var failures: Array = []
	if PISTOL.recoil_for(0, false).x < 2.0 or PISTOL.recoil_for(0, true).x < 1.25:
		failures.append("P9 hip and aimed shots need a visible ballistic impulse")
	for rate in [30, 60, 120]:
		var snap := RecoilSnap.new(PISTOL.feel)
		snap.fire(1.0)
		var peak := 0.0
		for i in rate:
			snap.step(1.0 / rate)
			peak = maxf(peak, snap.rot.x)
		if peak < 5.0 or not snap.settled():
			failures.append("P9 snap failed to peak or settle at %d Hz" % rate)
	var main: Vector3 = LEGS.slide_main
	var off: Vector3 = LEGS.slide_off
	if main.x >= 0.0 or off.x <= 0.0 or absf(main.x / main.z + off.x / off.z) > 0.01:
		failures.append("Slide boots do not straddle the screen centre")
	var launch := Kick.guided_velocity(Vector3(0.1, 0, -7), Vector3.FORWARD, 19.0, 9.8)
	if absf(launch.length() - 19.0) > 0.001 or launch.y <= 0.0:
		failures.append("Guided kick dropped launch speed or gravity compensation")
	for point in [Vector3.BACK, Vector3(4, 0, -6), Vector3.ZERO]:
		if not Kick.guided_velocity(point, Vector3.FORWARD, 19.0, 9.8).is_zero_approx():
			failures.append("Guided kick deflected toward an unintended machine")
	var roller := Roller.new()
	if roller.throw_label() != "SHRED":
		failures.append("Mill is not distinguished from press")
	roller.free()
	var ribs := GoreChunks.shape_mesh(GoreChunks.RIB)
	if ribs != GoreChunks.shape_mesh(GoreChunks.RIB) or ribs.get_surface_count() != 1 or ribs.get_aabb().size.x < 0.10:
		failures.append("Chest detail lost its shared surface or geometry")
	return failures
