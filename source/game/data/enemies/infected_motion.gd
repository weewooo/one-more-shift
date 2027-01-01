extends Resource
## Tuning of the zombie motion (game/enemies/infected_anim.gd). Speeds in m/s, times in s, angles in degrees.

@export var class_from: Array[float] = [2.15, 3.45, 4.45]   ## shamble | walk | jog | sprint, between the classes of docs/MODES.md
@export var class_slack := 0.08
@export var change := 0.28           ## crossfade from one gait to the next
@export var crawl_rush_from := 1.5   ## one leg gone: above this the body bounds along on both hands
@export var size_least := 0.95       ## smallest and tallest body
@export var size_most := 1.06
@export var arm_deg := 11.0          ## personal carriage of the arms on top of the gait
@export var move_from := 0.22        ## below this the body stands
@export var limp_until := 2.3        ## a leg shot badly limps up to this speed, a faster zombie runs on it
@export var stretch := 0.14          ## a gait may play this much faster or slower than it was recorded before its partner is taken
@export var dead_arm := 0.8          ## share of hanging in a dead arm, the rest swings with the gait
@export var max_rate := 2.3
@export var follow := 22.0           ## how fast the gait follows the real speed (1/s)
@export var warp_deg := 52.0         ## the hips turn towards the travel direction by at most this
@export var fade := 0.2
@export var arm_swing: Array[float] = [0.3, 0.42, 0.5, 0.6]   ## rad to each side an arm swings at least, per class
@export var elbow_swing := 0.32      ## rad the forearm swings after it
@export var chest_swing := 0.13      ## rad to each side the shoulders turn against the hips at least
@export var head_roll := 0.05        ## rad
@export var step_jolt: Array[float] = [1.0, 1.7, 2.0, 2.2]    ## rad/s the head drops with when a foot lands
@export var loose_rate: Array[float] = [11.0, 9.5, 10.0]      ## 1/s: arms, elbows, head
@export var knee_from: Array[float] = [1.05, 0.95, 1.15, 0.0] ## rad a knee bends freely per class (0 = as recorded) ...
@export var knee_share := 0.4        ## ... and the share that is left of everything beyond it
@export var surge := 0.13            ## share by which his own pace comes and goes
@export var idle_slowest := 0.8
@export var idle_fastest := 1.2
@export var drop_time := 0.42        ## a leg is gone: from standing to the crawl
@export var act_in := 0.1
@export var act_out := 0.28
@export var hit_in := 0.035
@export var tilt_deg := 7.0          ## personal lean of the trunk and tilt of the head
@export var alert_chance := 0.55
@export var turn_from := 0.7         ## rad/s, slower turning on the spot does not step
@export var turn_nominal := 0.75     ## rad/s the turn steps were keyed for
@export var lie_time := 0.42         ## co-op bodies without a ragdoll: from the end of the death move to flat on the floor
@export var near_m := 13.0           ## full frame rate up to here
@export var mid_m := 26.0            ## every second frame up to here, beyond every fourth with fewer bones
