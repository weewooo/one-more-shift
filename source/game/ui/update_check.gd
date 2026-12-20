extends Button
## Public builds check once. Manual requests share a root-owned cooldown across title reloads.
const API := "https://api.github.com/repos/weewooo/one-more-shift/releases?per_page=100"
const PAGE := "https://github.com/weewooo/one-more-shift/releases/tag/v"
const INSTALLER := "OneMoreShift-Setup.exe"
const LIMIT := 2 * 1024 * 1024
const COOLDOWN_MS := 60000

var installed := ""
var _session: Session
var title_visible := true
var _refresh_button: Button
var _status: Label
var _shown_seconds := -1

# Owned by the root window for the session, independent of title scene lifetime.
class Session extends HTTPRequest:
	signal resolved
	var version := ""
	var busy := false
	var attempted := false
	var retry_at := 0
	var feedback := "Not checked"

	func remaining(now: int) -> int:
		return maxi(0, ceili((retry_at - now) / 1000.0))

	func begin(manual: bool, now: int) -> bool:
		if busy or (not manual and attempted) or now < retry_at:
			return false
		busy = true
		attempted = true
		feedback = "Checking GitHub…"
		if manual:
			retry_at = now + COOLDOWN_MS
		return true

	func _init() -> void:
		name = "UpdateLookup"
		process_mode = Node.PROCESS_MODE_ALWAYS
		timeout = 10.0
		body_size_limit = LIMIT
		max_redirects = 0

static func message(session: Session, installed_version: String) -> String:
	if session.busy or session.version.is_empty():
		return session.feedback
	if not valid_version(installed_version):
		return "Unknown installed version"
	if newer(session.version, installed_version):
		return "New release  ·  v" + session.version
	return "No newer public release" if newer(installed_version, session.version) else "Up to date"

static func create_session() -> Session:
	var session := Session.new()
	session.request_completed.connect(_receive.bind(session))
	return session

static func _receive(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, session: Session) -> void:
	session.busy = false
	session.attempted = true
	session.version = response_version(result, code, body)
	if result != HTTPRequest.RESULT_SUCCESS:
		session.feedback = "Offline or GitHub unavailable"
	elif code in [403, 429]:
		session.feedback = "GitHub access limited"
	elif code != 200:
		session.feedback = "GitHub unavailable"
	elif session.version.is_empty():
		session.feedback = "No verified installer found"
	session.resolved.emit()

static func valid_version(value: String) -> bool:
	var parts := value.split(".")
	if parts.size() not in [3, 4]:
		return false
	for part in parts:
		if part.is_empty() or part.length() > 9 or (part.length() > 1 and part[0] == "0"):
			return false
		for c in part:
			if c < "0" or c > "9":
				return false
	return true

static func newer(candidate: String, current: String) -> bool:
	if not valid_version(candidate) or not valid_version(current):
		return false
	# A missing Windows revision is equivalent to zero.
	var offered := candidate.split(".")
	var installed_parts := current.split(".")
	for i in 4:
		var a := offered[i].to_int() if i < offered.size() else 0
		var b := installed_parts[i].to_int() if i < installed_parts.size() else 0
		if a != b:
			return a > b
	return false

static func release_page(value: String) -> String:
	return PAGE + value if valid_version(value) else ""

static func latest(releases: Variant) -> String:
	var best := ""
	if not releases is Array:
		return best
	for entry in releases:
		if not entry is Dictionary or not entry.get("draft") is bool or entry.draft:
			continue
		var tag: Variant = entry.get("tag_name")
		var assets: Variant = entry.get("assets")
		if not tag is String or not tag.begins_with("v") or not assets is Array:
			continue
		var candidate: String = tag.substr(1)
		if not valid_version(candidate) or (not best.is_empty() and not newer(candidate, best)):
			continue
		for asset in assets:
			if not asset is Dictionary or not asset.get("name") is String or not asset.get("state") is String:
				continue
			if asset.name == INSTALLER and asset.get("state") == "uploaded":
				best = candidate
				break
	return best

static func response_version(result: int, code: int, body: PackedByteArray) -> String:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty() or body.size() > LIMIT:
		return ""
	var parsed := JSON.new()
	if parsed.parse(body.get_string_from_utf8()) != OK:
		return ""
	return latest(parsed.data)

static func automatic_allowed(preview: bool, editor: bool) -> bool:
	return not preview and not editor

static func automatic() -> bool:
	return automatic_allowed(OS.has_feature("private_preview"), OS.has_feature("editor"))

func bind_details(button: Button, status: Label) -> void:
	_refresh_button = button
	_status = status
	button.pressed.connect(_request.bind(true))
	button.disabled = _session == null
	refresh_visibility()

func _ready() -> void:
	set_process(false)
	hide()
	tooltip_text = "View the new Windows installer on GitHub."
	add_theme_font_size_override("font_size", 19)
	pressed.connect(_open_release)
	# Root may still be adding the initial scene.
	_subscribe.call_deferred()

func _subscribe() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	_session = root.get_node_or_null("UpdateLookup") as Session
	var fresh := _session == null
	if fresh:
		_session = create_session()
		root.add_child(_session)
	_session.resolved.connect(refresh_visibility)
	if fresh and automatic():
		_request(false)
	else:
		refresh_visibility()

func _request(manual: bool) -> void:
	if _session == null or not _session.begin(manual, Time.get_ticks_msec()):
		return
	refresh_visibility()
	var headers := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: OneMoreShift-UpdateCheck"])
	if _session.request(API, headers) != OK:
		_receive(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), _session)

func _process(_delta: float) -> void:
	if _session.remaining(Time.get_ticks_msec()) != _shown_seconds:
		refresh_visibility()

func refresh_visibility() -> void:
	visible = title_visible and _session != null and not _session.busy and newer(_session.version, installed)
	if visible:
		text = "Update to v" + _session.version
	if _session == null or not is_instance_valid(_refresh_button):
		return
	_shown_seconds = _session.remaining(Time.get_ticks_msec())
	_refresh_button.disabled = _session.busy or _shown_seconds > 0
	_refresh_button.text = "CHECK IN %d s" % _shown_seconds if _shown_seconds > 0 else "CHECK RELEASES"
	_status.text = message(_session, installed)
	_status.tooltip_text = _status.text
	set_process(_shown_seconds > 0)

func _open_release() -> void:
	if is_visible_in_tree() and _session != null and newer(_session.version, installed):
		OS.shell_open(release_page(_session.version))
