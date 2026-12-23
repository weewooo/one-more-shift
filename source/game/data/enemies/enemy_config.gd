class_name EnemyConfig
extends Resource
## Tunable numbers of one human enemy type (seconds, metres, degrees, hit points). Everything the AI does is derived from these,
## so a harder or easier enemy is a new .tres, not new code.

@export var display_name := "Rifleman"
@export_file("*.glb") var model_path := "res://assets/characters/mercenary.glb"
@export var max_health := 100.0
@export var role: StringName = &"rifleman"   ## rifleman | flanker | shotgunner | rusher | heavy (squad plan + behaviour)
@export var weapon: StringName = &"ar"        ## ar | smg | pump | knife (equipment model)
@export var tint := Color(1, 1, 1)            ## multiplies the mercenary skin so roles read at a glance
@export var step_sound: StringName = &"enemy_step"       ## footstep hook (silent when no such sound exists)
@export var bark_sound: StringName = &"enemy_callout"    ## radio / voice hook

@export_group("Perception")
@export var fov_deg := 110.0               ## full horizontal view cone
@export var sight_range := 55.0
@export var peripheral_fov_deg := 210.0    ## wider cone for noticing a player in the open (up to peripheral_range)
@export var peripheral_range := 28.0
@export var notice_radius := 6.0           ## all-round awareness with a clear line (nobody ignores someone next to them)
@export var lose_sight_time := 3.5         ## s without line of sight before the search starts
@export var search_time := 6.0             ## s walking to the last known position before giving up
@export var hear_hurt_radius := 40.0

@export_group("Reaction")
@export var reaction_min := 0.35           ## s between first seeing the player and the first shot
@export var reaction_max := 0.6

@export_group("Movement")
@export var walk_speed := 1.7
@export var run_speed := 4.6
@export var strafe_speed := 2.4
@export var turn_speed := 9.5              ## rad/s toward the aim direction
@export var turn_rate_max := 6.5          ## rad/s cap of a body turn, nobody snaps around in one frame
@export var head_max_lean_deg := 14.0      ## the head layer never leaves the head leaning more than this from its rest axis

@export_group("Shooting")
@export var damage := 7.0                  ## per hit on the player
@export var fire_rate := 6.0               ## rounds per second inside a burst
@export var burst_min := 3
@export var burst_max := 5
@export var burst_pause_min := 0.58
@export var burst_pause_max := 1.03
@export_range(0.0, 1.0) var accuracy := 0.5
@export var spread_start_deg := 7.0        ## cone half-angle at the first shot of an engagement (before accuracy)
@export var spread_min_deg := 1.4          ## tightest cone it ever reaches (before accuracy)
@export var spread_tighten_time := 3.0     ## s of continuous engagement to go from start to min
@export var fire_range := 60.0
@export var telegraph_time := 0.16         ## s of muzzle glint before every burst (readable tell)
@export var first_warning_time := 0.26     ## longer tell before the first burst of an engagement, whose first round misses on purpose
@export var warning_miss := 1.1            ## m beside the head the warning round passes

@export var track_delay := 0.2            ## s the aim trails a moving target
@export_range(0.0, 1.0) var track_lead := 0.62   ## share of that error corrected by leading (less against an airborne target)

@export_group("Close combat")
@export var charge_speed := 0.0            ## > 0: runs down a straight line after a tell and stuns itself on walls
@export var pellets := 1                   ## shotgun: rays per shot
@export var pellet_spread_deg := 4.0
@export var melee_range := 0.0             ## > 0: knife rusher, no firearm
@export var melee_damage := 14.0
@export var melee_windup := 0.5            ## s of visible telegraph before the stab lands
@export var melee_cooldown := 1.1
@export var vault_time := 1.26
@export var attack_arc := 57.0
@export var melee_lunge := 0.0  ## m/s committed to the warned direction, runners only
@export var gait_rate := 5.7

@export_group("Protection")
@export var shield := false                ## carries a shield, see docs/ENEMY_HOOK_TARGETS.md
@export var heavyweight := false           ## a plain kick only staggers it
@export var helmet := false                ## a headshot knocks the helmet off first
@export var helmet_hit_factor := 0.3       ## share of the damage the helmeted head still takes
@export var armor := 0.0                   ## share of body damage the plates absorb

@export_group("Squad")
@export var grenade_cooldown := 0.0        ## s between grenade throws, 0 = never throws
@export var grenade_min_range := 8.0
@export var grenade_max_range := 26.0
@export var grenade_windup := 0.9          ## telegraph before the throw
@export var grenade_fuse := 2.6
@export var retreat_fraction := 0.4        ## squad strength under which everybody pulls back

@export_group("Animation")
@export var anim_lod_near := 25.0          ## m: beyond this the skeleton updates at a lower rate and without IK
@export var anim_lod_far := 50.0
@export var foot_ik := true
@export var partial_ragdoll := true        ## limb hits briefly go physical

@export_group("Tactics")
@export_range(0.0, 1.0) var aggression := 0.5   ## 0 hangs back, 1 pushes close and flanks often
@export var preferred_min := 8.0
@export var preferred_max := 20.0
@export var cover_health_frac := 0.5       ## takes cover when health falls to this fraction
@export var cover_time_min := 2.5
@export var cover_time_max := 4.5
@export var cover_cooldown := 5.5         ## s before it takes cover again
@export var flank_interval := 14.0         ## s between flank attempts (scaled by aggression)
@export var reposition_interval := 5.0     ## s between moves to another firing spot
@export var peek_interval := 2.2           ## s crouched in cover between peeks (randomised +-40%)
@export var peek_time := 1.5               ## s standing up to shoot over the cover
@export_range(0.0, 1.0) var blind_fire_chance := 0.3   ## per hidden cycle: a wild burst over the cover instead of waiting
@export var scatter_radius := 7.0          ## allies this close to a lashed or kicked enemy dive away
@export var search_sweep_deg := 70.0      ## head sweep while searching the last known position

@export_group("Open ground and squad play")
@export var engage_range := 45.0           ## m: never opens fire on the player from farther away, it closes in instead
@export var suppress_time := 9.0           ## s a suppressor keeps firing at the spot where the player vanished (0 = never)
@export_range(0.0, 1.0) var suppress_damage := 0.4   ## damage share of those unaimed rounds
@export var blast_react_min := 0.45         ## s before it runs from a live grenade or a flying barrel
@export var blast_react_max := 0.95
@export_range(0.0, 1.0) var blast_sense := 0.7       ## chance to notice a given blast at all
@export var relocate_peeks := 2            ## peeks from one piece of cover before it moves to another
@export var search_spread := 11.0          ## m around the last known position a squad fans out while searching

@export_group("Reactions (poise, suppression)")
@export var stagger_threshold := 45.0     ## damage inside the poise window that staggers (0 = never)
@export var poise_recover := 22.0         ## poise drained per s
@export var leg_poise_factor := 1.6       ## leg hits weigh more (knees buckle)
@export var stumble_time := 0.65          ## s stumbling back after a torso stagger
@export var stumble_speed := 2.6          ## m/s pushed back along the hit
@export var knee_time := 1.0              ## s down on one knee after a leg stagger
@export var stagger_cooldown := 2.5
@export_range(0.0, 1.0) var suppression_resist := 0.0   ## 1 = ignores near misses (heavy)
@export var suppression_decay := 0.35     ## per s
@export_range(0.0, 1.0) var evade_chance := 0.0         ## > 0: sidesteps when the player aims at it (rusher)
@export var evade_cooldown := 1.6
@export var wounded_frac := 0.3           ## below this health fraction it limps
@export var wounded_speed := 0.72         ## move speed multiplier while wounded
@export var knockdown_damage := 55.0      ## damage in one frame (shotgun blast) that knocks it off its feet (0 = never)
@export var knockdown_range := 7.0        ## m: only point-blank blasts knock down
@export var knockdown_speed := 5.5        ## m/s thrown back
@export var drop_weapon := true           ## the weapon falls as a physics prop on death
@export var laser := false                ## marksman: visible laser line during the telegraph

@export_group("Physical reactions")
@export var active_ragdoll := true         ## hard hits hand the body to physics with muscles: it stumbles, catches itself or falls
@export var balance_time := 0.75           ## s the legs fight for balance after a hard hit
@export_range(0.0, 1.0) var sturdiness := 0.5   ## 1 = always catches itself, 0 = every hard hit puts it on the floor
@export var writhe_time := 1.1             ## s it stays down in pain before it gets up (scaled by the hit)
@export var impact_min_speed := 7.0        ## wall hits slower than this do nothing
@export var impact_damage_per_mps := 5.0
@export var ragdoll_gravity := 2.0
@export var recover_delay := 0.9          ## s at rest on the floor before an alive enemy gets up
@export var launch_timeout := 8.0         ## alive and still tumbling after this: get up anyway
@export var getup_speed := 2.0            ## playback speed of the (8 s) getup clips
@export var getup_blend := 0.4            ## s blending from the ragdoll pose into the getup clip
@export var trauma_threshold := 76.0      ## visual progression per limb, across life and death
@export var fatal_impulse := 17.5          ## impulse budget at unit weapon force
@export var impact_speed_limit := 6.5     ## cap added speed on lightweight physical bones
@export var corpse_impulse := 5.8          ## smaller follow-up impulses on a downed actor
@export var death_blend := 0.45           ## s a stationary death plays its death clip before the ragdoll takes over
@export var flail_torque := 4.0
@export var lash_hold_scale := 0.2
@export var corpse_time := 12.0           ## s a dead ragdoll stays before it fades and is freed
@export var corpse_fade := 1.2
@export var max_corpses := 6
@export_range(0, 64) var max_active_corpses := 3  ## Newest bodies kept active. Older ones sleep once supported.
@export_range(0.1, 10.0) var corpse_sleep_delay := 1.25  ## Seconds of motion after death or a weapon hit.
@export_range(0.01, 5.0) var corpse_sleep_speed := 0.65  ## Maximum hip speed in m/s before sleeping.

## Cone half-angle (deg) for a shot fired `t` seconds into an engagement. Never zero: the enemy is never perfect.
func spread_deg(t: float) -> float:
	var k := clampf(t / maxf(spread_tighten_time, 0.01), 0.0, 1.0)
	return lerpf(spread_start_deg, spread_min_deg, k) * lerpf(1.6, 0.6, accuracy)

## Reaction delay drawn with `u` in 0..1.
func reaction_for(u: float) -> float:
	return lerpf(reaction_min, reaction_max, clampf(u, 0.0, 1.0))

func burst_size_for(u: float) -> int:
	return burst_min + int(floor(clampf(u, 0.0, 0.999) * float(burst_max - burst_min + 1)))
