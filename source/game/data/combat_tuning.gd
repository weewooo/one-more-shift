class_name CombatTuning
extends Resource
## Lash, kick, slide-kick, ragdoll, hazard and barrel numbers. Meters, seconds, m/s.

@export_group("Lash")
@export var lash_range := 35.0
@export var lash_cone_deg := 4.0            ## forgiving aim cone half-angle (target radius is added on top)
@export var lash_cooldown := 1.0            ## s between lashes (a miss only costs lash_miss_cooldown). Anti-abuse: was 0.6
@export var lash_max_per_flight := 2        ## anti-abuse: lashes on one target until it is back on its feet (2 = one re-yank)
@export var lash_miss_cooldown := 0.25
@export var lash_pull_ahead := 3.0          ## yank destination: this far in front of the camera
@export var lash_pull_speed := 55.0         ## average m/s of the yank
@export var lash_pull_time_min := 0.2
@export var lash_pull_time_max := 0.5
@export var lash_hold_time := 1.6           ## s (real) of per-target slow motion after the yank (was 1.2)
@export var lash_hold_scale := 0.2          ## target LocalTime while suspended (props/dummies; enemies use EnemyConfig.lash_hold_scale)
## Momentum: the yank is never cancelled. On arrival the target keeps flying along its pull direction at up to
## lash_carry_speed true m/s (+ lash_carry_lift up), seen at the slow-mo scale. Step aside and it flies past you.
@export var lash_carry_speed := 7.5         ## slowed approach only (seen x0.2); HOOK-2: the full yank speed returns when the slow-mo ends
@export var lash_carry_lift := 2.6
## Anti-abuse (owner 2026-12-17: "pull + kill is too easy"):
## - the slow motion ends early once the target is closer than lash_pass_margin to the camera plane (passing the player);
##   it then flies on at full speed and lands from its real velocity,
## - lash_cooldown 1.0 s and lash_max_per_flight (no endless juggling of one enemy),
## - pulled targets take no bonus damage: "lash" is only a tag for skillshots, damage is never multiplied by it.
@export var lash_pass_margin := 0.6
@export_group("Kick")
@export var kick_range := 2.2
@export var kick_cone_deg := 38.0
@export var kick_cooldown := 0.5
@export var kick_speed := 19.0              ## launch speed along camera forward (true m/s, kept through the slow-mo)
@export var kick_up := 0.32                 ## extra up component before normalising (longer flight before landing)
@export var kick_damage := 20.0
@export var kick_slow_scale := 0.3
@export var kick_slow_time := 1.0
@export var kick_prop_impulse := 16.0       ## m/s given to props
@export_group("Slide kick")
@export var slide_kick_min_speed := 6.0
@export var slide_kick_reach := 1.7
@export var slide_kick_speed_mul := 1.1
@export var slide_kick_base := 8.0
@export var slide_kick_up := 5.5
@export var slide_kick_damage := 25.0
@export_group("Ragdoll")
@export var ragdoll_gravity := 2.0          ## multiplier on project gravity (arcade snappiness)
@export var recover_delay := 1.0            ## s resting after landing before a live dummy stands up
@export var recover_blend := 0.6
@export var launch_timeout := 7.0           ## alive and still airborne/rolling after this: stand up anyway
@export var dead_fade_after := 10.0
@export var dead_fade_time := 0.8
@export var max_dead_ragdolls := 4
@export var impact_min_speed := 7.0         ## normal speed below which a touch does no damage
@export var impact_damage_per_mps := 5.0
@export var chain_launch_factor := 0.7      ## launched body hitting a standing dummy passes on this much speed
@export var flail_torque := 4.0
@export_group("Barrel")
@export var barrel_health := 30.0
@export var explosion_radius := 5.5
@export var explosion_damage := 90.0
@export var explosion_launch_speed := 15.0
@export var barrel_hard_impact := 9.0
@export var explosion_player_damage := 20.0
