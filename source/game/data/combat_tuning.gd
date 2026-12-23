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
@export var kick_speed := 21.0              ## launch speed along camera forward (true m/s, kept through the slow-mo)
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
@export var explosion_edge := 0.0            ## share of the grenade damage left at the edge of the radius
@export var explosion_launch_speed := 15.0
@export var barrel_hard_impact := 9.0
@export var explosion_player_damage := 20.0
@export_group("Hazard magnet")
## Index = GameSettings `hazard_magnet`: off, low, normal, high. Scales cone, range, path radius and turn rate.
@export var magnet_strength: Array[float] = [0.0, 0.6, 1.0, 1.35]
@export var magnet_view_deg := 46.0         ## the hazard has to stay inside this angle from the crosshair
@export var magnet_catch_radius := 0.6      ## m: a planned flight has to pass the throw point this close
@export var magnet_accel := 30.0            ## m/s2 used to keep the minimum speed while steering
@export var magnet_plan_time := 1.4         ## s of flight the planner looks ahead
@export var magnet_los_interval := 0.05     ## s between line-of-sight checks while steering
@export var magnet_barrel_gap := 6.5        ## m a barrel must be away from the player before a body is steered into it
@export var magnet_cue_reach := 1.7         ## kick range multiplier in which the hazard cue already shows
@export_subgroup("Kick magnet")
@export var magnet_kick_cone := 34.0        ## deg between the launch direction and the hazard
@export var magnet_kick_range := 13.0
@export var magnet_kick_lead := 9.0         ## deg corrected at the boot, the rest happens in the air
@export var magnet_kick_turn := 130.0       ## deg/s
@export var magnet_kick_yaw := 48.0         ## deg: total sideways turn of one flight
@export var magnet_slow_time := 0.42        ## s of slow motion when the kick ends in a hazard (a free kick keeps the long window)
@export var magnet_kick_speed := 13.0       ## m/s kept while steering
@export_subgroup("Pull magnet")
@export var magnet_pull_cone := 48.0
@export var magnet_pull_radius := 2.4       ## m between the pull path and the hazard
@export var magnet_pull_lead := 12.0
@export var magnet_pull_turn := 260.0
@export var magnet_pull_yaw := 65.0
@export var magnet_pull_speed := 24.0       ## m/s of a pull that ends in a hazard (a plain yank is faster)
@export_subgroup("Sling")
@export var sling_cone := 13.0              ## deg between the crosshair and the hazard
@export var sling_range := 22.0
@export var sling_speed := 25.0
@export var sling_turn := 170.0
@export var sling_yaw := 35.0
@export var sling_slow_scale := 0.4
@export var sling_slow_time := 0.22
@export var lash_tap_time := 0.22          ## s: shorter = tap (he flies to you), longer = he stays on the line
@export var line_distance := 3.4           ## m in front of the eye
@export var line_side_drop := 0.25         ## m below the crosshair, so the view stays free
@export var line_stiffness := 6.5          ## 1/s: how hard the line pulls toward the aim
@export var line_response := 7.0           ## 1/s: lower = heavier, he lags behind the aim more
@export var line_reel_speed := 34.0        ## m/s while he is still far away
@export var line_swing_speed := 15.0       ## m/s once he hangs
@export var line_clock := 0.8              ## his own time while he hangs
@export var line_block_time := 0.3         ## s without sight until the line snaps
@export var sling_carry := 0.35            ## share of the swing added to the throw
@export var sling_aim_range := 24.0        ## m: a throw into the open is aimed at this distance
@export var rip_speed := 19.0               ## m/s a torn-off part flies toward the player
@export var rip_short := 2.0                ## m in front of the player where it comes down
@export var rip_beam_time := 0.3
@export var hook_trigger_cone := 3.0        ## deg of forgiveness for hooking a hanging load or a lever
@export_group("Hook assist")
## Index = GameSettings `hook_assist`: off, low, normal, high. Scales the cone.
@export var assist_strength: Array[float] = [0.0, 0.6, 1.0, 1.5]
@export var assist_cone_near := 7.5         ## deg of allowed miss up close
@export var assist_cone_far := 2.6          ## deg at the end of the range
@export var assist_near := 6.0              ## m where the cone starts to narrow
@export var assist_wall_bias := 0.45        ## bare wall under the crosshair counts like a miss of this share of the cone
@export var assist_anchor_bias := 0.05
@export var assist_edge_bias := 0.2
@export var assist_prop_share := 0.6        ## barrels and crates get this share of the cone
@export var assist_anchor_size := 0.35      ## m a marked anchor counts as wide
@export var assist_distance_weight := 0.25
@export var assist_motion_weight := 0.15    ## bonus for things in the direction the player moves
@export var assist_sweep_bonus := 0.25      ## bonus for things the crosshair just passed
@export var assist_sweep_reach := 1.35      ## and how much farther from the crosshair they may be
@export var assist_sweep_time := 0.12       ## s the crosshair path is remembered
@export var assist_reaction := 0.1          ## s a runner may be ahead of the crosshair
@export_group("Punch")
@export var kick_hit_stop := 0.075          ## s (real) the kicked body freezes on the boot
@export var kill_hit_stop := 0.05           ## heavy or head kill with a gun
@export var hazard_hit_stop := 0.11
@export var hit_stop_scale := 0.03
@export var kick_shake := 0.5
@export var kick_view := Vector3(-2.3, 0.7, 2.4)     ## deg pitch, yaw, roll of the camera at contact
@export var kick_fov := -5.5                ## deg, negative = punch in
@export var kick_fold := 5.0                ## m/s the torso runs ahead of the limbs
@export var hazard_shake := 0.62
@export var hazard_view := Vector3(1.5, 0.0, 1.5)
@export var hazard_fov := 4.0
@export var kill_shake := 0.12
@export var kill_fov := -1.1
@export var kill_shove := 1.1               ## m/s per WeaponDef.hit_impulse (0.5 smg .. 2.2 sniper) added along the shot, small on purpose
@export var punch_range := 26.0             ## m: hazard kills farther away shake nothing
@export var view_spring := 7.5              ## Hz of the critically damped camera hit
@export var heavy_impulse := 1.0            ## WeaponDef.hit_impulse from which a gun kill freezes the target
