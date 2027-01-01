extends Resource
## Every number of the zombie mode. Rules and tables: game/modes/survival_rules.gd, description: docs/ZOMBIE.md.

@export var fast_health_ratio := 0.78
@export var perk_seconds := 28.0
@export var perk_radius := 1.35

@export_group("Bloom Tyrant")
@export var shock_radius := 6.5
@export var shock_windup := 1.25
@export var shock_travel := 0.62
@export var shock_recovery := 0.45
@export var shock_cooldown := 6.0
@export var shock_height := 0.62
@export var shock_damage := 45.0

@export_group("Breach")
@export var window_reset := 2.4

@export_group("Window barricades")
@export var repair_reach := 2.7
@export var repair_alignment := 0.88
@export var repair_seconds := 0.8
@export var plank_fall := 0.48

@export_group("Match rounds")
@export var start_points := 500
@export var first_rest := 8.0
@export var round_rest := 9.0                                ## pause after rounds 1 and 2 ...
@export var long_rest := 14.0                                ## ... after round 3 and later: time for the crate and a wall ...
@export var boss_rest := 18.0                                ## ... after a Tyrant
@export var rest_last := 3.0                                 ## the last seconds of a pause, one signal lamp each. An early start still runs through them
@export var ready_hold := 0.6                                ## s of holding the key for an early start, everybody has to
@export var last_kill_pace := 0.65                           ## own time of the last zombie of a round, alone only
@export var last_kill_seconds := 0.35
@export var straggler_first := 6                             ## before this round the last ones keep their pace, a player may take his time
@export var round_counts: Array[int] = [6, 8, 12, 16, 20]   ## rounds 1..5, solo
@export var round_growth := 3.0                              ## more per round afterwards
@export var round_limit := 96
@export var coop_factor := 1.5
@export var detailed_zombies := 4                            ## closest ones with full animation rate
@export var pace_rounds: Array[float] = [1, 5, 10, 15, 20]   ## the next two tables belong to these rounds, straight lines between them
@export var alive_counts: Array[float] = [6, 10, 15, 20, 24] ## zombies at the same time, solo
@export var gap_seconds: Array[float] = [2.0, 1.3, 0.75, 0.45, 0.35]
@export var alive_cap := 14                                  ## most at the same time while 14 zombies cost the owner's PC half its frames (PERF-R). Target 24: raise it once PERF-G is in
@export var coop_alive := 2                                  ## more with a partner, 4 at the target
@export var maimed_extra := 6                                ## crippled zombies that do not count against that limit
@export var boss_every := 10                                 ## the Bloom Tyrant comes along, his round ends with Full Load
@export var straggler_count := 2                             ## the last ones speed up
@export var straggler_pace := 1.3
@export var straggler_least := 3.8

@export_group("Match enemies")
## Later rounds bring more and faster zombies, never sponges: health grows slowly and stops.
@export var head_kills_until := 1                            ## last round in which every head shot kills, whatever the gun
@export var health_rounds: Array[float] = [1, 10, 20, 30]
@export var health_values: Array[float] = [60, 186, 246, 286]
@export var health_per_round := 4.0                          ## after the last entry
@export var health_limit := 300.0
@export var tyrant_health := 14.0                            ## times a normal zombie, in his first round
@export var tyrant_health_step := 0.6                        ## and more per round
@export var pace_speed: Array[Vector2] = [Vector2(1.4, 2.0), Vector2(2.4, 3.2), Vector2(3.8, 4.4), Vector2(4.6, 5.0)]   ## shamble, walk, jog, sprint
@export var share_rounds: Array[float] = [1, 5, 10, 15, 20, 30]
@export var share_shamble: Array[float] = [80, 50, 25, 15, 10, 5]   ## percent, the rest sprints
@export var share_walk: Array[float] = [20, 35, 35, 30, 25, 15]
@export var share_jog: Array[float] = [0, 15, 30, 35, 35, 40]
@export var claw_damage := 30.0
@export var claw_damage_step := 1.5
@export var claw_damage_limit := 48.0
@export var tear_seconds := 0.95                             ## per board, zombie at the window

@export_group("Match points")
@export var hit_points := 10
@export var paid_hits := 2                                   ## most hits one zombie pays for
@export var kill_points := 50
@export var head_points := 75
@export var melee_points := 90                               ## kick and slide kick
@export var limb_points := 15                                ## arm or leg off
@export var grenade_points := 40
@export var environment_points := 40                         ## map hazards and thrown bodies
@export var trap_points := 20
@export var boss_points := 750
@export var round_points := 125                              ## for a finished round, to every player ...
@export var round_points_step := 30                          ## ... and per round number
@export var clear_points := 200
@export var revive_points := 50
@export var board_points := 10
@export var board_cap := 60                                  ## per player and round
@export var board_up_points := 100

@export_group("Match ammunition")
## Reserve of a full gun in this mode, a refit multiplies it (kiln_arsenal.gd, CAPACITY). Counted in damage, not in magazines:
## a plain gun lasts two rounds up to round 5 and about one up to round 10, a refitted one longer (tests/sim_zombie_rounds.gd).
@export var reserves := {&"pistol": 96, &"midge": 660, &"smg": 540, &"ar": 420, &"carbine": 336, &"lmg": 420, &"dmr": 132, &"sniper": 110,
	&"revolver": 180, &"ridgeback": 128, &"pump": 96, &"splitter": 72, &"tacker": 440, &"kiln_arc": 120, &"kiln_scatter": 104}

@export_group("Match purchases")
@export var use_reach := 3.0
@export var use_hold := 0.25
@export var forge_hold := 1.1
@export var power_hold := 0.6
@export var refit_floor: Array[float] = [0, 54, 90]          ## least body damage per tier, so a fast light gun keeps up too
@export var ammo_share := 0.5                                ## of the gun price
@export var tier_ammo_cost: Array[int] = [0, 850, 1450]      ## refill of a refitted gun, per tier
@export var perk_limit := 4
@export var health_bonus := 100.0
@export var reload_speed := 1.6
@export var fire_rate := 1.33
@export var move_speed := 1.12
@export var kick_bonus := 1.3
@export var kick_haste := 0.7                                ## Long Haul: share of the pause between two kicks
@export var self_revives := 3
@export var health_regen := 1.6
@export var box_cost := 950
@export var box_roll := 2.6
@export var box_claim := 10.0
@export var box_move := 4.0
@export var box_uses := Vector2i(4, 8)                       ## uses before it leaves
@export var trap_cost := 1000
@export var trap_seconds := 18.0
@export var trap_cooldown := 45.0
@export var trap_player_damage := 9.0
@export var trap_kills := 12                                 ## then the trap shuts down early

@export_group("Match limits for kick and hazards")
@export var hazard_damage := 400.0                           ## most one hazard hit takes, a sure kill up to about round 17
@export var throw_damage := 250.0                            ## most a hit by a thrown body or a wall takes
@export var tyrant_share := 0.08                             ## of the Tyrant's health per hazard, throw or trap hit
@export var magnet := 0.5                                    ## pull of hazards on thrown bodies
@export var strong_health := 2000.0                          ## from here on it counts as strong: the Tyrant
@export var kick_pause := 1.1                                 ## s between kicks, 0.5 elsewhere: no wall of boots
@export var kick_damage := 45.0                              ## fixed, so it fades against growing health
@export var getup_step := 0.12                               ## faster on their feet per round
@export var getup_limit := 2.2

@export_group("Match grenade")
@export var grenade_start := 1
@export var grenade_limit := 2
@export var grenade_round := 1                               ## new ones per round
@export var grenade_cost := 400
@export var grenade_radius := 5.0
@export var grenade_damage := Vector2(150.0, 40.0)           ## in the centre, at the edge
@export var grenade_legs := 3.0                              ## m, takes a leg off whoever survives
@export var grenade_push := 7.0
@export var grenade_self := 32.0

@export_group("Match jobs")
@export var job_first := 3                                   ## round
@export var job_pay_first := 250
@export var job_pay_most := 500
@export var job_pay_step := 10                               ## more per round
@export var job_mark_reach := 2.2
@export var job_seconds := 150.0                             ## then an unfinished job is off, whatever the round does
@export var job_run_seconds := 60.0                          ## the same for running to the marks

@export_group("Match tasks")
@export var slow_step := 0.1                                 ## s between two steps of everything that needs no exact moment

@export_group("Match zone events")
@export var event_every := 4
@export var event_delay := 8.0                               ## s after the start of the round, once the job is known
@export var event_warning := 10.0
@export var event_seconds := 40.0
@export var gas_step := 0.5
@export var gas_damage := 5.0                                ## per step: ten seconds for a healthy player
@export var gas_burn := 450.0                                ## to every zombie in it when a grenade lights it
@export var gas_burn_player := 45.0
@export var blackout_gap := 0.6                              ## arrivals while somebody stays in the dark

@export_group("Match zip lines")
@export var zip_speed := 13.0
@export var zip_start := 0.45                                ## s until full speed
@export var zip_brake := 0.45                                ## s of braking before the end
@export var zip_pause := 30.0                                ## s after a ride
@export var zip_hang := 2.1                                  ## m from the cable down to the feet

@export_group("Match special zombies")
@export var crawler_first := 0                               ## one pack per round from here on, meant is 6. 0 = none: they come once the dead have voices (decided 2026-12-29)
@export var crawler_pack := Vector2i(3, 6)
@export var crawler_wait := 12.0                             ## s the pack waits at most until there is room for all of it
@export var crawler_health := 0.5
@export var crawler_speed := Vector2(3.2, 4.0)
@export var crawler_claw := 0.6
@export var bloater_first := 8
@export var bloater_most := 4
@export var bloater_health := 2.0
@export var bloater_speed := Vector2(1.5, 2.0)
@export var burst_delay := 0.5
@export var burst_radius := 3.0
@export var burst_player := 40.0
@export var burst_zombie := 150.0
@export var screamer_first := 12
@export var screamer_most := 3
@export var screamer_speed := Vector2(2.8, 3.4)
@export var scream_range := 15.0                             ## m to a player
@export var scream_windup := 1.1
@export var scream_pause := 9.0
@export var scream_choke := 3.0                              ## s until the next try after a hit shut the collar
@export var scream_daze := 0.65
@export var scream_reach := 12.0
@export var scream_seconds := 6.0
@export var scream_factor := 1.33

@export_group("Match power-ups")
@export var drop_chance := 0.02
@export var drop_dry := 80                                   ## kills without a drop, then the next one is sure
@export var drop_limit := 2                                  ## per round
@export var drop_seconds := 28.0
@export var drop_radius := 1.6
@export var effect_seconds := 30.0

@export_group("Match downed")
@export var bleed_seconds := 45.0
@export var revive_hold := 3.0
@export var revive_reach := 2.6
@export var revive_health := 50.0
@export var self_revive_seconds := 5.0

@export_group("Match spawns")
@export var window_clearance := 5.0
@export var riser_clearance := 9.0
@export var riser_warning := 1.1
@export var riser_seconds := 1.2
@export var spawn_reach := 42.0
@export var window_cooldown := 2.5
@export var lost_seconds := 8.0                              ## off the walkable floor or without a path
@export var stuck_seconds := 12.0                            ## no movement and no attack
@export var astray_seconds := 30.0                           ## moving but never closer
@export var unreachable_seconds := 5.0                       ## player where no zombie can strike
@export var quiet_seconds := 40.0                            ## nothing happened with only stragglers left
