extends Resource
## Tuning of the zombie motion (game/enemies/infected_anim.gd). Speeds in m/s, times in s, angles in degrees.

@export var class_from: Array[float] = [2.15, 3.47, 4.95]   ## shamble | walk | jog | sprint, between the classes of docs/MODES.md
@export var class_slack := 0.08
@export var change := 0.22           ## crossfade from one gait to the next
@export var crawl_rush_from := 1.5   ## one leg gone: above this the body bounds along on both hands
@export var size_least := 0.95       ## smallest and tallest body
@export var size_most := 1.06
@export var arm_deg := 11.0          ## personal carriage of the arms on top of the gait
@export var move_from := 0.22        ## below this the body stands
@export var hop_until := 1.5         ## a leg shot to the bone hops up to this speed, above it drags
@export var max_rate := 2.3
@export var follow := 22.0           ## how fast the gait follows the real speed (1/s)
@export var warp_deg := 52.0         ## the hips turn towards the travel direction by at most this
@export var fade := 0.2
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
