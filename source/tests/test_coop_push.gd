extends RefCounted

const Push := preload("res://game/net/coop_push.gd")
const Route := preload("res://game/world/coop_route.gd")

func run() -> Array:
	var errors := []
	var daily := {"key": "2028-02-29", "seed": DailySeed.seed_for("2028-02-29")}
	if Push.sanitize("daily", daily) != daily:
		errors.append("Daily host date did not round-trip")
	for key in ["2026-02-29", "2026-04-31", "2026-2-2", "2026-13-01"]:
		if not Push.sanitize("daily", {"key": key, "seed": DailySeed.seed_for(key)}).is_empty():
			errors.append("Invalid daily date accepted")
	if not Push.sanitize("daily", {"key": daily.key, "seed": daily.seed + 1}).is_empty():
		errors.append("Daily accepted a mismatched seed")
	for hall in range(1, 21):
		for branch in 2:
			if Route.room_id(3, hall, branch, "daily", daily) != Route.room_id(daily.seed, hall, branch):
				errors.append("Daily preview ignored the host date")
	var saved := {"seed": 0.0, "rooms": ["switchyard", "garage_deck", "pumphouse"]}
	var data := Push.sanitize("custom", saved)
	if data.is_empty():
		errors.append("Valid editor save was refused")
		return errors
	saved.rooms[0] = "../other"
	if data.rooms[0] != "switchyard" or not Push.sanitize("custom", saved).is_empty():
		errors.append("Editor IDs were not isolated from untrusted input")
	for branch in 2:
		for hall in range(1, 4):
			if Route.room_id(99, hall, branch, "custom", data) != StringName(data.rooms[hall - 1]):
				errors.append("An exit skipped an authored stop")
	var a := Route.room_id(12, 4, 0, "custom", data)
	var b := Route.room_id(12, 4, 1, "custom", data)
	if a == b or a == &"pumphouse" or b == &"pumphouse":
		errors.append("Branching did not resume after the last stop")
	var host := Push.new()
	var peer := Push.new()
	if host.kill(100, 120) != 100 or not peer.accept(1, 1, 100, 120):
		errors.append("First team kill was not worth base points")
	if peer.accept(1, 2, 211, 240) or peer.accept(1, 3, 210, 240):
		errors.append("Forged award changed team score")
	if host.kill(100, 240) != 210 or not peer.accept(1, 2, 210, 240):
		errors.append("Valid kill after rejected snapshots lost its bonus")
	if host.reach(2, 300) != 210 or not peer.accept(2, 2, 210, 300) or peer.label(300) != "x1.7":
		errors.append("Hall bonus was not shared")
	if host.kill(100, 828) != 345 or not peer.accept(2, 3, 345, 828):
		errors.append("Half-drained team multiplier diverged")
	if host.kill(100, 1500) != 445 or not peer.accept(2, 4, 445, 1500):
		errors.append("Idle team chain failed to expire")
	return errors
