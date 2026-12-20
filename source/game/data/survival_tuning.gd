extends Resource

@export var opening_quota := 4
@export var quota_step := 3
@export var quota_limit := 60
@export var opening_alive := 3
@export var gentle_rounds := 3
@export var opening_growth := 2
@export var opening_gap := 1.38
@export var opening_gap_step := 0.32
@export var early_health := 48.0
@export var health_growth := 8.0
@export var max_health := 240.0
@export var fast_health_ratio := 0.78
@export var boss_health_growth := 12.0
@export var boss_max_health := 780.0
@export var initial_speed := 3.2
@export var early_vault := 1.25
@export var warmup_rounds := 4
@export var opening_damage := 12.0
@export var active_limit := 9
@export var elite_interval := 5
@export var intro_seconds := 3.0
@export var respite_seconds := 10.0
@export var spawn_interval := 1.15
@export var minimum_interval := 0.24
@export var acceleration := 0.065
@export var speed_gain := 0.035
@export var speed_limit := 1.3
@export var damage_gain := 0.035
@export var damage_limit := 2.0
@export var normal_reward := 100
@export var elite_reward := 500
@export var ammo_scale := 0.25
@export var perk_chance := 0.012
@export var boost_seconds := 30.0
@export var tier_reward := 0.2
@export var perk_seconds := 30.0
@export var perk_radius := 1.35
@export var visible_spawn_delay := 2.0
@export var visible_spawn_distance := 18.0

@export_group("Bloom Tyrant")
@export var shock_radius := 6.5
@export var shock_windup := 1.25
@export var shock_travel := 0.62
@export var shock_recovery := 0.45
@export var shock_cooldown := 6.0
@export var shock_height := 0.62
@export var shock_damage := 28.0

@export_group("Emergency reserve")
@export var dry_seconds := 5.0
@export var rescue_interval := 22.0
@export var rescue_fraction := 0.2
@export var minimum_rounds := 2
@export var maximum_rounds := 8

@export_group("Breach")
@export var window_warning := 0.55
@export var window_reset := 2.4
@export var minimum_distance := 6.0
@export var runner_start := 3
@export var runner_every := 4
@export var runner_late := 3
@export var pack_size := 3
@export var pack_gap := 1.2
@export var interval_factor := 0.65
@export var breather_heal := 8.0
@export var breather_ceiling := 0.55

@export_group("Rewards")
@export var wallet := 200
@export var headshot_bonus := 50
@export var environmental_bonus := 75
@export var assist_reward := 40
@export var assist_window := 6.0
@export var max_ammo_chance := 0.025
@export var max_ammo_mercy := 40
@export var choice_spacing := 2.7

@export_group("Window barricades")
@export var repair_reach := 2.7
@export var repair_alignment := 0.88
@export var repair_seconds := 0.8
@export var repair_points := 10
@export var repair_cap := 60
@export var plank_delay := 0.18
@export var plank_fall := 0.48
