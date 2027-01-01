extends Resource
## Rivet Arc and Furnace 8: what their hits do in every mode. Vector3 = stock gun and two refit tiers (Zombie).
@export_group("Rivet Arc")
@export var arc_range := Vector3(5.0, 5.5, 6.0)      ## m from body to body
@export var arc_damage := Vector3(26.0, 45.0, 75.0)  ## each body the current jumps to
@export_range(1, 4) var arc_jumps := 2
@export var stun := 0.9                              ## s a soldier twitches and does nothing
@export var stun_horde := 0.7                        ## the same for the infected
@export var stun_strong := 0.25                      ## share of it for the Tyrant and other strong ones
@export var stun_rest := 0.8                         ## s after it in which no new current stops him: nobody is held for good
@export_range(1, 12) var max_los_queries := 9
@export var conduct := 1.6                           ## m around the struck body in which a puddle or transformer goes live
@export_group("Furnace 8")
@export var burn_damage := Vector3(6.0, 10.0, 16.0)  ## per tick
@export_range(1, 20) var burn_ticks := 10
@export_range(0.1, 1.0) var burn_interval := 0.4
@export var touch := 1.15                            ## m between two bodies: the fire goes over
@export_range(0, 4) var spread_steps := 2            ## struck > touched > touched, then it ends
@export var spread_share := 0.6                      ## of the burning time for whoever caught it from another one
@export var burn_rest := 3.0                         ## s before somebody who burned catches it from another one again
@export_range(1, 24) var burn_slots := 8             ## bodies on fire at once by touch. A direct hit always lights
@export var corpse_time := 2.4                       ## s a dead body stays alight and dangerous for the others
@export var fuse := 1.4                              ## m from the fire to a barrel or gas tank that goes off
@export var patch_time := 1.6                        ## s of the flames where pellets hit the floor
@export var patch_reach := 0.75
@export_range(1, 12) var patch_slots := 5

func burn_seconds() -> float:
	return burn_ticks * burn_interval
