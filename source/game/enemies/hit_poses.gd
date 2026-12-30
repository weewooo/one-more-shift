extends RefCounted
## Key poses of a body that is shot, authored by hand, one short clip per struck region. Only for bodies far away and for those that have no
## place in struggle.gd (which needs no poses at all): hit_react.gd lays them on the skeleton. Written from scratch.
##
## A key: [s after the hit, hips, spine, chest, neck, head, pelvis, struck foot, other foot, knees, struck hand, struck arm, other hand, other arm]
##   trunk joints  (fold forward, struck side turns back, struck side sinks) in degrees, each on top of the joint below it
##   pelvis        (towards the struck side, down, back) in cm
##   feet          (out, up, ahead) in cm beside the place the gait gives them
##   knees         (struck, other) degrees outwards
##   hands         (out, up, ahead) in arm lengths from the shoulder, body upright; arms = (share of that, share of "on the wound")
## Timing is unequal on purpose: under 0.1 s into the blow, a second beat in which the weight drops into a wide low stance, a hold, then up.

const Z := Vector3.ZERO

const BELLY := [
	[0.08, Vector3(16, 4, 2), Vector3(22, 4, 0), Vector3(16, 6, 0), Vector3(2, 0, 0), Vector3(-6, 0, 0), Vector3(0, 7, 12), Vector3(8, 0, 6), Vector3(8, 0, -6), Vector3(14, 12, 0), Vector3(0.3, -0.5, 0.5), Vector3(0.4, 0.6, 0), Vector3(0.45, -0.6, 0.45), Vector3(0.9, 0, 0)],
	[0.23, Vector3(23, 6, 5), Vector3(25, 6, 4), Vector3(17, 8, 2), Vector3(10, 0, 0), Vector3(14, 4, 0), Vector3(2, 22, 16), Vector3(16, 0, 12), Vector3(17, 0, -14), Vector3(26, 22, 0), Z, Vector3(0, 1, 0), Vector3(0.35, -0.85, 0.3), Vector3(0.9, 0, 0)],
	[0.55, Vector3(23, -5, 7), Vector3(26, -6, 7), Vector3(17, -9, 6), Vector3(8, 0, 0), Vector3(6, -6, 4), Vector3(5, 17, 13), Vector3(14, 0, 9), Vector3(15, 0, -10), Vector3(20, 18, 0), Z, Vector3(0, 1, 0), Vector3(0.5, -0.75, 0.3), Vector3(0.85, 0, 0)],
	[0.85, Vector3(12, 3, -4), Vector3(17, 3, -5), Vector3(12, 5, -3), Vector3(4, 0, 0), Vector3(-6, 0, 0), Vector3(-3, 9, 7), Vector3(8, 0, 3), Vector3(8, 0, -3), Vector3(10, 10, 0), Z, Vector3(0, 1, 0), Vector3(0.35, -0.9, 0.15), Vector3(0.6, 0, 0)],
	[1.25, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]
const CHEST := [
	[0.08, Vector3(3, 14, 2), Vector3(3, 20, 5), Vector3(0, 30, 8), Vector3(8, -8, 0), Vector3(18, -16, -8), Vector3(0, 5, 7), Vector3(4, 0, -6), Vector3(5, 0, 0), Vector3(10, 6, 0), Vector3(0.6, -0.15, -0.65), Vector3(0.95, 0, 0), Vector3(0.55, -0.2, 0.55), Vector3(0.8, 0, 0)],
	[0.22, Vector3(9, 16, 10), Vector3(12, 20, 14), Vector3(8, 32, 14), Vector3(8, 0, 2), Vector3(14, 6, 6), Vector3(4, 17, 10), Vector3(12, 0, -20), Vector3(15, 0, 9), Vector3(22, 16, 0), Vector3(0.4, -0.8, -0.2), Vector3(0.95, 0, 0), Z, Vector3(0.1, 0.9, 0)],
	[0.5, Vector3(14, 11, 11), Vector3(18, 13, 14), Vector3(12, 20, 12), Vector3(8, 0, 0), Vector3(8, 0, 4), Vector3(6, 17, 10), Vector3(12, 0, -16), Vector3(14, 0, 8), Vector3(20, 16, 0), Vector3(0.25, -0.93, 0.12), Vector3(0.9, 0, 0), Z, Vector3(0, 1, 0)],
	[0.82, Vector3(8, -3, 0), Vector3(12, -4, -4), Vector3(9, -6, -5), Vector3(2, 0, 0), Vector3(-6, 0, 0), Vector3(-3, 8, 5), Vector3(6, 0, -6), Vector3(7, 0, 3), Vector3(10, 8, 0), Vector3(0.25, -0.93, 0.1), Vector3(0.6, 0, 0), Z, Vector3(0, 0.9, 0)],
	[1.25, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]
const SHOULDER := [
	[0.08, Vector3(0, 14, 3), Vector3(0, 20, 7), Vector3(2, 34, 15), Vector3(2, -10, 6), Vector3(4, -20, 10), Vector3(2, 5, 5), Vector3(4, 0, -8), Vector3(4, 0, 0), Vector3(8, 6, 0), Vector3(0.7, -0.1, -0.68), Vector3(1, 0, 0), Vector3(0.7, -0.15, 0.4), Vector3(0.9, 0, 0)],
	[0.23, Vector3(8, 16, 15), Vector3(11, 20, 20), Vector3(8, 28, 19), Vector3(8, 4, 6), Vector3(16, 14, 12), Vector3(8, 16, 8), Vector3(12, 0, -18), Vector3(14, 0, 9), Vector3(22, 12, 0), Vector3(0.2, -0.96, -0.1), Vector3(1, 0, 0), Vector3(0.88, -0.25, 0.25), Vector3(1, 0, 0)],
	[0.52, Vector3(8, 12, 14), Vector3(12, 14, 18), Vector3(8, 20, 17), Vector3(8, 6, 5), Vector3(14, 18, 10), Vector3(7, 13, 7), Vector3(10, 0, -14), Vector3(12, 0, 7), Vector3(18, 12, 0), Vector3(0.12, -0.97, 0.12), Vector3(1, 0, 0), Vector3(0.85, -0.42, 0.15), Vector3(0.95, 0, 0)],
	[0.88, Vector3(5, 3, 5), Vector3(9, 4, 8), Vector3(7, 7, 9), Vector3(3, 0, 0), Vector3(2, 8, 5), Vector3(3, 7, 4), Vector3(5, 0, -6), Vector3(6, 0, 3), Vector3(8, 6, 0), Vector3(0.12, -0.97, 0.08), Vector3(0.9, 0, 0), Vector3(0.6, -0.75, 0.1), Vector3(0.6, 0, 0)],
	[1.3, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]
const HEAD := [
	[0.06, Vector3(-3, 3, 0), Vector3(-8, 5, 2), Vector3(-12, 8, 4), Vector3(-20, 8, 6), Vector3(-34, 16, 12), Vector3(0, 2, 5), Z, Z, Vector3(4, 4, 0), Vector3(0.6, -0.5, 0.3), Vector3(0.5, 0, 0), Vector3(0.6, -0.5, 0.3), Vector3(0.5, 0, 0)],
	[0.17, Vector3(-6, 8, 3), Vector3(-13, 14, 5), Vector3(-15, 20, 8), Vector3(-14, 10, 6), Vector3(-24, 14, 12), Vector3(3, 9, 10), Vector3(6, 0, -14), Vector3(8, 0, 3), Vector3(12, 8, 0), Vector3(0.75, 0.05, 0.35), Vector3(0.9, 0, 0), Vector3(0.7, -0.2, 0.45), Vector3(0.9, 0, 0)],
	[0.45, Vector3(18, 12, 8), Vector3(22, 14, 9), Vector3(16, 14, 8), Vector3(14, 0, 4), Vector3(24, 0, 10), Vector3(7, 18, 8), Vector3(13, 0, -14), Vector3(14, 0, 8), Vector3(22, 16, 0), Vector3(0.35, -0.85, 0.3), Vector3(0.8, 0, 0), Vector3(0.75, -0.4, 0.4), Vector3(0.9, 0, 0)],
	[0.8, Vector3(6, -3, -3), Vector3(10, -5, -4), Vector3(8, -6, -4), Vector3(4, 0, 0), Vector3(-6, -6, -4), Vector3(-4, 8, 4), Vector3(6, 0, -6), Vector3(7, 0, 3), Vector3(10, 8, 0), Vector3(0.3, -0.9, 0.2), Vector3(0.5, 0, 0), Vector3(0.4, -0.8, 0.3), Vector3(0.5, 0, 0)],
	[1.2, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]
const LEG := [
	[0.1, Vector3(10, 6, 14), Vector3(14, 6, 2), Vector3(12, 8, -4), Vector3(4, 0, 0), Vector3(-4, 0, -4), Vector3(8, 15, 3), Vector3(2, 0, -5), Vector3(9, 0, 0), Vector3(12, 14, 0), Vector3(0.45, -0.7, 0.4), Vector3(0.7, 0.2, 0), Vector3(0.85, -0.1, 0.1), Vector3(0.9, 0, 0)],
	[0.25, Vector3(26, 8, 20), Vector3(32, 8, 6), Vector3(20, 10, 0), Vector3(8, 0, 0), Vector3(12, 0, 0), Vector3(12, 29, 8), Vector3(3, 0, -12), Vector3(17, 0, 6), Vector3(20, 26, 0), Vector3(0.2, -0.85, 0.35), Vector3(0.1, 0.9, 0), Vector3(0.9, 0.1, 0.15), Vector3(0.95, 0, 0)],
	[0.58, Vector3(20, 6, 13), Vector3(26, 6, 2), Vector3(17, 8, -2), Vector3(6, 0, 0), Vector3(2, 0, 0), Vector3(4, 20, 7), Vector3(4, 0, -10), Vector3(15, 0, 5), Vector3(14, 22, 0), Vector3(0.2, -0.85, 0.35), Vector3(0, 1, 0), Vector3(0.75, -0.45, 0.2), Vector3(0.85, 0, 0)],
	[0.92, Vector3(8, 2, 4), Vector3(13, 3, -4), Vector3(9, 4, -4), Vector3(2, 0, 0), Vector3(-4, 0, 0), Vector3(-6, 10, 4), Vector3(2, 0, -4), Vector3(8, 0, 1), Vector3(8, 12, 0), Vector3(0.2, -0.85, 0.35), Vector3(0, 0.8, 0), Vector3(0.5, -0.8, 0.1), Vector3(0.5, 0, 0)],
	[1.35, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]
const BACK := [
	[0.09, Vector3(-9, 4, 0), Vector3(-17, 6, 2), Vector3(-18, 10, 4), Vector3(-10, 0, 0), Vector3(-16, 0, 0), Vector3(0, 2, -12), Vector3(3, 0, 5), Vector3(3, 0, 0), Vector3(4, 4, 0), Vector3(0.75, 0.35, -0.25), Vector3(1, 0, 0), Vector3(0.75, 0.15, -0.2), Vector3(1, 0, 0)],
	[0.24, Vector3(-11, 7, 3), Vector3(-19, 10, 5), Vector3(-20, 14, 8), Vector3(-14, 4, 0), Vector3(-22, 8, 6), Vector3(3, 9, -18), Vector3(8, 0, 20), Vector3(8, 0, 0), Vector3(12, 8, 0), Vector3(0.7, 0.62, 0.0), Vector3(1, 0, 0), Vector3(0.82, 0.3, 0.1), Vector3(1, 0, 0)],
	[0.55, Vector3(18, 3, 6), Vector3(23, 5, 7), Vector3(16, 6, 6), Vector3(6, 0, 0), Vector3(12, 0, 4), Vector3(4, 16, -4), Vector3(12, 0, 16), Vector3(12, 0, -4), Vector3(18, 14, 0), Vector3(0.6, -0.5, 0.5), Vector3(0.9, 0, 0), Vector3(0.65, -0.35, 0.55), Vector3(0.9, 0, 0)],
	[0.88, Vector3(6, -3, -3), Vector3(10, -3, -4), Vector3(8, -4, -3), Vector3(2, 0, 0), Vector3(-6, 0, 0), Vector3(-3, 8, -2), Vector3(5, 0, 6), Vector3(6, 0, 0), Vector3(8, 8, 0), Vector3(0.4, -0.85, 0.2), Vector3(0.6, 0, 0), Vector3(0.4, -0.85, 0.2), Vector3(0.6, 0, 0)],
	[1.3, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]

## After he has caught himself or got up, times as a share of the whole: bent over, then half way up and leaning to the other side, then straight.
const AFTER := [
	[0.08, Vector3(8, 4, 4), Vector3(11, 5, 4), Vector3(9, 7, 4), Vector3(8, 0, 0), Vector3(12, 4, 2), Vector3(1, 7, 2), Z, Z, Vector3(8, 6, 0), Z, Z, Z, Z],
	[0.5, Vector3(5, -2, -2), Vector3(7, -3, -2), Vector3(6, -4, -2), Vector3(5, 0, 0), Vector3(7, -4, -1), Vector3(-1, 4, 1), Z, Z, Vector3(5, 5, 0), Z, Z, Z, Z],
	[1.0, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z, Z],
]

## 0 = the struck part is on the left arm, 1 = right arm, -1 = anywhere else.
static func name_of(bone: int, _trunk: Array, arms: Array, _legs: Array) -> int:
	for s in 2:
		if arms[s].has(bone):
			return s
	return -1

static func of(region: StringName, bone: String, behind: bool) -> Array:
	match region:
		&"legs":
			return LEG
		&"head":
			return HEAD
		&"l_arm", &"r_arm":
			return SHOULDER
	if behind:
		return BACK
	return BELLY if bone in ["Hips", "Spine"] else CHEST
