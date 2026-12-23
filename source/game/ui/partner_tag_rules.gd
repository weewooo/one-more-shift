extends RefCounted
## Pure decisions behind the partner tag: size, fades, placement and which state wins. No nodes, so tests can call it.

enum Mood { NORMAL, LOW, DOWN }
enum Place { PLATE, GHOST, ARROW }

const NEAR_SHARE := 0.017      ## text height as a share of the screen height, partner close by
const FAR_SHARE := 0.0135      ## the same, far away
const MIN_SHARE := 0.0125
const MAX_SHARE := 0.02        ## hard limit, also with the largest user setting
const MIN_PX := 12.0           ## smaller Barlow Condensed text is no longer readable
const LOW_SHARE := 0.35        ## of max health
const EDGE := 0.035            ## free border around every marker, share of the screen height
const TOP_CLEAR := 0.095       ## the match line sits top centre

static func text_px(screen_h: float, distance: float, user := 1.0) -> int:
	var share := lerpf(NEAR_SHARE, FAR_SHARE, smoothstep(8.0, 40.0, distance)) * user
	var top := maxf(screen_h * MAX_SHARE, MIN_PX)
	return floori(clampf(screen_h * share, minf(maxf(screen_h * MIN_SHARE, MIN_PX), top), top))

## The lobby sends "Player" for an empty name.
static func shown_name(raw: String) -> String:
	var clean := raw.strip_edges()
	return "Partner" if clean.is_empty() or clean.to_lower() == "player" else clean

static func mood(down: bool, hp: float, hp_max: float) -> Mood:
	if down:
		return Mood.DOWN
	return Mood.LOW if hp >= 0.0 and hp <= hp_max * LOW_SHARE else Mood.NORMAL

static func place(on_screen: bool, clear: bool) -> Place:
	if not on_screen:
		return Place.ARROW
	return Place.PLATE if clear else Place.GHOST

## The revive marker is gameplay, so the "name tags off" setting keeps it.
static func enabled(setting: bool, state: Mood) -> bool:
	return setting or state == Mood.DOWN

static func gap(point: Vector2, box: Rect2) -> float:
	return point.distance_to(point.clamp(box.position, box.end))

## `aim_gap`: pixels between the crosshair and the partner (body or tag). A downed partner never fades: you aim at him to help.
static func opacity(state: Mood, where: Place, distance: float, aim_gap: float, screen_h: float) -> float:
	var base := 1.0
	if where == Place.GHOST:
		base = 0.8 if state == Mood.DOWN else 0.65
	elif where == Place.ARROW:
		base = 1.0 if state == Mood.DOWN else 0.85
	if state == Mood.DOWN or where == Place.ARROW:
		return base
	return base * smoothstep(1.2, 2.2, distance) * smoothstep(0.015, 0.07, aim_gap / maxf(screen_h, 1.0))

## Camera space (x right, y up, -z ahead) to a direction on the screen. Straight behind points down.
static func screen_dir(local: Vector3) -> Vector2:
	var dir := Vector2(local.x, -local.y + maxf(local.z, 0.0))
	return dir.normalized() if dir.length_squared() > 0.000001 else Vector2.DOWN

## Where the off-screen arrow sits. An ellipse touches all four edges and stays out of the HUD corners.
static func edge_point(view: Vector2, dir: Vector2, inset: float) -> Vector2:
	var half := (view * 0.5 - Vector2.ONE * inset).max(Vector2.ONE)
	return view * 0.5 + dir / maxf((dir / half).length(), 0.000001)

static func keep_inside(box: Rect2, view: Vector2) -> Rect2:
	var pad := view.y * EDGE
	var out := box
	out.position.x = maxf(pad, minf(box.position.x, view.x - pad - box.size.x))
	out.position.y = maxf(pad, minf(box.position.y, view.y - pad - box.size.y))
	if out.position.y < view.y * TOP_CLEAR and absf(out.get_center().x - view.x * 0.5) < view.x * 0.25 + box.size.x * 0.5:
		out.position.y = view.y * TOP_CLEAR
	return out

## A revive marker may not cover the crosshair either, it moves above it.
static func clear_aim(box: Rect2, view: Vector2) -> Rect2:
	var keep := view.y * 0.05
	if gap(view * 0.5, box) >= keep:
		return box
	return Rect2(Vector2(box.position.x, view.y * 0.5 - keep - box.size.y), box.size)
