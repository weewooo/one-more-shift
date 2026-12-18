class_name PushTuning
extends Resource
## Endless "Push" loop tuning (DECISIONS 2026-12-17, proposal C). Values live in game/data/push_tuning.tres.

@export var chain_step := 0.1        ## multiplier gained per scored award (chained kill / skillshot)
@export var hall_step := 0.5         ## multiplier gained per new hall reached
@export var max_mult := 8.0          ## hard cap
@export var hold_time := 4.0         ## seconds without action before the multiplier starts to drain
@export var drain_time := 0.8        ## seconds the drain takes from the current value back to x1
@export var board_size := 10         ## entries kept per leaderboard (all time and per daily seed day)
@export var board_days := 14         ## daily boards kept
