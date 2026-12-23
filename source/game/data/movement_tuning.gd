class_name MovementTuning
extends Resource
## Player movement numbers. Units: meters, seconds.

@export var walk_speed := 7.0
@export var sprint_speed := 10.8
@export var crouch_speed := 3.5
@export var ground_accel := 115.0     ## m/s^2 toward wish speed
@export var air_accel := 76.0        ## m/s^2, air strafe acceleration (Quake-style, toward wish dir)
@export var friction := 9.0          ## ground deceleration factor
@export var stop_speed := 1.9        ## friction floor so we actually stop
@export var sprint_carry_drag := 2.0  ## per second, only on excess speed when sprinting along the landing direction
@export var jump_velocity := 8.7     ## apex v^2/(2g) = 1.58 m: 1.2 m boxes easy, 1.8 m needs a double jump
@export var gravity := 24.0
@export var max_fall_speed := 55.0
@export var stand_height := 1.8
@export var crouch_height := 1.1
@export var stand_eye := 1.65
@export var crouch_eye := 0.95
@export var crouch_blend_speed := 9.0  ## eye/capsule ease rate
@export var coyote_time := 0.12        ## s after leaving the ground in which a jump still works
@export var jump_buffer := 0.12        ## s a jump press is remembered before landing
@export var auto_bhop := true          ## holding jump re-jumps on landing (kept; buffering means it is never required)
@export var air_speed_limit := 13.0    ## m/s: air strafing never pushes horizontal speed past this (1.2x sprint)
@export var air_steer_rate := 2.6      ## rad/s: velocity direction rotates toward wish dir in the air, speed kept

@export_group("Reload roll")
@export var roll_distance := 4.5       ## metres from rest without directional input
@export_range(0.0, 1.0) var roll_carry := 0.5  ## fraction of forward travel added to the roll
@export var roll_carry_limit := 14.0   ## m/s, caps carry from fast landings

@export_group("Slide")
@export var slide_min_speed := 8.3       ## m/s horizontal needed to start a slide (sprint is 10.8)
@export var slide_boost := 2.8           ## m/s added at slide start (once per ground contact + cooldown)
@export var slide_boost_max_speed := 14.6 ## boost never pushes speed past this
@export var slide_cooldown := 1.0        ## s after a slide start before the boost is available again
@export var slide_friction_start := 0.25 ## ground friction factor at slide start (walking is 9)
@export var slide_friction_end := 3.0    ## friction factor reached at slide_friction_ramp seconds
@export var slide_friction_ramp := 2.0
@export var slide_slope_gain := 1.3      ## multiplier on gravity-along-slope acceleration (downhill speeds up)
@export var slide_steer_rate := 1.1      ## rad/s the slide direction turns toward the wish direction
@export var slide_end_speed := 4.0       ## slide ends below this speed
@export var slide_max_time := 3.0
@export var slide_eye := 0.72            ## eye height while sliding
@export var slide_roll_deg := 3.0        ## camera lean from strafe input while sliding
@export_group("Air")
@export var air_jumps := 1               ## extra jumps in the air; refreshed on ground, wallrun, walljump
@export var double_jump_velocity := 8.0
@export var double_jump_redirect := 0.6  ## 0..1 how far horizontal velocity turns toward the wish dir on the air jump
@export_group("Wallrun")
@export var wallrun_min_speed := 6.4
@export var wallrun_max_time := 1.75
@export var wallrun_reach := 0.45        ## m from the capsule surface in which a wall is detected
@export var wallrun_gravity_start := 0.0  ## gravity scale at start, rising to _end (curve = t^2)
@export var wallrun_gravity_end := 0.35
@export var wallrun_stick := 2.0         ## m/s toward the wall so contact is kept
@export_range(0.0, 1.0) var wallrun_redirect := 0.7  ## fraction of lost speed redirected on entry
@export var wallrun_same_wall_lock := 1.2 ## s before the wall just left can be run again (cleared on landing)
@export_range(0.0, 0.25) var wallrun_contact_grace := 0.10 ## seconds to bridge seams before losing contact
@export_range(0.5, 1.0) var wallrun_match_cos := 0.985 ## normal match after network reconciliation
@export var wallrun_tilt_deg := 7.0
@export var wallrun_end_push := 1.5      ## m/s away from the wall when the run times out
@export var walljump_push := 7.6         ## m/s away from the wall
@export var walljump_up := 8.4
@export var walljump_lock := 0.5         ## s the wall jumped from cannot be re-run
@export var wall_coyote := 0.12          ## s after losing the wall in which a wall jump still works
@export_group("Mantle")
@export var mantle_max_height := 1.9
@export var mantle_min_height := 0.5
@export var vault_max_height := 1.0
@export var mantle_time := 0.32
@export var vault_time := 0.24
@export var mantle_exit_speed := 5.7     ## m/s forward after a mantle (vault keeps entry speed)
@export var mantle_reach := 0.85         ## m ahead of the capsule centre in which a ledge face is detected
@export var mantle_cooldown := 0.35
@export_group("Speed")
@export var soft_cap_speed := 16.2      ## 1.5x sprint: above this horizontal speed drag grows (no hard clamp)
@export var soft_cap_drag := 1.6         ## 1/s fraction of the excess removed per second
@export_group("Grapple")
@export var grapple_range := 45.0        ## m the hook flies before it counts as a miss
@export var hook_speed := 110.0          ## m/s hook travel (0.4 s to max range: fast but visible)
@export var rope_min_length := 2.5       ## m: reel stops here (and the rope goes slack closer than this)
@export var reel_accel := 70.0           ## m/s^2 toward the anchor while the rope is taut
@export var reel_max_speed := 13.0       ## m/s inward speed the reel adds up to (momentum already above this is kept)
@export var reel_len_rate := 14.0        ## m/s the rope length may follow the player inward (fast inward swings leave it slack)
@export var reel_ang_momentum := 0.6     ## 0..1 share of angular momentum kept when the rope shortens (real swing boost)
@export var swing_reel_share := 0.22      ## share of the reel speed left while the player swings under a high anchor
@export var swing_clearance := 2.2         ## m above the ground under which the rope pulls at full speed
@export var swing_speed_ref := 9.0        ## m/s horizontal: from here a roped move counts as a full swing
@export var swing_pump := 11.0            ## m/s^2 along the swing while the player pushes that way
@export var release_boost := 2.6          ## m/s added along the motion when a loaded rope is let go
@export var release_lift := 1.4           ## m/s added upward at the same moment (only when not diving)
@export var release_min_speed := 7.0
@export var arrive_pop := 6.5             ## m/s upward at the end of a zip, carries the player over the edge
@export var grapple_press_buffer := 0.18  ## s a press waits for a roll or mantle to end
@export var grapple_jump_boost := 5.5    ## m/s upward added when jumping off the rope in the air
@export var grapple_soft_cap := 24.0     ## soft speed cap while roped (and for grapple_cap_grace after release)
@export var grapple_cap_grace := 1.2     ## s
@export var grapple_obstruct_time := 0.15 ## s of blocked line of sight before the rope lets go
@export var grapple_min_hold := 0.06     ## s a press must last before releasing the button cancels the hook
@export var grapple_retract_time := 0.12 ## s the loose hook takes to snap back after a miss/detach
@export var grapple_roll_deg := 4.0      ## camera roll into the swing (scaled by the motion setting)
@export_group("Footsteps")
@export_range(0.1, 5.0) var step_walk := 1.9       ## metres per footfall, shared with the camera
@export_range(0.1, 5.0) var step_sprint := 2.5
@export_range(0.1, 5.0) var step_crouch := 1.5
@export_group("Camera")
@export var bob_amount := 0.022          ## m vertical eye bob at sprint
@export var landing_dip := 0.07          ## m dip for a hard landing
@export var air_fov_limit := 1.9          ## speed FOV may grow to this multiple in the air (swings)
@export var speed_fov_deg := 6.0         ## extra FOV at soft_cap_speed (setting speed_fov)
@export_group("Gamepad look")
@export var pad_yaw_deg := 210.0         ## deg/s at full right-stick deflection (x setting pad_sensitivity)
@export var pad_pitch_deg := 150.0       ## deg/s vertical
@export var pad_deadzone := 0.14         ## radial deadzone of the look stick
@export var pad_curve := 2.0             ## response exponent: fine aim near centre, fast turns at the edge
@export var pad_edge_boost := 1.6        ## extra turn rate reached after holding the stick at the edge
@export var pad_edge_time := 0.35        ## s at the edge to reach the full boost
@export_group("Landing")
@export var landing_min_speed := 4.0     ## m/s fall speed below which nothing is felt or emitted
@export var landing_full_speed := 20.0   ## m/s fall speed that gives the full dip
@export var landing_curve := 1.6         ## exponent: >1 keeps small drops subtle, big drops heavy
@export var landing_hand_dip := 0.085    ## m the viewmodel drops on a full landing
@export var landing_heavy_strength := 0.55 ## 0..1 strength that adds the heavy landing layer
@export_group("Viewmodel feel")
@export var view_sway_gain := 7.0        ## spring impulse (m/s) per radian of look change per frame
@export var view_inertia := 0.0022       ## m of viewmodel lag per m/s of player velocity (camera space)
@export var view_inertia_max := 0.035    ## m clamp of that lag
@export var view_inertia_rate := 10.0    ## 1/s smoothing of the lag
@export var view_pose_rate := 9.0        ## 1/s blend into sprint/slide/wallrun poses
@export var view_sprint_pos := Vector3(-0.06, -0.045, 0.03)
@export var view_sprint_rot := Vector3(-0.22, 0.42, 0.28)   ## pitch, yaw, roll (rad)
@export var view_slide_pos := Vector3(0.03, -0.07, 0.02)
@export var view_slide_roll := 0.35      ## rad of weapon lean into the slide
@export var view_wall_shift := 0.09      ## m the weapon moves away from the wall side
@export var view_wall_roll := 0.3        ## rad of weapon roll away from the wall
