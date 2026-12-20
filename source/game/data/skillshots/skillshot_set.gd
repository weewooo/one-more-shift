class_name SkillshotSet
extends Resource
## The list of all awards (data/skillshots/default_skillshots.tres).

@export var defs: Array[SkillshotDef] = []


const DEFAULT_STYLE_WINDOW := 4.0
@export_group("Timing")
@export_range(0.1, 30.0) var double_kill_window := 1.5
@export_range(0.1, 30.0) var triple_kill_window := 2.5
@export_range(0.1, 30.0) var style_window := DEFAULT_STYLE_WINDOW
@export_range(0.1, 10.0) var blast_window := 0.6
@export_range(0.1, 30.0) var trap_window := 8.0
@export_group("Highlight")
@export var minimum_points := 200
@export var cooldown := 5.0
@export var duration := 0.42
@export_range(0.02, 1.0) var local_scale := 0.32
@export var sound := &"kill_confirm"
