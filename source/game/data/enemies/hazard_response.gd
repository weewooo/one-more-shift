extends Resource
## Values are in target-local seconds and true metres per second.
@export var graze_offset := 0.18
@export var contact_margin := 0.25
@export var glance_ratio := 0.48
@export var launch_threshold := 11.5
@export var secondary_lift := 3.0
@export var secondary_damage := 0.5
@export var moving_focus_ratio := 0.66
@export var recoil_time := 0.38
@export var fall_time := 0.72
@export var turn_rate := 12.0
@export var recoil_spin := 7.0
@export var max_spin := 14.0
@export var burst_distance := 28.0
@export var max_secondary_bursts := 3
@export_group("Directed throws")
@export var kick_guide_range := 13.0
@export var kick_guide_angle := 6.5  ## degrees from the intended throw, unobstructed lanes only
@export var throw_correction := 17.0
@export var cue_interval := 0.1
@export_group("Roller capture")
@export var intake_seconds := 0.36
@export var intake_speed := 5.4
@export var intake_clamp := 0.54   ## victim-local scale, can never accelerate an existing slow launch
@export var intake_bite := 0.62    ## first shear point in normalized intake time
