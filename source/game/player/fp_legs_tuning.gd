class_name FpLegsTuning
extends Resource
## Pose and look values for the first-person legs (kick + slide). Resource: game/data/default_fp_legs.tres
@export var scale := 0.68
@export var fill := 0.3                                         ## share of albedo added as emission so the legs read in shade
@export var rest_hidden := Vector3(-0.07, -1.0, -0.36)          ## below the frame
@export var slide_main := Vector3(-0.33, -0.28, -0.66)          ## front leg while sliding (camera space)
@export var slide_off := Vector3(-0.15, -0.32, -0.58)            ## second leg, a little behind and apart
@export var slide_rot_main := Vector3(14.0, 8.0, 10.0)          ## degrees: toes up, slight splay
@export var slide_rot_off := Vector3(18.0, -6.0, -6.0)
@export var slide_blend := 6.0                                  ## 1/s in/out speed of the slide pose
@export var slide_vibe := 0.004                                 ## m of ground-rumble shake while fully slid
@export var anticipation := 0.05                                ## m the boot is pulled back/down before the chamber
@export var anticipation_time := 0.045                          ## s
@export var side_sweep := 0.12                                  ## m the strike arcs in from the right (front/side kick)
@export var toe_flex := 6.0                                     ## degrees extra toe-up at full strike
@export var kick_start := Vector3(0.05, -1.0, -0.2)             ## boot position (camera space) at kick start, below the frame
@export var kick_chamber := Vector3(0.025, -0.62, -0.5)          ## knee chambered
@export var kick_strike := Vector3(0.025, -0.305, -1.05)          ## full extension (z is guarded by test_viewmodels_m5)

@export_group("Grounded gait")
@export var look_down_degrees := 38.0
@export var hip_height := 0.93
@export var crouch_hip := 0.54
@export var stance_width := 0.30
@export var plant_reach := 0.23
@export var lift_walk := 0.092
@export var lift_sprint := 0.16
@export var step_probe := 0.38
