extends RefCounted
## Falls after a deadly shot in the head (head_falls.gd): enough different ones for every moment, never one of the last two again, the same for both players.
const Falls := preload("res://game/enemies/head_falls.gd")
const TIMES := [Falls.STAND, Falls.WALK, Falls.RUN, Falls.LOW, Falls.WALL]
const SIDES := [Falls.FRONT, Falls.SIDE, Falls.BACK]

func run() -> Array:
	var fails: Array[String] = []
	var all := {}
	for when: int in TIMES:
		for from: int in SIDES:
			for gun: int in [Falls.LIGHT, Falls.STRONG]:
				var can := Falls.LIST.keys().filter(func(k: StringName) -> bool: return Falls.fits(k, when, from, gun))
				if can.size() < 3:
					fails.append("only %d falls for %d %d %d: %s" % [can.size(), when, from, gun, can])
				var seen := {}
				var last: Array[StringName] = []
				for luck in 200:
					var kind := Falls.pick(luck * 7919, when, from, gun, 1)
					if last.has(kind) or not can.has(kind):
						fails.append("%s again or impossible after %s" % [kind, last])
						break
					last.append(kind)
					if last.size() > 2:
						last.pop_front()
					seen[kind] = true
				all.merge(seen)
				if gun == Falls.LIGHT and seen.size() < can.size():
					fails.append("drawn %d of %d" % [seen.size(), can.size()])
				Falls._last.clear()
	if all.size() < 5 or all.size() != Falls.LIST.size():
		fails.append("%d of %d falls are ever drawn" % [all.size(), Falls.LIST.size()])
	# Host and guest: same order of deaths, same seeds.
	var rows := []
	for pc in 2:
		Falls._last.clear()
		var row := []
		for i in 40:
			row.append(Falls.pick(i * 31 + 5, TIMES[i % 5], SIDES[i % 3], Falls.LIGHT, 10 + pc))
		rows.append(row)
	if rows[0] != rows[1]:
		fails.append("two PCs draw different falls")
	if Falls.stance(4.0, 1.0) != Falls.RUN or Falls.stance(0.0, 0.6) != Falls.LOW or Falls.stance(1.5, 1.0) != Falls.WALK or Falls.stance(0.0, 1.0) != Falls.STAND:
		fails.append("stance")
	if Falls.side_of(Vector3.BACK, Vector3.FORWARD) != Falls.FRONT or Falls.side_of(Vector3.FORWARD, Vector3.FORWARD) != Falls.BACK or Falls.side_of(Vector3.LEFT, Vector3.FORWARD) != Falls.SIDE:
		fails.append("side")
	Falls._last.clear()
	return fails
