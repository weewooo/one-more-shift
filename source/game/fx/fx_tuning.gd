class_name FxTuning
extends Resource
## Numbers for particle effects, lights and the audio mix. data/fx_tuning.tres. Particle amounts are multiplied by the
## active FxQuality.particle_scale; the budgets (slot counts, decals) live in FxQuality.

@export_group("Impacts")
@export var spark_amount := 16
@export var spark_speed := 7.0
@export var spark_life := 0.48
@export var dust_amount := 12
@export var dust_size := 0.45
@export var dust_life := 0.55
@export var splinter_amount := 10
@export var glass_amount := 14
@export var decal_size := 0.28
@export var decal_distance_fade := 40.0
@export_group("Muzzle")
@export var muzzle_light_energy := 5.0
@export var muzzle_light_range := 8.0
@export var muzzle_light_time := 0.046
@export var tracer_speed := 240.0            ## m/s of the player's own tracer (visual, the shot itself is instant)
@export var tracer_length := 5.0
@export var tracer_width := 0.022
@export var tracer_time_min := 0.045         ## s a tracer stays visible at least, for close walls
@export var impact_star_size := 1.0
@export var impact_light_energy := 1.1       ## short light where a bullet strikes something solid
@export var impact_light_range := 3.2
@export var impact_light_time := 0.07
@export var muzzle_smoke_amount := 5
@export var muzzle_smoke_life := 0.36
@export var muzzle_forward := 0.9
@export var shell_life := 1.8
@export var shell_speed := 3.2
@export_group("Explosion")
@export var fireball_amount := 7
@export var fireball_size := 4.2
@export var fireball_life := 0.57
@export var smoke_amount := 12
@export var smoke_size := 5.0
@export var smoke_life := 2.15
@export var debris_amount := 20
@export var debris_speed := 13.0
@export var blast_spark_amount := 30
@export var light_energy := 16.0
@export var light_range_scale := 2.0
@export var light_time := 0.7
@export var light_decay_power := 2.4         ## energy = e * (1 - t)^power
@export var scorch_size := 3.2
@export var shock_range := 22.0              ## screen distortion only within this many metres
@export var flicker_range := 26.0
@export var flicker_time := 0.9
@export var blast_radius := 9.0              ## used when only the group callback (no radius) tells us about a blast
@export_group("Landing / blood")
@export var landing_min_speed := 7.0
@export var landing_dust_amount := 10
@export var blood_amount := 10
@export var blood_decal_size := 0.55
@export_group("Audio")
@export var duck_db := -10.0
@export var duck_attack := 0.03
@export var duck_hold := 0.3
@export var duck_release := 1.4
# Own hits under the own gun. Light guns leave room by themselves, the values count for the heaviest ones (hit_impulse 1.8 and more).
@export var hit_delay := 0.045               ## s from the shot to the sound of the hit: the crack of the gun goes first
@export var hit_gap_db := -3.0               ## the weapon bus gives way for it. More (-9 dB for 0.13 s until 0.4) cuts the body out of every shot that hits: sniper and pump felt light
@export var hit_gap_hold := 0.06
@export var hit_heavy_db := 4.0              ## a big bullet also lands harder
@export var own_impact_delay := 0.045        ## the same for own shots into walls, plus the way there
@export var lowpass_hp := 0.4                ## health fraction below which the mix muffles
@export var lowpass_closed_hz := 1100.0
@export var lowpass_open_hz := 20500.0
@export var suppress_hold := 0.7
@export var suppress_cutoff_hz := 2400.0
@export var own_shot_open := 0.3             ## s in which the own shot is heard through suppression and low health, not as if through a wall
@export var far_layer_distance := 28.0       ## gunshots farther than this get a delayed, dull tail layer
@export var far_layer_cutoff_hz := 2800.0
@export var far_layer_db := -7.0
@export var speed_of_sound := 343.0
@export var occlusion_db := -8.0
@export var occlusion_cutoff_hz := 1500.0
