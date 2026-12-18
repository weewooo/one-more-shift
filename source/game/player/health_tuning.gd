class_name HealthTuning
extends Resource
## Player health numbers (seconds, hit points, degrees).

@export var max_health := 100.0
@export var regen_delay := 6.0          ## s without taking damage before regen starts (was 5: health came back too easily)
@export var regen_rate := 10.0          ## hp per second while regenerating (was 15)
@export var death_restart_delay := 1.2  ## s from death to scene restart
@export var debug_damage := 25.0        ## F9 self-damage

@export_group("Damage feedback")
@export var flinch_deg := 2.2           ## view kick (deg) at flinch_ref_damage, scales linearly with damage
@export var flinch_ref_damage := 25.0
@export var flinch_max_deg := 4.0
@export var flinch_roll_deg := 2.5      ## roll away from the hit side at flinch_ref_damage
@export var flinch_recovery := 10.0     ## 1/s exponential recovery
@export var flinch_shake := 0.22        ## screen-shake trauma per flinch_ref_damage

@export_group("Death camera")
@export var death_cam_time := 1.0       ## s the camera falls to the floor (UI summary follows ~1.1 s after death)
@export var death_cam_height := 0.3     ## m eye height above the feet at the end of the fall
@export var death_cam_roll_deg := 72.0  ## head lies on its side
@export var death_cam_pitch_deg := -8.0 ## final pitch (deg, negative = looking slightly down)
@export var death_slide_decel := 10.0   ## m/s^2 horizontal braking of the dead body
