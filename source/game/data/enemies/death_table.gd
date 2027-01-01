extends RefCounted
## How a body answers a shot: one row per weapon class. Read by game/enemies/death_blow.gd for zombie deaths and by InfectedAnim for the
## flinches of living zombies. Speeds in m/s, times in s, all in the enemy's own time.
##   push    speed of the whole body along the shot
##   lift    speed upwards, takes the feet off the floor
##   hit     extra speed of the struck bone, the part you see being hit
##   whip    rad/s of the trunk around the point of impact (folds, snaps back or spins)
##   twitch  rad/s of random jerks in arms and head while the muscles still work
##   hold    seconds until the muscles have let go, short = drops like a sack
##   near, far   full effect up to `near` metres, `least` of it from `far` on
##   flinch  strength of the reaction of a living zombie, 0..1.6
##   front   keyed moves for a hit in the chest from the front, one is drawn. Other parts and directions have their own moves.
const ROWS := {
	&"pistol":  {"push": 1.3, "lift": 0.0, "hit": 6.0, "whip": 5.0, "twitch": 6.0, "hold": 0.50, "near": 12.0, "far": 40.0, "least": 0.7, "flinch": 0.55,
			"front": [&"death_crumple", &"death_knees"]},
	&"smg":     {"push": 0.8, "lift": 0.0, "hit": 4.0, "whip": 2.5, "twitch": 13.0, "hold": 0.95, "near": 8.0, "far": 30.0, "least": 0.6, "flinch": 0.45,
			"front": [&"death_many"]},
	&"rifle":   {"push": 2.4, "lift": 0.0, "hit": 7.0, "whip": 6.5, "twitch": 5.0, "hold": 0.38, "near": 20.0, "far": 60.0, "least": 0.7, "flinch": 0.7,
			"front": [&"death_back", &"death_spin"]},
	&"lmg":     {"push": 3.4, "lift": 0.5, "hit": 7.0, "whip": 7.0, "twitch": 9.0, "hold": 0.40, "near": 20.0, "far": 60.0, "least": 0.7, "flinch": 0.9,
			"front": [&"death_back", &"death_many"]},
	&"sniper":  {"push": 3.0, "lift": 0.3, "hit": 14.0, "whip": 12.0, "twitch": 0.0, "hold": 0.14, "near": 60.0, "far": 120.0, "least": 0.9, "flinch": 1.3,
			"front": [&"death_back"]},
	&"shotgun": {"push": 6.8, "lift": 2.1, "hit": 4.5, "whip": 4.5, "twitch": 0.0, "hold": 0.24, "near": 3.5, "far": 12.0, "least": 0.2, "flinch": 1.5,
			"front": [&"death_gut"]},
	&"blast":   {"push": 6.0, "lift": 3.4, "hit": 3.0, "whip": 7.0, "twitch": 0.0, "hold": 0.10, "near": 2.0, "far": 6.0, "least": 0.35, "flinch": 1.6,
			"front": [&"death_back"]},
	&"shock":   {"push": 0.3, "lift": 0.3, "hit": 0.0, "whip": 0.0, "twitch": 22.0, "hold": 1.0, "near": 20.0, "far": 40.0, "least": 1.0, "flinch": 1.0,
			"front": [&"death_many"]},
	&"blunt":   {"push": 3.2, "lift": 0.8, "hit": 3.0, "whip": 3.0, "twitch": 0.0, "hold": 0.30, "near": 3.0, "far": 6.0, "least": 0.6, "flinch": 1.1,
			"front": [&"death_back", &"death_gut"]},
}
const GUNS := {&"pistol": &"pistol", &"smg": &"smg", &"ar": &"rifle", &"carbine": &"rifle", &"lmg": &"lmg", &"revolver": &"sniper", &"dmr": &"sniper",
	&"sniper": &"sniper", &"pump": &"shotgun", &"kiln_scatter": &"shotgun", &"kiln_arc": &"shock"}
## What the struck part changes: factors on push, lift, hit, whip and hold.
const PARTS := {
	&"head":  {"push": 0.55, "lift": 0.5, "hit": 1.25, "whip": 0.9, "hold": 0.35},
	&"torso": {"push": 1.0, "lift": 1.0, "hit": 1.0, "whip": 1.0, "hold": 1.0},
	&"hips":  {"push": 0.8, "lift": 0.6, "hit": 1.0, "whip": 1.6, "hold": 1.0},      # belly: folds over the hole
	&"arm":   {"push": 0.7, "lift": 0.4, "hit": 1.4, "whip": 1.5, "hold": 1.1},      # turns around its own axis
	&"legs":  {"push": 0.3, "lift": 0.1, "hit": 1.5, "whip": 0.7, "hold": 0.8},      # the leg goes, the body drops where it was
}
## Zombies are lighter on the trigger of physics than people: their own, weaker values.
const ZOMBIE := 0.85
## From this speed on a body goes down with its own momentum, `trip` = rad/s forward per m/s.
const RUNS_FROM := 2.6
const TRIP := 0.95

static func class_of(info: Dictionary) -> StringName:
	var gun := info.get("weapon") as WeaponDef
	if gun != null and info.get("kiln_secondary", false) and gun.id == &"kiln_scatter":
		return &"pistol"          # burned to death: he just goes down, nothing pushes him
	if gun != null:
		return GUNS.get(gun.id, &"shotgun" if gun.pellets > 1 else &"rifle")
	match WoundModel.kind_of(info):
		&"blast": return &"blast"
		&"shock": return &"shock"
	return &"blunt"

static func part_of(region: StringName) -> StringName:
	return &"arm" if region == &"l_arm" or region == &"r_arm" else (region if PARTS.has(region) else &"torso")

## The row for one hit, already scaled by distance, struck part and kind of enemy.
static func answer(kind: StringName, region: StringName, distance: float, zombie := true) -> Dictionary:
	var row: Dictionary = ROWS.get(kind, ROWS[&"rifle"])
	var part: Dictionary = PARTS[part_of(region)]
	var reach := lerpf(1.0, row.least, smoothstep(row.near, row.far, distance))
	var scale := reach * (ZOMBIE if zombie else 1.0)
	return {"kind": kind, "reach": reach, "push": row.push * part.push * scale, "lift": row.lift * part.lift * scale * reach, "hit": row.hit * part.hit * scale,
		"whip": row.whip * part.whip * scale, "twitch": row.twitch, "hold": row.hold * part.hold, "flinch": row.flinch * reach, "front": row.front}
