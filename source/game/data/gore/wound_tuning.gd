class_name WoundTuning
extends Resource
## Every number of the wound system. Loads are weapon damage (before armour), limits scale with EnemyConfig.trauma_threshold.

@export_group("Limits")
@export var zone_limit := {&"head": 0.9, &"torso": 1.6, &"arm_l": 1.0, &"arm_r": 1.0, &"leg_l": 1.0, &"leg_r": 1.0}
@export var health_reference := 85.0       ## a body with more health has proportionally tougher limbs
@export var toughness_max := 3.0
@export var stage_two := 0.35              ## share of the zone limit
@export var stage_three := 0.8
@export var torso_destroyed := 2.2
@export var limbs_lost_fatal := 4
@export var head_load := 1.5

@export_group("Limbs")                     ## rules in docs/MODES.md, state machine in game/enemies/enemy_injury.gd
@export var limb_pool := {&"foot": 0.35, &"thigh": 0.50, &"arm": 0.30}   ## share of full health; foot = foot and lower leg
@export var human_arm_pool := 0.40
@export var boss_pool := 2.0               ## the Tyrant's limbs hold twice as long
@export var limb_health := 0.5             ## share of limb damage that also counts against health
@export var limb_open := 0.5               ## share of the pool from which the wound shows
@export var limb_bone := 0.8
@export var limb_weapon := {&"sniper": 2.0, &"dmr": 2.0, &"revolver": 2.0, &"lmg": 1.2}
@export var limb_pellets := 1.5            ## shotguns, only within limb_close
@export var limb_close := 8.0
@export var limb_blunt := 0.25             ## pool share of a kick or fall. Never severs, like fire and current
@export var limb_blunt_cap := 0.95
@export var blast_leg_reach := 3.0         ## m from the blast to the feet: the nearer leg is gone
@export var blast_both_reach := 1.5        ## both legs are gone
@export var foot_line := 0.72              ## share of the shin from which a hit takes only the foot

@export_group("Maimed")
@export var maimed_seconds := 25.0         ## s from the first lost limb until he has bled out, everybody but the bosses

@export_group("Maimed zombies")
@export var limp_share := 0.55             ## speed on one foot and a stump
@export var crawl_share: Array[float] = [1.0, 0.45, 0.25]   ## speed with 0, 1, 2 legs lost
@export var crawl_damage := 0.5
@export var one_arm_time := 1.4            ## one arm: every attack takes this much longer
@export var bite_reach := 0.8
@export var bite_windup := 1.2
@export var bite_damage := 0.6
@export var bite_tear := 3.0               ## boards take this much longer without hands
@export var maimed_outside := 6            ## this many stand outside the alive cap, the oldest beyond bleeds out

@export_group("Maimed humans")
@export var human_limp_share := 0.4
@export var limp_accuracy := 0.6
@export var sidearm_accuracy := 0.5
@export var sidearm_rate := 0.5
@export var one_hand_spread := 2.5
@export var one_hand_bursts := 4           ## no hand to reload with: after these bursts he draws the sidearm
@export var prone_accuracy := 0.6
@export var prone_speed := 1.0
@export var armless_crawl := 0.45          ## without arms only the hips and a leg push, for zombies and humans
@export var prone_cover := 8.0             ## m he drags himself to cover at most

@export_group("Kinds")
@export var load_mult := {&"puncture": 1.0, &"bullet": 1.0, &"tear": 1.3, &"blast": 1.6, &"crush": 1.2, &"slice": 2.0, &"impale": 1.4, &"burn": 0.8, &"shock": 0.6}
@export var sever_at := {&"puncture": 2.0, &"bullet": 1.9, &"tear": 1.2, &"blast": 1.0, &"slice": 0.8}   ## missing = never severs
@export var least_stage := {&"puncture": 2, &"impale": 3, &"slice": 2, &"tear": 2}
@export var most_stage := {&"burn": 2, &"shock": 1}
@export var hazard_load := 90.0            ## traps kill by script, so their damage number says nothing about the wound
@export var blunt_share := 0.35           ## kicks and falls
@export var full_force := 110.0           ## load of a hit with full stagger force

@export_group("Shape")
@export var kind_radius := {&"puncture": 0.72, &"bullet": 0.85, &"tear": 1.5, &"blast": 1.45, &"crush": 1.2, &"slice": 1.2, &"impale": 0.95, &"burn": 1.9, &"shock": 1.1}
@export var zone_radius := {&"head": 0.050, &"torso": 0.072, &"arm_l": 0.036, &"arm_r": 0.036, &"leg_l": 0.052, &"leg_r": 0.052}
@export var radius_cap := {&"head": 0.085, &"torso": 0.165, &"arm_l": 0.062, &"arm_r": 0.062, &"leg_l": 0.090, &"leg_r": 0.090}
@export var radius_start := 0.65
@export var radius_growth := 0.55
@export var merge_reach := 1.25            ## a hit within this many radii widens the old hole

@export_group("Bullets")                    ## owner, 2026-12-23: a realistic bullet wound, no skeleton. Picture only, the rules above stay
@export var shot_radius := {&"pistol": 0.013, &"smg": 0.013, &"midge": 0.013, &"tacker": 0.014, &"ar": 0.015, &"carbine": 0.015, &"lmg": 0.017, &"dmr": 0.018, &"revolver": 0.019}
@export var shot_plain := 0.015            ## any other gun, and hits a guest only knows by kind
@export var pellet_radius := 0.010
@export var flesh_guns: Array[StringName] = [&"sniper", &"ridgeback"]     ## a hole in front, torn flesh where the round leaves
@export var flesh_exit := 0.034
@export var flesh_entry := 0.019
@export var flesh_force := 0.45            ## a shotgun hit weaker than this leaves single pellet holes
@export var flesh_cap := {&"head": 0.042, &"torso": 0.048, &"arm_l": 0.034, &"arm_r": 0.034, &"leg_l": 0.042, &"leg_r": 0.042}
@export var gun_kinds: Array[StringName] = [&"bullet", &"puncture", &"tear"]      ## a deadly shot leaves the head on the body, with a hole and a torn exit
@export var open_kinds: Array[StringName] = [&"blast", &"slice", &"crush"]   ## shredder, saw, press, grenade: bone and open body

@export_group("Marks")                      ## what a player still sees at 15 m: the red on the cloth, on the hands and on the way
@export var soak_seconds := 7.0            ## until the mark around a wound has soaked as far as it goes
@export var hand_reach := 0.19             ## m from the palm to the wound: the hand gets bloody
@export var graze_depth := 0.75            ## way through the body below this share of the part's radius = only a graze
@export var graze_blood := 0.40            ## share of cloud, drops and stains
@export var graze_soak := 0.55             ## share of the mark on the cloth
@export var leaks := 6                     ## wounded who drip at the same time
@export var leak_times: Array[float] = [0.35, 0.65, 1.0, 1.5, 2.2, 3.2]   ## s after the hit
@export var leak_step := 0.35              ## m to the last spot, closer ones only drip

@export_group("Pieces")
@export var piece_speed := 4.2
@export var piece_lift := 2.6
@export var piece_spin := 9.0
@export var piece_seconds := 40.0          ## a lost limb stays lying this long, unless newer ones need its place
@export var chunk_seconds := 14.0
@export var chunk_speed := 4.4
@export var chunk_rays := 16               ## floor queries per tick, shared by all chunks

@export_group("Bleeding")
@export var spurts := 4                    ## stumps that pulse at the same time
@export var spurt_seconds := 6.0
@export var spurt_beat := 0.42
@export var spurt_dead := 1.3              ## s a stump still pulses after death
@export var artery_jets := 3               ## arteries that spurt at the same time, a new one waits for nobody
@export var artery_chance := 0.35          ## upper arm, inner thigh, groin
@export var artery_neck_chance := 0.65
@export var artery_beat := 0.46            ## 3 to 5 beats, about 2 s
@export var artery_open := 0.20            ## s of a beat in which blood really runs
@export var artery_speed := 2.3            ## m/s at the first beat. Close to the body, never a fountain
@export var artery_dead := 0.6
@export var drag_step := 0.38              ## metres between two marks of a crawling body
