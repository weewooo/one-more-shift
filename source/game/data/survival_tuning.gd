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
@export var first_rest := 6.0
@export var round_rest := 9.0
@export var round_counts: Array[int] = [6, 8, 12, 16, 20]   ## rounds 1..5, solo
@export var round_growth := 2.4                              ## more per round afterwards
@export var round_limit := 72
@export var coop_factor := 1.5
@export var detailed_zombies := 4                            ## closest ones with full animation rate
@export var alive_start := 5
@export var alive_growth := 1.1
@export var alive_limit := 14
@export var gap_start := 2.1
@export var gap_factor := 0.90
@export var gap_limit := 0.42
@export var special_every := 5                               ## runner swarm, drops full ammo
@export var boss_every := 10                                 ## the Bloom Tyrant joins that swarm
@export var special_share := 0.7
@export var straggler_count := 2                             ## the last ones speed up
@export var straggler_pace := 1.3

@export_group("Match enemies")
@export var walker_health := 52.0
@export var health_per_round := 17.0
@export var health_linear_rounds := 10
@export var health_factor := 1.09
@export var walker_speed := 1.7
@export var walker_speed_step := 0.24
@export var walker_speed_limit := 5.2
@export var runner_first := 4
@export var runner_share_step := 0.09
@export var runner_share_limit := 0.7
@export var claw_damage := 30.0
@export var claw_damage_step := 1.5
@export var claw_damage_limit := 48.0
@export var tear_seconds := 0.95                             ## per board, zombie at the window

@export_group("Match points")
@export var hit_points := 10
@export var kill_points := 60
@export var head_points := 100
@export var melee_points := 100                              ## kick and slide kick
@export var sling_points := 40                               ## lash and thrown bodies
@export var environment_points := 40
@export var trap_points := 20
@export var boss_points := 1000
@export var clear_points := 400
@export var board_points := 10
@export var board_cap := 100                                 ## per player and round
@export var board_up_points := 200

@export_group("Match purchases")
@export var use_reach := 3.0
@export var use_hold := 0.25
@export var forge_hold := 1.1
@export var power_hold := 0.6
@export var ammo_share := 0.5                                ## of the gun price
@export var tier_ammo_cost := 1500                           ## refill of an upgraded gun
@export var perk_limit := 4
@export var health_bonus := 100.0
@export var reload_speed := 1.6
@export var fire_rate := 1.33
@export var move_speed := 1.12
@export var kick_bonus := 1.3
@export var lash_cooldown := 0.65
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

@export_group("Match limits for hook, kick and hazards")
@export var hazard_damage := 400.0                           ## most one hazard hit takes, a sure kill up to about round 17
@export var sling_damage := 250.0                            ## most one lash or body throw takes
@export var tyrant_share := 0.08                             ## of the Tyrant's health per hazard, sling or trap hit
@export var magnet := 0.5                                    ## pull of hazards on thrown bodies
@export var hook_assist := 0.8
@export var sling_hold := 2.0                                ## s on the line
@export var sling_pause := 3.0                               ## s until the hook grabs a zombie again
@export var sling_speed := 0.85
@export var strong_health := 2000.0                          ## from here on it counts as strong: the Tyrant
@export var skill_share := 0.5                               ## skillshot points of environmental kills
@export var kick_pause := 1.1                                 ## s between kicks, 0.5 elsewhere: no wall of boots
@export var kick_damage := 45.0                              ## fixed, so it fades against growing health
@export var getup_step := 0.12                               ## faster on their feet per round
@export var getup_limit := 2.2
@export var lash_pause := 1.35                               ## cooldown factor before Long Haul

@export_group("Match power-ups")
@export var drop_chance := 0.035
@export var drop_limit := 4                                  ## per round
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
