class_name ViewMotion
extends Resource
## Per-weapon tuning of the first-person procedural animation layers (RevolverView). Angles in degrees, distances in
## metres (view space: +X right, +Y up, -Z forward), springs as frequency (Hz) + damping ratio.

@export_group("Recoil")
@export var recoil_back := 2.4            ## m/s impulse along +Z (toward the camera)
@export var recoil_up := 0.3               ## m/s impulse along +Y
@export var recoil_pitch := 520.0         ## deg/s muzzle rise impulse
@export var recoil_yaw := 60.0            ## deg/s random yaw impulse (+-)
@export var recoil_roll := 140.0          ## deg/s roll impulse (sign alternates a little)
@export var recoil_ads_scale := 0.55
@export var recoil_pos_freq := 7.5
@export var recoil_pos_damp := 0.55
@export var recoil_rot_freq := 6.0
@export var recoil_rot_damp := 0.5
@export var recoil_max_rot := 45.0             ## deg clamp of the rotation spring (auto fire must not wind up)
@export var recoil_max_pos := 4.0              ## clamp of the position spring (x0.01 m)

@export_group("Idle and movement")
@export var breath_amp := Vector3(0.0012, 0.0018, 0.0)   ## m at idle; x at half rate (figure eight)
@export var breath_rate := 0.28                          ## Hz
@export var bob_amp := Vector3(0.011, 0.008, 0.004)     ## m per full walk speed: x sway, y bounce (twice per cycle), z push
@export var bob_roll := 1.4                              ## deg roll per cycle
@export var sprint_bob_scale := 1.9
@export var sway_gain := 0.55                            ## deg of lag per deg of look change (spring impulse)
@export var sway_max := 6.0                              ## deg clamp
@export var sway_freq := 4.5
@export var sway_damp := 0.62
@export var air_lag := 0.0035                            ## m per m/s of vertical velocity (gun trails the jump)
@export var air_lag_max := 0.03
@export var land_dip := 1.0                              ## scale of the landing impulse

@export_group("Poses")
@export var sprint_pos := Vector3(-0.06, -0.11, 0.04)
@export var sprint_rot := Vector3(-30.0, 34.0, 42.0)    ## pitch, yaw, roll
@export var slide_pos := Vector3(-0.045, -0.05, 0.025)
@export var slide_roll := 19.0
@export var mantle_pos := Vector3(0.04, -0.12, 0.06)
@export var mantle_rot := Vector3(-24.0, -10.0, -22.0)
@export var kick_pos := Vector3(0.035, 0.03, 0.02)       ## the body counter-turns when the leg swings
@export var kick_rot := Vector3(6.0, -8.0, -9.0)
@export var hook_pos := Vector3(0.02, -0.02, 0.015)

@export_group("Equip and inspect")
@export var draw_time := 0.32
@export var draw_pos := Vector3(0.06, -0.28, 0.06)
@export var draw_rot := Vector3(-55.0, 18.0, 35.0)
@export var inspect_time := 2.4

@export_group("Reload choreography")
@export var reload_roll := -48.0                         ## deg: weapon rolls to present the loading side
@export var reload_pitch := 10.0                         ## deg muzzle up while loading
@export var reload_pos := Vector3(-0.04, 0.03, 0.02)
@export var eject_pitch := 52.0                          ## revolver: muzzle up to dump the empties
@export var insert_push := Vector3(0.0, 0.006, -0.008)   ## m impulse per round pushed in
@export var close_flick := 900.0                         ## deg/s roll impulse when the action closes
