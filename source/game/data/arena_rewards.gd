extends Resource

@export_group("Recovery")
@export var minimum_interval := 22.0
@export var critical_fraction := 0.3
@export var mercy_kills := 7
@export var wave_bonus := 0.025
@export var pressure_bonus := 0.08
@export var maximum_bonus := 0.75
@export var critical_bonus := 2.0
@export var chance_limit := 0.35
@export var floor_probe := 1.8
@export var floor_offset := 0.05
@export var floor_normal := 0.75
@export var nav_tolerance := 1.0

@export_group("Perks")
@export var rare_weight := 0.55
@export var synergy_weight := 2.0
@export var slide_reload_mult := 2.0
@export var trap_charge_limit := 2
@export var steer_bonus := 0.5
@export var slide_ramp_bonus := 0.35
@export var momentum_bonus := 0.2
@export var release_bonus := 0.6

@export_group("Classic arena")
@export var kill_points := 100
@export var style_points := 50
@export var wave_points := 250
@export var goal_points := 500
@export var goal_ammo := 0.5
@export var wave_ammo_floor := 0.5
@export var critical_heal := 12.0
@export var clear_seconds := 1.45
@export var notice_seconds := 2.8
@export var maximum_path_ratio := 2.8
@export var path_tolerance := 0.6
@export var alternative_sites := 4
@export var minimum_kit_distance := 2.0
@export var build_triggers := 3
@export var wall_seconds := 0.65
@export var wall_ammo := 0.25
@export var precision_ammo := 0.15
@export var melee_health := 5.0
@export var supply_threshold := 0.5
@export var offer_weight := 3.0
@export var spawn_grace := 2.5
@export var distant_spawn := 18.0
@export var fast_reinforcement := 0.32
@export var reinforcement_step := 0.025
