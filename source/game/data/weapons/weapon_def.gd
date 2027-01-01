class_name WeaponDef
extends Resource
## Weapon tuning. spread_hip = 0 means no random spread (revolver). pellets > 1 fires that many rays inside spread_hip degrees.

enum Zone { BODY, HEAD }

const RUN_SPEED_REF := 8.0 ## m/s horizontal speed that counts as full run for spread_move

@export var id: StringName = &"revolver"
@export var display_name := "Revolver"
@export var view_style := &"revolver"   ## which model viewmodel the holder builds: revolver | pump
@export var optic := &"iron"             ## iron | red_dot (red dot part of the model is hidden unless red_dot)
@export var damage := 55.0
@export var head_multiplier := 2.5
## Everything that is not a head hit, limbs included (owner 2026-12-31: an AR needs one or two body shots fewer, head damage stays).
## Guns of single heavy shots and shotguns stay at 1.0, they would kill with one shot where they needed two (test_body_damage.gd).
@export var body_multiplier := 1.0
@export_range(0.0, 1.0) var limb_multiplier := 1.0
@export var fire_interval := 0.55
@export var mag_size := 6
@export var reserve_max := 36
@export var pickup_reach := 3.2       ## m from eye to dropped gun
@export var pickup_cone_deg := 42.0   ## half-angle from the crosshair
@export var reload_time := 2.2
@export var recoil_pitch := 3.0   ## degrees, camera kick up (fully recovered before the next shot is possible)
@export var recoil_yaw := 0.0     ## degrees, random +-
@export var recoil_recovery := 14.0 ## 1/s exponential recovery rate: residual after fire_interval is < 0.01 deg
@export var range_m := 150.0
@export var spread_hip := 0.0
@export var pellets := 1
@export_range(0.0, 1.0) var core_radius := 0.0 ## Fraction of the cone for the inner half of a two-ring pellet pattern.
@export var ads_fov_scale := 0.82   ## small zoom
@export var shake_trauma := 0.0   ## screen shake added per own shot (0..1, scaled by motion_scale setting)
@export var hit_impulse := 1.0    ## target stagger/knockback strength multiplier
@export var feel := WeaponFeel.new()
@export var view_kick := 2.2      ## viewmodel kick multiplier (visual only)
@export var fov_punch := 0.0      ## degrees of camera FOV added on every shot (decays through the rig FOV smoothing)
@export var knock_speed := 0.0    ## m/s launch of a living target hit at close range (0 = none)
@export var knock_range := 6.0    ## m: beyond this no knockback
@export var knock_pellets := 3    ## pellets that must hit one target in one shot to knock it back
@export var sprint_raise_time := 0.1  ## s the viewmodel needs to leave the sprint pose when firing
@export_group("Fire / sound")
@export var auto := false          ## hold fire = fire every fire_interval
@export_range(1, 8) var burst_size := 1
@export var burst_recovery := 0.0  ## cooldown after the final round of a fixed burst
@export var sound := &"revolver"   ## sound prefix: <sound>_shot, _dry, _tail_indoor (optional), _equip
@export var shot_db := 0.0
@export var reload_kind := &"rounds"   ## rounds (per-round insert) | mag (mag out/in, charge when empty)
@export var reload_empty_extra := 0.0  ## extra seconds when the mag was empty (charging handle)
@export_group("Recoil pattern")
@export var recoil_climb := 0.0          ## extra pitch (deg) per consecutive shot
@export var recoil_yaw_drift := 0.0      ## signed deg per consecutive shot (bias, on top of random recoil_yaw)
@export var recoil_pattern_max_shots := 12
@export var recoil_ads_mult := 1.0
@export_group("Spread")
@export var spread_ads := -1.0           ## deg while ADS; < 0 = same as spread_hip (no ADS bonus)
@export var spread_move := 0.0           ## extra deg at full run speed
@export var spread_bloom := 0.0          ## deg added per shot
@export var spread_bloom_max := 0.0
@export var bloom_recovery := 6.0        ## deg/s
@export var brace_shots := 0             ## rounds to settle sustained fire while aiming in place
@export_range(0.1, 1.0) var brace_spread_mult := 1.0
@export_group("Falloff / optics")
@export var falloff_start := 0.0         ## m: full damage up to here
@export var falloff_end := 0.0           ## m: min multiplier from here on
@export var falloff_min_mult := 1.0      ## 1.0 = no falloff
@export var scope_fov_scale := 0.3
@export var scope_sens_scale := 0.35     ## look sensitivity multiplier while scoped

@export_group("Hit class")
## How a hit reads on the body and which row of the death and reaction tables applies. Roles per weapon: docs/UNLOCKS.md.
@export_enum("light", "medium", "heavy", "precision", "shot", "blast", "nail", "arc") var damage_class: String = "medium"
## twitch = flinches, push = half a step back, knock = staggers, launch = thrown at close range, pin = held on the spot for a moment
@export_enum("twitch", "push", "knock", "launch", "pin") var stagger_class: String = "push"
@export var limb_factor := 1.0           ## damage against the separate limb pool, not against health
@export var limb_range := 0.0            ## m: limb_factor counts up to here, 1.0 beyond it; 0 = any distance
## What one bullet or one pellet does to a DEAD body: impulse in kg m/s along the shot. A trigger pull adds it once per pellet that hits.
## Bullets never move the living. Read by game/data/enemies/bullet_push.gd.
@export var corpse_push := 15.0

func limb_factor_at(distance: float) -> float:
	return limb_factor if limb_range <= 0.0 or distance <= limb_range else 1.0

func damage_for_zone(zone: int) -> float:
	return damage * (head_multiplier if zone == Zone.HEAD else body_multiplier)

## Damage multiplier by distance (1.0 up to falloff_start, linear down to falloff_min_mult at falloff_end).
func falloff_mult(distance: float) -> float:
	if falloff_min_mult >= 1.0 or falloff_end <= falloff_start:
		return 1.0
	var t := clampf((distance - falloff_start) / (falloff_end - falloff_start), 0.0, 1.0)
	return lerpf(1.0, falloff_min_mult, t)

func damage_at(zone: int, distance: float, region: StringName = &"") -> float:
	var limb := region in [&"arm_l", &"arm_r", &"leg_l", &"leg_r"]
	return damage_for_zone(zone) * falloff_mult(distance) * (limb_multiplier if limb else 1.0)

func ads_fov() -> float:
	return scope_fov_scale if optic == &"scope" else ads_fov_scale

func is_scoped() -> bool:
	return optic == &"scope"

## Return azimuth and normalized radius. Alternate rings to keep the centre dense
## without changing the cone edge or making every pellet hit at long range.
func pellet_polar(index: int, phase: float) -> Vector2:
	if core_radius > 0.0:
		return Vector2(phase + TAU * index / pellets, core_radius if index % 2 == 0 else 1.0)
	return Vector2(randf() * TAU, sqrt(randf()))

## Base spread (deg) before movement/bloom.
func base_spread(ads: bool) -> float:
	return spread_ads if (ads and spread_ads >= 0.0) else spread_hip

## Recoil kick (pitch, yaw drift) in degrees for the n-th consecutive shot (0 = first). Deterministic part only.
func recoil_for(n: int, ads: bool) -> Vector2:
	var k := mini(n, recoil_pattern_max_shots)
	var m := recoil_ads_mult if ads else 1.0
	return Vector2((recoil_pitch * feel.rhythm_at(n, ads) + recoil_climb * k) * m, (recoil_yaw_drift * k + feel.side_at(n)) * m)

## Total spread in degrees for the next shot.
func spread_for(ads: bool, speed: float, bloom_deg: float, burst_index := 0) -> float:
	# A settled single projectile follows the sight, including during wallruns.
	if ads and pellets == 1 and bloom_deg <= 0.0 and (not auto or burst_index == 0):
		return 0.0
	var base := base_spread(ads)
	var mv := spread_move * clampf(speed / RUN_SPEED_REF, 0.0, 1.0)
	if base <= 0.0 and mv <= 0.0 and spread_bloom <= 0.0:
		return 0.0
	var spread := base + mv + minf(bloom_deg, spread_bloom_max)
	if ads and brace_shots > 0:
		var settled := smoothstep(0.0, float(brace_shots), float(burst_index))
		var stationary := 1.0 - smoothstep(0.1, 1.5, speed)
		spread *= lerpf(1.0, brace_spread_mult, settled * stationary)
	return spread
