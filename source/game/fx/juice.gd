extends RefCounted
## The small answers to what the player does (JCE-1, designed with Astra): every value in this one place. Law: a kill feels better
## than a hit, a headshot better than a kill, rare things strongest, frequent things small. Nothing here moves the aim: the view only
## rolls, by one degree at most. Everything follows "motion strength", "reduce flashes" and the vibration setting.
## Sizes are pixels at 1080 lines, times are seconds, levels dB against the peak of the own shot.

const POINTS: Array[StringName] = [&"kill", &"multi", &"chain", &"hall", &"near", &"pickup", &"body", &"death", &"record", &"menu", &"rumble", &"stop"]

static var off := _switched_off()

static func _switched_off() -> Dictionary:
	return {}

static func on(point: StringName) -> bool:
	return not off.has(point)

# --- 1 kills: the cross that replaces the hit marker ---------------------------------------------------------------------
## arm from -> to over `snap`, stays until `hold`, gone at `end`. tips: small amber points outside a head kill. wedges: a kill without a bullet.
const KILL := {
	&"body": {"arm": Vector2(13, 10), "snap": 0.065, "hold": 0.18, "end": 0.36, "pitch": 1.0, "db": 0.0, "low": 0.0},
	&"head": {"arm": Vector2(15, 11), "snap": 0.065, "hold": 0.23, "end": 0.44, "pitch": 1.08, "db": 1.0, "low": 2.0, "tips": true},
	&"own": {"arm": Vector2(13, 10), "snap": 0.065, "hold": 0.18, "end": 0.36, "pitch": 0.94, "db": 0.0, "low": 3.0, "wedges": true},
}
const KILL_GAP := 6.0            ## px from the crosshair to the arms
const TIPS := Vector2(23, 17)    ## px radius, from -> to
const TIPS_TIME := 0.085
const WEDGES := Vector2(70, 24)
const WEDGES_IN := 0.105
const WEDGES_OUT := 0.26
const SAME := 0.05               ## s: kills that close together share one mark and one sound, the stronger wins
const RANK := {&"body": 0, &"own": 1, &"head": 2}
## Own kill without a bullet: what the last push or blast came from.
const OWN_SOURCES := ["kick", "slide_kick", "lash", "sling"]
const OWN_TAGS := ["kick", "slide_kick", "lash", "sling", "player_grenade", "barrel_kick", "prop_impact"]

# --- 2 kills in a row ----------------------------------------------------------------------------------------------------
const MULTI_WINDOW := 2.0
const MULTI_HORDE := 3           ## Zombie: two at once are nothing there
const MULTI_AT := 0.115          ## s after the kill: when the body that stood still falls on
const MULTI := {                 ## text size, px it slides in, time, pitch, dB
	2: {"text": "DOUBLE", "size": 24, "slide": 12.0, "time": 0.08, "pitch": 1.0, "db": 0.0},
	3: {"text": "TRIPLE", "size": 27, "slide": 16.0, "time": 0.085, "pitch": 1.12, "db": 2.0},
	4: {"text": "%d KILLS", "size": 30, "slide": 20.0, "time": 0.095, "pitch": 1.22, "db": 3.0},
}
const MULTI_HOLD := 0.65
const MULTI_END := 0.85

# --- 3 multiplier --------------------------------------------------------------------------------------------------------
const GAIN_POP := 0.22           ## share the figures grow
const GAIN_UP := 0.045
const GAIN_DOWN := 0.145
const WARN_LEFT := 0.75          ## s of rest in which the last segment turns red
const LOST_TIME := 0.135
const LOST_DROP := 5.0

# --- 4 halls -------------------------------------------------------------------------------------------------------------
const CLEAR_AT := 0.19            ## the bell waits until the body falls on
const CLEAR_HOLD := 0.95
const CLEAR_END := 1.2
const ENTER_SLIDE := 10.0
const ENTER_TIME := 0.13
const PLATE_SLIDE := 16.0        ## sector, elite, hunters
const PLATE_TIME := 0.16

# --- 5 a bullet passes ---------------------------------------------------------------------------------------------------
const NEAR_SIDE := 1.6           ## m beside the head
const NEAR_PAD := 0.55           ## m: closer than this it is also felt

# --- 6 pickups -----------------------------------------------------------------------------------------------------------
const TAKE_RISE := 8.0
const TAKE_TIME := 0.12
const TAKE_TINT := 0.24          ## s the new reserve stays amber
const HEAL_FROM := 5.0           ## health points in one step that count as a medkit
const HEAL_HOLD := 0.55
const HEAL_END := 0.8

# --- 7 body: degrees of roll, up, back ------------------------------------------------------------------------------------
const LAND := Vector3(0.35, 0.045, 0.155)
const LAND_FROM := 3.0           ## m/s of fall
const LAND_FULL := 8.0
const MANTLE := Vector3(0.55, 0.07, 0.21)
const SLIDE_END := Vector3(0.3, 0.045, 0.13)
const LEAN_MOST := 1.0

# --- 11 stop moments (owner, 2026-12-29: "kill stop wenn man stirbt") --------------------------------------------------------
## Only what was hit stands still: its body, blood and sparks. Never the view, the feet or the gun of the player. In rising order.
## time = still of the body, fx = still of blood and sparks (they fly for STOP_FX_AT first), around = pace of the bodies near it for `slow` s.
const STOP := {
	&"heavy": {"time": 0.05, "fx": 0.024},
	&"head": {"time": 0.07, "fx": 0.038},
	&"own": {"time": 0.1, "fx": 0.05},
	&"multi": {"time": 0.1, "fx": 0.05},
	&"last": {"time": 0.18, "fx": 0.075, "around": 0.35, "radius": 4.0, "slow": 0.22},
	&"boss": {"time": 0.18, "fx": 0.09, "around": 0.25, "radius": 7.0, "slow": 0.3},
}
const STOP_FX_AT := 0.016
const STOP_AIR := 0.07           ## a body in the air does not hang longer than this
const STOP_FALL_AT := 0.08        ## s a shot zombie falls before it hangs ...
const STOP_FALL := 0.35            ## ... at this pace, never quite still
const STOP_FALL_AFTER := 0.6     ## the last one of a hall falls on at this pace at least
const STOP_GAP := 0.35           ## s between two of them. A stronger one, "last" and "boss" always come
const STOP_GAP_AUTO := 0.55      ## under automatic fire
const STOP_NEAR := 3.0           ## m around the body in which blood and sparks stop
## The own death: steel, silence, then the fall. still = the picture stands, fall = until the floor, foes = pace of the enemies (alone only).
const DIE := {&"solo": {"still": 0.16, "fall": 0.9, "foes": 0.18}, &"duel": {"still": 0.1, "fall": 0.45, "foes": 1.0},
	&"team": {"still": 0.16, "fall": 0.9, "foes": 1.0}}
const DIE_GREY := 0.65           ## share of the colour that is gone in the still, all of it after DIE_COLOUR s of the fall
const DIE_COLOUR := 0.42
const DIE_CONTRAST := 0.25
const DIE_DARK := 0.215          ## 0.35 stops darker
const DIE_EDGE := 0.45           ## the border of the picture
const DIE_MELT := 0.09           ## s in which the marks go
const DIE_MARK := Vector2(116, 88)       ## px of the four corners around the one who did it, they close within DIE_MARK_IN
const DIE_MARK_IN := 0.055
const DIE_HUSH := 0.4            ## s of the fall after which the world falls silent for good
const DIE_BLACK := 0.55          ## s of the fall after which the black comes, within DIE_BLACK_IN
const DIE_BLACK_IN := 0.4
const DIE_RESULT := 0.35         ## s on the floor until the result page
const SCARE_HEALTH := 10.0       ## saved with less than this
const SCARE_AGAIN := 25.0        ## and only again after having had more than this
## Colour goes and comes back, the picture never stands: the player is still in control. Share of colour, s until it is back, dB.
const SCARE := {&"near_death": [0.3, 0.28, -10.0], &"down": [0.45, 0.5, -5.0], &"friend_down": [0.15, 0.25, -11.0]}
const SCARE_GAP := 4.0

static var stop_share := _stop_share()

static func _stop_share() -> float:
	return 1.0

## Length of all stop moments: option "Freeze on kill and death", then motion strength.
static func stop_scale() -> float:
	if not on(&"stop") or FxQuality.read_setting(&"kill_freeze") == false:
		return 0.0
	return stop_share * motion()

## Seconds from the own death to the result page.
static func result_after(way := &"solo") -> float:
	var k := stop_scale()
	return 1.1 if k <= 0.0 else (DIE[way].still + DIE[way].fall) * k + DIE_RESULT

# --- 9 record, result ----------------------------------------------------------------------------------------------------
const RECORD_SHOW := 2.5
const RESULT_STEP := 0.055
const RESULT_SCORE := 0.33
const RESULT_POP := 0.16
const RESULT_SETTLE := 0.16

# --- 10 menu -------------------------------------------------------------------------------------------------------------
const PRESS_LIGHT := 1.35
const PRESS_TIME := 0.12
const MARK_GAP := 0.065
const SLIDER_GAP := 0.125

# --- controller: weak motor, strong motor, seconds, delay ------------------------------------------------------------------
## The shot itself shakes hard for 75 ms. A kill is a second, separate knock behind it, otherwise nobody could feel it.
const PAD := {
	&"body": [0.3, 0.2, 0.055, 0.1], &"head": [0.45, 0.32, 0.075, 0.1], &"own": [0.32, 0.38, 0.075, 0.0],
	&"multi2": [0.3, 0.16, 0.04, 0.2], &"multi3": [0.4, 0.23, 0.055, 0.2], &"multi4": [0.5, 0.35, 0.075, 0.2],
	&"gain": [0.16, 0.06, 0.03, 0.0], &"warn": [0.12, 0.04, 0.025, 0.0], &"lost": [0.08, 0.21, 0.055, 0.0],
	&"clear": [0.36, 0.48, 0.11, 0.25], &"hall": [0.14, 0.08, 0.035, 0.0], &"sector": [0.25, 0.32, 0.085, 0.0],
	&"threat": [0.35, 0.25, 0.065, 0.0], &"near": [0.14, 0.03, 0.025, 0.0], &"ammo": [0.17, 0.08, 0.032, 0.0],
	&"heal": [0.18, 0.25, 0.07, 0.0], &"land": [0.12, 0.26, 0.045, 0.0], &"mantle": [0.24, 0.12, 0.045, 0.0],
	&"wall": [0.28, 0.14, 0.06, 0.0], &"slide_end": [0.1, 0.18, 0.04, 0.0], &"kick": [0.3, 0.55, 0.085, 0.0],
	&"hurt": [0.25, 0.5, 0.1, 0.0], &"record": [0.3, 0.24, 0.065, 0.08],
	&"lock": [1.0, 0.85, 0.055, 0.0], &"release": [0.3, 0.0, 0.12, 0.0], &"floor": [0.65, 0.2, 0.065, 0.0],
	&"score": [0.26, 0.32, 0.08, 0.0], &"go": [0.3, 0.36, 0.085, 0.0],
}

static func pad(what: StringName, share := 1.0) -> void:
	if on(&"rumble") and share > 0.0:
		var p: Array = PAD[what]
		ToggleState.rumble(p[0] * share, p[1] * share, p[2], p[3])

# --- sounds: stand-in until the ordered file exists, its speed and level ---------------------------------------------------
const STAND_IN := {
	&"juice_ratchet": [&"sniper_bolt_close", 1.15, -12.0], &"juice_relay_up": [&"gun_mech", 1.25, -13.0],
	&"juice_relay_down": [&"sniper_bolt_open", 0.95, -17.0], &"juice_press_lock": [&"smg_mag_in", 0.85, -9.0],
	&"juice_hall_bell": [&"impact_metal", 0.62, -5.0], &"juice_gate_strike": [&"door_open", 1.0, -9.0],
	&"juice_ammo_clip": [&"shell_brass", 1.0, -8.0], &"juice_med_latch": [&"smg_charge", 1.1, -11.0],
	&"juice_vise_lock": [&"hazards/hazard_press_slam", 1.7, 0.0], &"juice_floor_drop": [&"land_heavy", 0.8, 1.0],
}

# --- helpers --------------------------------------------------------------------------------------------------------------
static func out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

static func calm() -> bool:
	return bool(FxQuality.read_setting(&"flash_reduction"))

static func motion() -> float:
	var m: Variant = FxQuality.read_setting(&"motion_scale")
	return 1.0 if m == null else clampf(float(m), 0.0, 1.0)

## 1 + pop at `up`, back to 1 after `down` more seconds.
static func pop(t: float, size: float, up: float, down: float) -> float:
	if t < 0.0 or t >= up + down:
		return 1.0
	return 1.0 + size * (out(t / up) if t < up else 1.0 - smoothstep(0.0, 1.0, (t - up) / down))

## A bullet flies from `from` to `to` past the ear: the point where it is closest.
static func passing(from: Vector3, to: Vector3, ear: Vector3) -> Vector3:
	return Geometry3D.get_closest_point_to_segment(ear, from, to)

## The whiz of a bullet that missed, clearly on its side however close it was, and a tick in the hand when it was really close.
static func passed(player: Node3D, at: Vector3, amount: float) -> void:
	var cam := player.get_viewport().get_camera_3d()
	if cam == null:
		return
	var side := cam.global_basis.x.dot(at - cam.global_position)
	var ear := cam.global_position + cam.global_basis.x * (NEAR_SIDE if side >= 0.0 else -NEAR_SIDE) - cam.global_basis.z * 0.6
	Sfx.play_at(player, ear, &"enemy_whiz", &"", 0.12, lerpf(-9.0, 0.0, clampf(amount, 0.0, 1.0)))
	if at.distance_to(cam.global_position) < NEAR_PAD:
		pad(&"near")

static func took_ammo() -> void:
	if not on(&"pickup"):
		Sfx.play(&"revolver_cock", 0.03)
		return
	(load("res://game/fx/juice_sound.gd") as GDScript).play(&"juice_ammo_clip")
	pad(&"ammo")

## The soft "heal" follows by itself with the health (player_audio.gd).
static func took_health() -> void:
	if not on(&"pickup"):
		Sfx.play(&"revolver_cock", 0.03)
		return
	(load("res://game/fx/juice_sound.gd") as GDScript).play(&"juice_med_latch")
	pad(&"heal")

## True for something that lives (dummies are "launchable", props only "lashable"): a barrel or a pane is no kill.
static func living(target: Node) -> bool:
	return is_instance_valid(target) and (target.is_in_group(&"launchable") or target.is_in_group(&"enemy") or target.is_in_group(&"player"))
