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
@export var limbs_lost_fatal := 3          ## zombies
@export var head_load := 1.5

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
@export var exit_scale := 1.35             ## exit hole of a round that passes through

@export_group("Pieces")
@export var piece_speed := 4.2
@export var piece_lift := 2.6
@export var piece_spin := 9.0
@export var chunk_seconds := 14.0
@export var chunk_speed := 4.4
@export var chunk_rays := 16               ## floor queries per tick, shared by all chunks

@export_group("Bleeding")
@export var spurts := 4                    ## stumps that pulse at the same time
@export var spurt_seconds := 6.0
@export var spurt_beat := 0.42
@export var drag_step := 0.38              ## metres between two marks of a crawling body
