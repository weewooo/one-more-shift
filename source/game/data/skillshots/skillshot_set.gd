class_name SkillshotSet
extends Resource
## The list of all awards (data/skillshots/default_skillshots.tres).

@export var defs: Array[SkillshotDef] = []


@export_group("Timing")
@export_range(0.1, 10.0) var blast_window := 0.6
@export_range(0.1, 30.0) var trap_window := 8.0
@export_group("Highlight")
@export var minimum_points := 200
@export var cooldown := 5.0
@export var duration := 0.42
@export_range(0.02, 1.0) var local_scale := 0.32
@export var sound := &"kill_confirm"
