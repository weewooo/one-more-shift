extends RefCounted
## Pure camera math for CameraRig (gamepad stick curve, damage flinch, death fall). No nodes, no autoloads, so the headless
## unit runner can load it (CameraRig itself reads the GameSettings autoload). Use via preload("look_math.gd").

## Stick response: radial deadzone already removed (0..1 magnitude), then magnitude^curve keeps small deflections precise.
static func pad_response(stick: Vector2, curve: float) -> Vector2:
	var m := minf(stick.length(), 1.0)
	if m <= 0.0001:
		return Vector2.ZERO
	return stick / stick.length() * pow(m, curve)

## World point the damage came from (shooter, origin/source_pos, or back along dir), or null.
static func damage_source(info: Dictionary, victim: Vector3) -> Variant:
	var sh: Variant = info.get("shooter")
	if sh is Node3D and is_instance_valid(sh):
		return (sh as Node3D).global_position
	for key in ["origin", "source_pos"]:
		if info.get(key) is Vector3:
			return info[key]
	if info.get("dir") is Vector3 and (info["dir"] as Vector3).length_squared() > 0.0001:
		return victim - (info["dir"] as Vector3).normalized() * 8.0
	return null

## Flinch (pitch, yaw, roll) radians for a hit from local direction `local_dir` (camera space, -z forward). The view jerks
## toward the source side and up a little, rolling with the hit.
static func flinch_for(amount: float, local_dir: Vector3, t: HealthTuning) -> Vector3:
	var k := clampf(amount / maxf(t.flinch_ref_damage, 0.01), 0.2, t.flinch_max_deg / maxf(t.flinch_deg, 0.01))
	var side := clampf(local_dir.x, -1.0, 1.0)
	var deg := t.flinch_deg * k
	return Vector3(deg_to_rad(deg * 0.6), deg_to_rad(-deg * side), deg_to_rad(t.flinch_roll_deg * k * side))

## Fall progress after `elapsed` of `duration`: x = height (accelerating like a fall), y = rotation (eased). 0..1 each.
static func death_curve(elapsed: float, duration: float) -> Vector2:
	var u := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	return Vector2(u * u, u * u * (3.0 - 2.0 * u))
