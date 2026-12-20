extends Resource
## Survival workshop, base weapon and two upgrade tiers.
@export var arc_range := Vector3(4.0, 4.5, 5.0)
@export var arc_damage := Vector3(26.0, 34.0, 42.0)
@export var burn_damage := Vector3(5.0, 7.0, 9.0)
@export_range(1, 5) var burn_ticks := 3
@export_range(0.1, 1.0) var burn_interval := 0.38
@export_range(1, 12) var max_los_queries := 9
@export_range(1, 6) var arc_slots := 3
@export_range(0.05, 0.4) var arc_duration := 0.16
