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
	time_in_state += dt
	cover_cd = maxf(0.0, cover_cd - dt)
	# Cover and projectile warnings can interrupt ALERT. The reaction delay must still expire.
	reaction_left = maxf(0.0, reaction_left - dt)
	if sees:
		if since_seen > cfg.reaction_max and (state == State.ENGAGE or state == State.FLANK or state == State.COVER):
			reaction_left = cfg.reaction_for(rng.randf()) * (1.0 if since_seen >= cfg.lose_sight_time else 0.5)
		since_seen = 0.0
		last_known = player_pos
	else:
		since_seen += dt
		engaged_time = maxf(0.0, engaged_time - dt * 2.0)
	# Only plan a flank against a visible target. Break off if contact goes stale or we need cover.
	if state == State.ENGAGE or state == State.FLANK:
		if since_seen > cfg.lose_sight_time:
			_go(State.SEARCH)
			return
		var guard := order == SquadBoard.Order.SUPPRESS and not sees and since_seen > 0.65
		# After a first burst, ranged defenders seek a screen while their lead takes the angle.
		var pressure := sees and state == State.ENGAGE and order != SquadBoard.Order.FLANK \
				and time_in_state >= (2.1 if order == SquadBoard.Order.SUPPRESS else 2.85)
		if cfg.melee_range <= 0 and (guard or pressure or health_frac <= cfg.cover_health_frac) and cover_cd <= 0.0:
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
				_go(State.ENGAGE)
		State.SEARCH:
			state_timer -= dt
			if sees:
				_alert(not aware)
			elif state_timer <= 0.0:
				_go(State.IDLE)

func rebase_world(d: Vector3) -> void:
	last_known -= d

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
	var delay := lerpf(0.82, 0.38, cfg.aggression)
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
	var elevated := height > 1.45 and point.y - last_known.y >= 1.0 and point.y - last_known.y <= 7.5
	if elevated:
		change += 3.9 if cfg.role in [&"flanker", &"marksman"] else 2.2
	return origin.distance_to(point) * 0.42 + cover_range_cost(distance, here.length()) - change

## The caller supplies only the hit direction or a previously observed position.
func notify_hurt(player_pos: Vector3, health_frac: float) -> void:
	last_known = player_pos
	if state == State.IDLE or state == State.SEARCH:
		_alert(true)
	elif cfg.melee_range <= 0 and state in [State.ENGAGE, State.FLANK] and cover_cd <= 0.0 \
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
	return sees and not ducking and reaction_left <= 0.0 and since_seen <= 0.0 \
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
		flank_timer = clampf(flank_timer, cfg.reaction_min, lerpf(1.5, 0.9, cfg.aggression))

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
