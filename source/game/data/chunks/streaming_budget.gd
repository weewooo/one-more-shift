extends Resource
## Count detached room instances separately from the streamer's hard live-room bound.
## Available system RAM is sampled on the main thread. A negative value means unknown.
@export_range(0, 128) var cached_rooms := 64
@export_range(0, 128) var low_cached_rooms := 14
@export_range(0, 128) var pressure_cached_rooms := 4
@export_range(128, 4096) var pressure_mib := 768
@export_range(128, 4096) var recovery_margin_mib := 512
@export_range(1, 10) var recovery_samples := 3
@export_range(2, 32) var approach_m := 12
@export_range(0, 32) var near_bonus_m := 16

func reserve_limit(low: bool, pressure: bool) -> int:
	var limit := mini(low_cached_rooms, cached_rooms) if low else cached_rooms
	return mini(pressure_cached_rooms, limit) if pressure else limit

## Require a sustained recovery. Missing samples cannot cancel known pressure.
func recovery_count(available_mib: int, previous: int) -> int:
	return previous + 1 if available_mib >= pressure_mib + recovery_margin_mib else 0

func under_pressure(available_mib: int, previous: bool, recovered: int) -> bool:
	if available_mib < 0:
		return previous
	return recovered < recovery_samples if previous else available_mib <= pressure_mib

## Use the largest single socket bonus. Height counts, so the floor underneath
## a rooftop exit does not get the same priority as standing on its lip.
func port_bonus(distance: float, closing_speed: float, extra_m: float) -> int:
	var near := distance <= approach_m + maxf(0.0, closing_speed) * 0.85
	return ceili(maxf(extra_m, 0.0)) + (near_bonus_m if near and closing_speed >= 0.0 else 0)
