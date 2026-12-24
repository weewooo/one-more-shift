extends RefCounted
## Calder Freight, plan data. Metres, map-local, north is -Z. Every zone is one rectangle. Neighbouring zones are always
## 4 m apart: the strip holds both walls, the door passages and the pockets the dead climb in from.

const GAP := 4.0
const DOOR_W := 3.5
const DOOR_H := 3.25
const WINDOW_W := 2.2
const WINDOW_TOP := 3.2
const SILL := 0.9
const LID := 14.0            ## invisible player ceiling over the yards

## id: [name, Rect2(x, z, w, d), wall height, roofed]
const ZONES := {
	&"court": ["Gate Court", Rect2(-10, 31, 22, 24), 7.0, false],
	&"canteen": ["Canteen", Rect2(-31, 31, 17, 24), 4.6, true],
	&"street": ["Tallow Row", Rect2(-55, -11, 20, 66), 9.0, false],
	&"dock": ["Loading Dock", Rect2(16, 19, 39, 36), 8.0, false],
	&"hall": ["Sorting Hall", Rect2(-31, -11, 43, 38), 9.5, true],
	&"cold": ["Cold Store", Rect2(16, -11, 39, 26), 6.8, true],
	&"shed": ["Engine Shed", Rect2(-55, -37, 32, 22), 8.0, true],
	&"rail": ["Rail Yard", Rect2(-19, -55, 45, 40), 8.0, false],
	&"power": ["Power House", Rect2(30, -55, 25, 40), 8.5, true],
	&"boiler": ["Boiler Vault", Rect2(-55, -55, 32, 14), 6.5, true],
}
const START := &"court"

## id: [zone a, zone b, wall of a, coordinate along that wall, cost, blocker, label]
const DOORS := {
	&"court_canteen": [&"court", &"canteen", "W", 40.0, 750, &"debris", "Clear debris to the Canteen"],
	&"court_dock": [&"court", &"dock", "E", 46.0, 750, &"gate", "Open gate to the Loading Dock"],
	&"canteen_street": [&"canteen", &"street", "W", 38.0, 1000, &"debris", "Clear debris to Tallow Row"],
	&"canteen_hall": [&"canteen", &"hall", "N", -20.0, 1000, &"shutter", "Open shutter to the Sorting Hall"],
	&"street_hall": [&"street", &"hall", "E", 8.0, 1000, &"shutter", "Open shutter to the Sorting Hall"],
	&"dock_hall": [&"dock", &"hall", "W", 23.0, 1250, &"shutter", "Open shutter to the Sorting Hall"],
	&"dock_cold": [&"dock", &"cold", "N", 36.0, 1000, &"debris", "Clear debris to the Cold Store"],
	&"street_shed": [&"street", &"shed", "N", -45.0, 1250, &"gate", "Open gate to the Engine Shed"],
	&"hall_rail": [&"hall", &"rail", "N", -8.0, 1500, &"gate", "Open gate to the Rail Yard"],
	&"cold_power": [&"cold", &"power", "N", 44.0, 1500, &"shutter", "Open shutter to the Power House"],
	&"rail_power": [&"rail", &"power", "E", -32.0, 1250, &"debris", "Clear debris to the Power House"],
	&"shed_rail": [&"shed", &"rail", "E", -26.0, 1250, &"debris", "Clear debris to the Rail Yard"],
	&"shed_boiler": [&"shed", &"boiler", "N", -32.0, 2000, &"shutter", "Open shutter to the Boiler Vault"],
	&"rail_boiler": [&"rail", &"boiler", "W", -48.0, 2000, &"gate", "Open gate to the Boiler Vault"],
}

## [zone, wall, coordinate, floor height]
const WINDOWS := [
	[&"court", "S", -6.0, 0.0], [&"court", "S", 8.0, 0.0], [&"court", "E", 36.0, 0.0], [&"court", "W", 50.0, 0.0],
	[&"canteen", "N", -27.0, 0.0], [&"canteen", "W", 50.0, 0.0], [&"canteen", "S", -26.0, 0.0], [&"canteen", "S", -18.0, 0.0],
	[&"street", "W", 46.0, 0.0], [&"street", "W", 20.0, 0.0], [&"street", "W", -4.0, 0.0], [&"street", "E", 24.0, 0.0], [&"street", "S", -45.0, 0.0],
	[&"dock", "S", 24.0, 0.0], [&"dock", "S", 41.0, 0.0], [&"dock", "E", 30.0, 1.25], [&"dock", "E", 44.0, 1.25], [&"dock", "W", 31.5, 0.0],
	[&"hall", "N", -22.0, 0.0], [&"hall", "N", 4.0, 0.0], [&"hall", "S", -10.0, 0.0], [&"hall", "S", 5.0, 0.0], [&"hall", "W", 18.0, 0.0], [&"hall", "E", 8.0, 0.0],
	[&"cold", "N", 24.0, 0.0], [&"cold", "S", 22.0, 0.0], [&"cold", "W", -4.0, 0.0], [&"cold", "E", 10.0, 0.0], [&"cold", "E", -5.0, 0.0],
	[&"shed", "W", -20.0, 0.0], [&"shed", "W", -32.0, 0.0], [&"shed", "S", -30.0, 0.0], [&"shed", "N", -46.0, 0.0],
	[&"rail", "N", -10.0, 0.0], [&"rail", "N", 8.0, 0.0], [&"rail", "W", -37.0, 0.0], [&"rail", "E", -20.0, 0.0], [&"rail", "E", -47.0, 0.0], [&"rail", "S", 14.0, 0.0],
	[&"power", "S", 35.0, 0.0], [&"power", "W", -42.0, 0.0], [&"power", "E", -22.0, 0.0], [&"power", "E", -40.0, 0.0],
	[&"boiler", "N", -30.0, 0.0], [&"boiler", "W", -48.0, 0.0], [&"boiler", "S", -39.0, 0.0],
]

const SPAWNS := [Vector3(-2.5, 0, 42), Vector3(0, 0, 44), Vector3(2.5, 0, 42), Vector3(5, 0, 44)]
const RISERS := [
	[&"court", Vector3(-5, 0, 35.5)], [&"court", Vector3(4, 0, 50)],
	[&"street", Vector3(-51, 0, 33)], [&"street", Vector3(-39, 0, 14)], [&"street", Vector3(-51, 0, 6)], [&"street", Vector3(-39, 0, 47)], [&"street", Vector3(-41, 0, -6)],
	[&"dock", Vector3(20.5, 0, 41)], [&"dock", Vector3(33, 0, 50.5)], [&"dock", Vector3(30, 0, 24)], [&"dock", Vector3(40, 0, 43.4)],
	[&"rail", Vector3(-2, 0, -21)], [&"rail", Vector3(20, 0, -26)], [&"rail", Vector3(-14, 0, -32)], [&"rail", Vector3(-8, 0, -48)], [&"rail", Vector3(9, 0, -49)],
]
## [zone, wall, coordinate, floor height, tier]
const WALLBUYS := [
	[&"court", "N", -4.0, 0.0, 0], [&"court", "E", 40.5, 0.0, 0],
	[&"canteen", "E", 51.0, 0.0, 1], [&"street", "E", 30.5, 0.0, 1], [&"dock", "W", 27.3, 0.0, 1],
	[&"hall", "S", -3.0, 0.0, 2], [&"cold", "S", 46.0, 0.0, 2], [&"shed", "E", -20.0, 0.0, 2],
	[&"rail", "N", -1.0, 0.0, 3], [&"power", "E", -31.0, 0.0, 3],
	[&"canteen", "W", 34.0, 0.0, 1], [&"hall", "E", 16.5, 0.0, 2],     # grenades, last of their tier (survival_rules.gd, WALL_TIERS)
]
## [zone, wall, coordinate, floor height]
const PERKS := [
	[&"canteen", "E", 45.5, 0.0], [&"street", "W", 33.0, 0.0], [&"hall", "N", -15.0, 4.0],
	[&"cold", "N", 34.0, 0.0], [&"shed", "W", -26.0, 0.0], [&"power", "S", 51.0, 0.0],
]
const BOXES := [
	[&"dock", "N", 26.0, 0.0], [&"street", "E", -4.0, 0.0], [&"hall", "S", -27.5, 0.0],
	[&"cold", "E", 2.5, 0.0], [&"rail", "S", 3.0, 0.0], [&"power", "W", -23.0, 0.0],
]
const POWER := [&"power", "N", 42.5, 1.25]
const UPGRADE := [&"boiler", "N", -43.0, 1.0]
## The only traps of the map: bought at a switch with a price, at most one per zone, the switch within a few steps of its trap.
## id: [zone, kind, area centre (floor), area size, switch wall, coordinate, floor height] or [.., foot of a switch post, yaw of its front]
const TRAPS := {
	&"dock_fire": [&"dock", &"fire", Vector3(22, 0, 34), Vector3(6, 3, 4), "W", 37.5, 0.0],
	&"hall_arc": [&"hall", &"arc", Vector3(-9.75, 0, 8), Vector3(2.5, 3, 5.5), Vector3(-7.9, 0, 10.8), 0.0],
	&"shed_press": [&"shed", &"press", Vector3(-39, 0, -19), Vector3(5, 3, 5), "S", -36.0, 0.0],
	&"power_arc": [&"power", &"arc", Vector3(35, 0, -27), Vector3(6, 3, 3), "W", -27.5, 0.0],
	&"rail_fire": [&"rail", &"fire", Vector3(-9.5, 0, -40), Vector3(5, 3, 5), Vector3(-12.7, 0, -43.3), PI],
}

## Where the switch of a trap hangs and the yaw of its front.
static func trap_switch(id: StringName) -> Dictionary:
	var t: Array = TRAPS[id]
	if t[4] is Vector3:
		return {"pos": (t[4] as Vector3) + Basis(Vector3.UP, t[5]) * Vector3(0, 0, 0.14), "yaw": t[5]}
	return {"pos": on_wall(t[0], t[4], t[5], t[6], 0.04), "yaw": wall_yaw(t[4])}

static func rect(zone: StringName) -> Rect2:
	return ZONES[zone][1]

## Point on the inner face of a wall. s = coordinate along the wall, y = height, d = distance into the room.
static func on_wall(zone: StringName, side: String, s: float, y: float, d: float) -> Vector3:
	var r := rect(zone)
	match side:
		"N": return Vector3(s, y, r.position.y + d)
		"S": return Vector3(s, y, r.end.y - d)
		"W": return Vector3(r.position.x + d, y, s)
	return Vector3(r.end.x - d, y, s)

static func inward(side: String) -> Vector3:
	return {"N": Vector3.BACK, "S": Vector3.FORWARD, "W": Vector3.RIGHT, "E": Vector3.LEFT}[side]

## Local +Z looks into the room.
static func wall_yaw(side: String) -> float:
	return {"N": 0.0, "S": PI, "W": PI * 0.5, "E": -PI * 0.5}[side]

static func opposite(side: String) -> String:
	return {"N": "S", "S": "N", "W": "E", "E": "W"}[side]

static func door_pos(id: StringName) -> Vector3:
	var d: Array = DOORS[id]
	return on_wall(d[0], d[2], d[3], 0.0, -GAP * 0.5)
