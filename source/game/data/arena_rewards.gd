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
