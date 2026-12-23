extends Resource
## Numbers of the networked kick, hook and hazard fights (game/net/coop_combat.gd). The feel itself stays in CombatTuning.

@export_group("Bodies")
@export var stream_every := 2              ## host ticks between two unreliable body packets while something flies (60 Hz)
@export var body_radius := 0.32
@export var body_height := 1.72
@export var rise_time := 0.55              ## s from lying to standing
@export var corpse_time := 3.0             ## s a body stays after death
@export var wake_delay := 0.9              ## s after standing up until a guard aims again
@export var gun_shove := 3.2               ## m/s a body killed by a shot leaves with
@export_group("Prediction")
@export var predict_time := 0.6            ## s the guest treats a body as hit before the host confirms it
@export var credit_time := 8.0             ## s a kill still belongs to the player who last touched the body
@export_group("Hazards in co-op rooms")
@export var traps_per_room := 3
@export var trap_kinds: Array[StringName] = [&"transformer", &"gas_tank", &"rebar", &"saw_bench", &"furnace_mouth",
	&"live_puddle", &"meat_hooks", &"forklift", &"chipper", &"shop_window"]
@export var trap_near := 1.6               ## m kept free around a guard post
@export var trap_far := 8.0                ## m from a guard post at most
@export var trap_gap := 5.0                ## m between two traps
@export var trap_exit_gap := 3.4           ## m kept free around entrance, exits and supplies
