class_name EnemyBrain
extends RefCounted
## Pure decision logic of a human enemy (no nodes, headless testable). The body feeds it what it perceives each tick;
## the brain answers with a state and a few flags. States: IDLE -> ALERT (reaction delay) -> ENGAGE -> COVER (hurt) / FLANK
## (occasionally) -> SEARCH (lost the player) -> IDLE.

enum State { IDLE, ALERT, ENGAGE, COVER, FLANK, SEARCH }

var cfg: EnemyConfig
var rng := RandomNumberGenerator.new()
var state := State.IDLE
var time_in_state := 0.0
var reaction_left := 0.0
var since_seen := 999.0
var engaged_time := 0.0          ## continuous time in ENGAGE with the player visible (drives the tightening spread)
var last_known := Vector3.ZERO
# Sight, sound and the target of an investigation are separate. A report
# must never become permission to shoot or set a grenade aim point.
var last_seen := Vector3.ZERO
var last_heard := Vector3.ZERO
var heard_age := INF
var heard_weight := 0.0
var seen_once := false
var visible_velocity := Vector3.ZERO
var _seen_health := -1.0
var healing_window := 0.0
var opening_window := 0.0        ## s left of a push because the player was seen reloading
var _reload_seen := 0.0
var air_threat := false          ## the player is in the air: high posts are worth more
var shielded := false            ## walks behind a shield instead of taking cover
var on_route := false            ## the body is walking a chosen flank route
var escape_dir := Vector3.ZERO   ## where the player was heading when he slipped out of sight
var just_spotted := false        ## true for one tick when the enemy notices the player (bark hook)
var cover_cd := 0.0
var flank_timer := 0.0
var state_timer := 0.0           ## COVER / FLANK / SEARCH duration left
var order := 0                   ## SquadBoard.Order from the room blackboard (0 = none)
var ducking := false             ## short forced cover after a projectile warning
var aware := false               ## has fought the player this life: all-round alertness nearby, guards instead of patrolling

func _init(config: EnemyConfig = null, seed_value := 0) -> void:
	cfg = config if config != null else EnemyConfig.new()
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	flank_timer = cfg.flank_interval * rng.randf_range(0.6, 1.2)

## Recent contact widens peripheral awareness without tracking a player directly behind us.
func view_cone(dist: float) -> float:
	if dist <= cfg.notice_radius:
		return 360.0
	if dist <= cfg.peripheral_range:
		return maxf(240.0 if aware else cfg.fov_deg, cfg.peripheral_fov_deg)
	return cfg.fov_deg

## Pure perception: inside range, inside the horizontal view cone, and not blocked.
static func can_see(eye: Vector3, forward: Vector3, target: Vector3, fov_deg: float, range_m: float, los_clear: bool) -> bool:
	if not los_clear:
		return false
	var to := target - eye
	var d := to.length()
	if d > range_m:
		return false
	if d < 0.5:
		return true
	var f := Vector3(forward.x, 0.0, forward.z)
	var t := Vector3(to.x, 0.0, to.z)
	if f.length() < 0.001 or t.length() < 0.001:
		return true
	return rad_to_deg(f.angle_to(t)) <= fov_deg * 0.5

## Advance by `dt` (already scaled by the enemy's own LocalTime). `sees` = can_see() this tick.
func tick(dt: float, sees: bool, player_pos: Vector3, health_frac: float) -> void:
	just_spotted = false
	heard_age += dt
	healing_window = maxf(0.0, healing_window - dt)
	opening_window = maxf(0.0, opening_window - dt)
	time_in_state += dt
	cover_cd = maxf(0.0, cover_cd - dt)
	# Cover and projectile warnings can interrupt ALERT. The reaction delay must still expire.
	reaction_left = maxf(0.0, reaction_left - dt)
	if sees:
		if cfg.melee_range <= 0.0 and seen_once and since_seen <= 0.0 and dt > 0.0:
			var delta := (player_pos - last_seen).slide(Vector3.UP)
			# Reject teleports, and smooth footstep jitter without changing weapon aim.
			var reach := 45.0 * dt
			if delta.length_squared() <= reach * reach:
				visible_velocity = visible_velocity.lerp(delta / dt, 1.0 - exp(-10.0 * dt))
			else:
				visible_velocity = Vector3.ZERO
		last_seen = player_pos
		seen_once = true
		heard_age = INF
		if since_seen > cfg.reaction_max and (state == State.ENGAGE or state == State.FLANK or state == State.COVER):
			reaction_left = cfg.reaction_for(rng.randf()) * (1.0 if since_seen >= cfg.lose_sight_time else 0.5)
		since_seen = 0.0
		last_known = player_pos
	else:
		if since_seen <= 0.0 and visible_velocity.length() > 1.0:
			escape_dir = visible_velocity.normalized()
		since_seen += dt
		visible_velocity = Vector3.ZERO
		_reload_seen = 0.0
		_seen_health = -1.0
		healing_window = 0.0
		engaged_time = maxf(0.0, engaged_time - dt * 2.0)
	# Only plan a flank against a visible target. Break off if contact goes stale or we need cover.
	if state == State.ENGAGE or state == State.FLANK:
		# A flank route leaves sight on purpose, and the suppressor watches the corner for longer.
		if not (state == State.FLANK and on_route) and since_seen > patience():
			_go(State.SEARCH)
			return
		var guard := order == SquadBoard.Order.SUPPRESS and not sees and since_seen > 0.65 and not can_suppress()
		# After a first burst, ranged defenders seek a screen while their lead takes the angle.
		var pressure := sees and state == State.ENGAGE and order != SquadBoard.Order.FLANK \
				and time_in_state >= (2.1 if order == SquadBoard.Order.SUPPRESS else 2.85)
		if not shielded and cfg.melee_range <= 0 and (guard or pressure or health_frac <= cfg.cover_health_frac) and cover_cd <= 0.0:
			_go(State.COVER)
			return
	match state:
		State.IDLE:
			if sees:
				_alert(true)
		State.ALERT:
			if reaction_left <= 0.0:
				_go(State.ENGAGE if since_seen < 1.5 else State.SEARCH)
		State.ENGAGE:
			if not sees:
				# The player hides: that is when somebody has to go around. Only the last sighting is known.
				if order == SquadBoard.Order.FLANK and cfg.melee_range <= 0.0 and seen_once and since_seen > cfg.reaction_max:
					flank_timer -= dt
					if flank_timer <= 0.0:
						flank_timer = cfg.flank_interval * rng.randf_range(0.8, 1.3)
						_go(State.FLANK)
				return
			engaged_time = minf(cfg.spread_tighten_time, engaged_time + dt)
			flank_timer -= dt
			if cfg.melee_range <= 0.0 and flank_timer <= 0.0 and order in [SquadBoard.Order.NONE, SquadBoard.Order.FLANK] \
					and cfg.role not in [&"heavy", &"marksman", &"rusher", &"sentinel"]:
				flank_timer = cfg.flank_interval * rng.randf_range(0.8, 1.3)
				if order == SquadBoard.Order.FLANK or rng.randf() < cfg.aggression * 0.8:
					_go(State.FLANK)
		State.COVER:
			state_timer -= dt
			# Bold roles leave cover for a reloading player, unless they are badly hurt, pinned or falling back.
			if opening_window > 0.0 and pushing() and not ducking and health_frac > 0.4 \
					and order not in [SquadBoard.Order.RETREAT, SquadBoard.Order.SUPPRESS]:
				_go(State.ENGAGE)
				return
			# A long approach can outlast the sighting. Do not keep leaning out at an empty lane.
			if not ducking and since_seen >= cfg.lose_sight_time and time_in_state >= cfg.lose_sight_time:
				cover_cd = cfg.cover_cooldown
				_go(State.SEARCH)
				return
			if state_timer <= 0.0:
				cover_cd = cfg.cover_cooldown
				_go(State.SEARCH if since_seen >= cfg.lose_sight_time else State.ENGAGE)
		State.FLANK:
			state_timer -= dt
			if state_timer <= 0.0:
				_go(State.ENGAGE if since_seen <= cfg.lose_sight_time else State.SEARCH)
		State.SEARCH:
			state_timer -= dt
			if sees:
				_alert(not aware)
			elif state_timer <= 0.0:
				_go(State.IDLE)

func rebase_world(d: Vector3) -> void:
	last_known -= d
	last_seen -= d
	last_heard -= d

## A pair of uninterrupted visual samples is required before reacting to healing.
func observe_health(value: float) -> void:
	if since_seen > 0.0 or not seen_once or cfg.melee_range > 0.0:
		return
	if _seen_health > 0.0 and value > _seen_health:
		healing_window = cfg.reaction_max + cfg.reaction_min
	_seen_health = value

## Small angular correction to the normal region spring. The legs keep
## travelling as the upper body recoils. Actual connected pellets determine
## whether a shotgun hit moves both shoulders or only grazes a single limb.
func balance_shift(info: Dictionary, stride: Vector3, shot: Vector3, health: float) -> Vector3:
	if not info.get("weapon") is WeaponDef or info.get("helmet", false) or info.get("armor", false):
		return Vector3.ZERO
	var weapon := info.weapon as WeaponDef
	var force := clampf(float(info.get("impulse", weapon.hit_impulse)), 0.0, 2.5)
	if weapon.pellets > 1:
		var hits := int(info.get("pellet_hits", 1))
		force *= lerpf(0.45, 1.25, clampf(float(hits) / maxi(1, weapon.knock_pellets), 0.0, 1.0))
	var injury := 1.0 - clampf(health, 0.0, 1.0)
	var running := stride.slide(Vector3.UP).limit_length(cfg.run_speed) / maxf(cfg.run_speed, 0.1)
	var pitch := shot.z * 0.08 + running.z * 0.14
	var roll := shot.x * 0.08 + running.x * 0.14
	var twist := running.cross(shot).y * 0.12
	return (Vector3(pitch, twist, roll) * force * (1.0 + injury * 0.45)).limit_length(0.38)

## Seconds without sight before the hunt starts.
func patience() -> float:
	return maxf(cfg.lose_sight_time, cfg.suppress_time) if order == SquadBoard.Order.SUPPRESS and can_suppress() else cfg.lose_sight_time

## A reload seen for a full reaction delay is an opening to push.
func observe_reload(active: bool, dt: float) -> void:
	if not active or since_seen > 0.0:
		_reload_seen = 0.0
		return
	_reload_seen += dt
	if _reload_seen >= cfg.reaction_min:
		opening_window = 1.2

## Bold roles take the opening. Holders keep the lane.
func pushing() -> bool:
	return healing_window > 0.0 or (opening_window > 0.0 and cfg.aggression >= 0.4)

func can_suppress() -> bool:
	return cfg.suppress_time > 0.0 and cfg.weapon in [&"ar", &"smg", &"lmg", &"carbine"]

## Fire at the place where the player vanished: only from memory, only for the suppressor, never once he is visible again.
func wants_suppress(sees: bool) -> bool:
	return can_suppress() and not sees and seen_once and order == SquadBoard.Order.SUPPRESS and not ducking \
			and reaction_left <= 0.0 and since_seen >= 0.35 and since_seen < cfg.suppress_time \
			and (state == State.ENGAGE or state == State.COVER)

## Where searcher `slot` looks on its `leg`-th stop. The first one checks the last known position, the rest fan out
## around it, ahead of the direction the player was last seen moving in.
func search_leg(slot: int, leg: int, from: Vector3) -> Vector3:
	var base := search_point()
	if slot + leg == 0:
		return base
	var ahead := escape_dir
	if ahead.is_zero_approx():
		ahead = (base - from).slide(Vector3.UP).normalized()
	var turn: float = [0.0, 0.9, -0.9, 1.9, -1.9][(slot + leg * 2) % 5]
	return base + ahead.rotated(Vector3.UP, turn) * cfg.search_spread * (1.0 + 0.45 * leg)

## Where a body in free flight comes down, at most `limit` s ahead. Used to cut off a swinger, never to shoot at him.
static func landing(from: Vector3, vel: Vector3, floor_y: float, gravity := 20.0, limit := 1.8) -> Vector3:
	var h := maxf(0.0, from.y - floor_y)
	var t := minf(limit, (vel.y + sqrt(maxf(0.0, vel.y * vel.y + 2.0 * gravity * h))) / gravity)
	return Vector3(from.x + vel.x * t, floor_y, from.z + vel.z * t)

## Sideways step out of the line player -> enemy -> trap. Zero when the trap is not right behind the enemy.
static func lane_exit(player: Vector3, me: Vector3, zone: AABB) -> Vector3:
	var line := (me - player).slide(Vector3.UP)
	var box := zone.grow(0.3)
	var length := line.length()
	if length < 0.5 or me.y > box.end.y or me.y + 1.8 < box.position.y:
		return Vector3.ZERO
	var dir := line / length
	var chest := Vector3(me.x, clampf(me.y + 1.0, box.position.y, box.end.y), me.z)
	if box.intersects_segment(chest, chest + dir * 7.0) == null:
		return Vector3.ZERO
	var across := dir.cross(Vector3.UP)
	return across if (me - zone.get_center()).dot(across) >= 0.0 else -across

func closing_speed(origin: Vector3) -> float:
	return visible_velocity.dot((origin - last_seen).slide(Vector3.UP).normalized())

## Confidence fades while an investigator moves. Repeated fire from the same
## doorway refreshes the clue without resetting the turn delay on every shot.
func clue(point: Vector3, weight: float) -> bool:
	if not point.is_finite() or weight <= 0.0 or since_seen <= 0.0:
		return false
	var current := heard_weight * (1.0 - clampf(heard_age / maxf(cfg.search_time, 0.01), 0.0, 1.0))
	if weight < current:
		return false
	last_heard = point
	heard_age = 0.0
	heard_weight = weight
	if state == State.IDLE:
		last_known = point
		_go(State.SEARCH)
	elif state == State.SEARCH:
		state_timer = cfg.search_time
		if not seen_once:
			last_known = point
	return true

func search_point() -> Vector3:
	if cfg.melee_range <= 0.0 and heard_age < minf(since_seen, cfg.search_time) and since_seen >= cfg.reaction_max:
		return last_heard
	return last_known

## Sounds supply one position, never a live reference to an unseen player.
func hear(point: Vector3, danger: bool) -> void:
	if danger and cover_cd <= 0.0 and state != State.COVER:
		if since_seen > 0.5:
			last_known = point
		_go(State.COVER)
	elif state == State.IDLE or state == State.SEARCH:
		last_known = point
		_go(State.SEARCH)

## Heard gunfire gives a search area. Never pass a moving, occluded target to navigation.
static func heard_origin(point: Vector3) -> Vector3:
	return point.snapped(Vector3(2.5, 1.5, 2.5))

## Let the target escape a corner before following. An investigator reacting to a sound
## pauses briefly too, so the turn and the movement are separate, readable actions.
func ready_to_pursue() -> bool:
	if state == State.SEARCH:
		return time_in_state >= 0.28
	if cfg.role == &"sentinel":
		return false  # Hold the last sightline until contact expires and SEARCH starts.
	var delay := lerpf(0.62, 0.28, cfg.aggression)
	if cfg.role in [&"marksman", &"heavy"]:
		delay += 0.48
	return since_seen >= delay and reaction_left <= 0.0

## Rank side lanes in metres of travel. A different level counts only when the route
## opens a genuinely new line. An arbitrary point directly above the target is not a flank.
func angle_cost(origin: Vector3, point: Vector3, flank: bool) -> float:
	var here := (origin - last_known).slide(Vector3.UP)
	var there := (point - last_known).slide(Vector3.UP)
	var height := point.y - origin.y
	var distance := point.distance_to(last_known)
	if distance < cfg.preferred_min or distance > cfg.preferred_max + (4.0 if flank else 0.0):
		return INF
	var angle := rad_to_deg(here.angle_to(there)) if here.length() > 0.5 and there.length() > 0.5 else 0.0
	var lateral := absf(there.dot(here.normalized().cross(Vector3.UP)))
	if flank and (lateral < 2.75 or angle < 24.0 or angle > 135.0):
		return INF
	var change := minf(82.0, angle) * (0.088 if flank else 0.026)
	# The height of a flying player says nothing about his ground, so any roof above our own floor counts.
	var elevated := height > 1.45 and (air_threat or (point.y - last_known.y >= 1.0 and point.y - last_known.y <= 7.5))
	if elevated:
		change += (3.9 if cfg.role in [&"flanker", &"marksman"] else 2.2) * (1.8 if air_threat else 1.0)
	return origin.distance_to(point) * 0.42 + cover_range_cost(distance, here.length()) - change

## The caller supplies only the hit direction or a previously observed position.
func notify_hurt(player_pos: Vector3, health_frac: float) -> void:
	last_known = player_pos
	if state == State.IDLE or state == State.SEARCH:
		_alert(true)
	elif not shielded and cfg.melee_range <= 0 and state in [State.ENGAGE, State.FLANK] and cover_cd <= 0.0 \
			and health_frac <= maxf(0.76, cfg.cover_health_frac):
		_go(State.COVER)

## Back to a clean idle (after a getup, or when reused).
func reset() -> void:
	state = State.IDLE
	time_in_state = 0.0
	since_seen = 999.0
	engaged_time = 0.0
	reaction_left = 0.0
	state_timer = 0.0
	just_spotted = false
	ducking = false
	aware = false
	seen_once = false
	heard_age = INF
	heard_weight = 0.0
	visible_velocity = Vector3.ZERO
	_seen_health = -1.0
	healing_window = 0.0
	opening_window = 0.0
	_reload_seen = 0.0
	escape_dir = Vector3.ZERO

## Cost in metres added to the travel distance to a viable, unclaimed cover point.
func cover_range_cost(distance: float, current: float) -> float:
	var middle := (cfg.preferred_min + cfg.preferred_max) * 0.5
	match cfg.role:
		&"marksman":
			# Give ground when rushed. Do not trade a firing lane for a nearer exposed angle.
			return absf(distance - middle) * 0.3 + maxf(0.0, cfg.preferred_min - distance) * 2.0
		&"heavy":
			# Anchor the current line rather than crossing the room for an ideal firing distance.
			return absf(distance - clampf(current, cfg.preferred_min, cfg.preferred_max)) * 0.75
		&"flanker":
			# Prefer lateral cover that keeps the target within SMG range.
			return absf(distance - middle) * 0.3 + maxf(0.0, distance - cfg.preferred_max)
	return absf(distance - middle) * 0.3

func is_hostile() -> bool:
	return state == State.ALERT or state == State.ENGAGE or state == State.COVER or state == State.FLANK

## A Sentinel breaks contact after a completed burst. Interrupted shots never force a retreat.
func after_burst() -> void:
	if cfg.role == &"sentinel" and state == State.ENGAGE and cover_cd <= 0.0:
		_go(State.COVER)

## An actual current sighting, clear muzzle and completed reaction are required for every burst.
func wants_fire(sees: bool) -> bool:
	return cfg.melee_range <= 0.0 and sees and not ducking and reaction_left <= 0.0 and since_seen <= 0.0 \
			and (state == State.ENGAGE or state == State.FLANK or state == State.COVER)

func _alert(first: bool) -> void:
	reaction_left = cfg.reaction_for(rng.randf()) * (1.0 if first else 0.5)
	just_spotted = first
	engaged_time = 0.0
	_go(State.ALERT)

func _go(s: State) -> void:
	if s == State.ENGAGE or s == State.ALERT or s == State.COVER or s == State.FLANK:
		aware = true
	state = s
	ducking = false
	time_in_state = 0.0
	match s:
		State.COVER:
			state_timer = rng.randf_range(cfg.cover_time_min, cfg.cover_time_max)
		State.FLANK:
			state_timer = rng.randf_range(5.0, 8.0)
			if cfg.role == &"flanker":
				# The first dash commits to movement before the SMG can open up.
				reaction_left = maxf(reaction_left, cfg.reaction_max)
		State.SEARCH:
			state_timer = cfg.search_time

## New squad order. FLANK is acted on from ENGAGE (after a short grace so the flank is not instant); RETREAT drops straight
## into a long cover phase that ignores the cover cooldown.
func apply_order(o: int) -> void:
	if o == order:
		return
	order = o
	if o == SquadBoard.Order.RETREAT and (state == State.ENGAGE or state == State.FLANK or state == State.ALERT):
		_go(State.COVER)
		state_timer = rng.randf_range(5.0, 7.5)
	elif o == SquadBoard.Order.SUPPRESS and state == State.FLANK:
		_go(State.ENGAGE)
	elif o == SquadBoard.Order.FLANK:
		flank_timer = clampf(flank_timer, cfg.reaction_min, lerpf(1.14, 0.78, cfg.aggression))

## Sustained near misses interrupt flanks and exposed peeks, even before a hit.
## Use only the estimated sound origin when the last confirmed sighting has gone stale.
func on_pressure(react: EnemyReact, estimate: Vector3) -> bool:
	if cfg.melee_range > 0.0 or not is_hostile() or ducking or not react.wants_duck():
		return false
	duck(estimate)
	return true

## A fast projectile is coming: hunker down for a moment (fair warning, no cooldown).
func duck(point: Vector3) -> void:
	if ducking:
		return
	if since_seen > 0.5:
		last_known = point
	if state != State.COVER:
		_go(State.COVER)
	state_timer = 1.4
	ducking = true

## Near-miss strength 0..1 of a shot travelling from `from` to `to` past `target` (the player's head/chest). 0 beyond `radius`.
static func suppression(from: Vector3, to: Vector3, target: Vector3, radius := 2.2) -> float:
	var c := Geometry3D.get_closest_point_to_segment(target, from, to)
	var d := c.distance_to(target)
	return clampf(1.0 - d / radius, 0.0, 1.0) if d < radius else 0.0
