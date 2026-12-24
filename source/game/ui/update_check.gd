extends Button
## Public builds check once. Manual requests share a root-owned cooldown across title reloads.
const API := "https://api.github.com/repos/weewooo/one-more-shift/releases?per_page=100"
const PAGE := "https://github.com/weewooo/one-more-shift/releases/tag/v"
const INSTALLER := "OneMoreShift-Setup.exe"
const LIMIT := 2 * 1024 * 1024
const DOWNLOAD := "https://github.com/weewooo/one-more-shift/releases/download/v"
const CLEANUP := "user://pending_update.txt"
const COOLDOWN_MS := 60000
const QUIET_TRIES := 2
const QUIET_WAIT := 4.0

var installed := ""
var _session: Session
var title_visible := true
var _refresh_button: Button
var _status: Label
var _transfer: HTTPRequest
var _dialog: AcceptDialog
var _folder := ""
var _shown_seconds := -1

# Owned by the root window for the session, independent of title scene lifetime.
class Session extends HTTPRequest:
	signal resolved
	var version := ""
	var package := {}
	var busy := false
	var attempted := false
	var retry_at := 0
	var asked := false            ## somebody pressed the button and wants to know
	var quiet := 0                ## failed checks at the start that nobody was told about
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
			asked = true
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
	session.package = {}
	if not session.version.is_empty():
		session.package = package_for(JSON.parse_string(body.get_string_from_utf8()), session.version)
	if result != HTTPRequest.RESULT_SUCCESS and not session.asked and session.quiet < QUIET_TRIES:
		# The window stands still right after the start and the first request often breaks. Ask again before saying so.
		session.quiet += 1
		session.attempted = false
		session.feedback = "Checking GitHub…"
	elif result != HTTPRequest.RESULT_SUCCESS:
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

static func package_for(releases: Array, version: String) -> Dictionary:
	if not valid_version(version):
		return {}
	var url := DOWNLOAD + version + "/" + INSTALLER
	for release in releases:
		if not release is Dictionary or not release.get("draft") is bool or release.draft:
			continue
		if release.get("tag_name") != "v" + version or not release.get("assets") is Array:
			continue
		for item in release.assets:
			if not item is Dictionary or item.get("name") != INSTALLER or item.get("state") != "uploaded":
				continue
			var digest: Variant = item.get("digest")
			var size: Variant = item.get("size")
			if item.get("browser_download_url") != url or not digest is String or not digest.begins_with("sha256:"):
				continue
			if not (size is float or size is int) or size <= 0 or size > 1024 * 1024 * 1024 or int(size) != size:
				continue
			var hash_hex: String = digest.substr(7)
			if hash_hex.length() == 64 and hash_hex.is_valid_hex_number(false) and hash_hex[0] not in ["-", "+"]:
				return {"url": url, "bytes": int(size), "sha": hash_hex.to_lower()}
	return {}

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
	if can_install():
		get_tree().create_timer(4.0).timeout.connect(_cleanup)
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
	_session.resolved.connect(_again)
	if not _session.attempted and automatic():
		_request(false)
	else:
		refresh_visibility()

func _again() -> void:
	if _session.attempted or not automatic():
		return
	await get_tree().create_timer(QUIET_WAIT).timeout
	if is_inside_tree():
		_request(false)

func _request(manual: bool) -> void:
	if _transfer != null or _session == null or not _session.begin(manual, Time.get_ticks_msec()):
		return
	refresh_visibility()
	var headers := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: OneMoreShift-UpdateCheck"])
	if _session.request(API, headers) != OK:
		_receive(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), _session)

func _process(_delta: float) -> void:
	if _transfer != null:
		_dialog.dialog_text = "Downloading update   %d%%\nThe game will restart after installation." % int(100.0 * _transfer.get_downloaded_bytes() / _session.package.bytes)
	elif _session.remaining(Time.get_ticks_msec()) != _shown_seconds:
		refresh_visibility()

func refresh_visibility() -> void:
	disabled = _transfer != null
	visible = title_visible and _session != null and not _session.busy and newer(_session.version, installed)
	if visible:
		var direct := can_install() and not _session.package.is_empty()
		text = ("Update to v" if direct else "View release v") + _session.version
		tooltip_text = "Download, install and restart automatically." if direct else "Open the public release page."
	if _session == null or not is_instance_valid(_refresh_button):
		return
	_shown_seconds = _session.remaining(Time.get_ticks_msec())
	_refresh_button.disabled = disabled or _session.busy or _shown_seconds > 0
	_refresh_button.text = "CHECK IN %d s" % _shown_seconds if _shown_seconds > 0 else "CHECK RELEASES"
	_status.text = message(_session, installed)
	_status.tooltip_text = _status.text
	set_process(_transfer != null or _shown_seconds > 0)

static func can_install() -> bool:
	if not OS.has_feature("windows") or not OS.has_feature("production") or OS.is_debug_build() or not automatic():
		return false
	var expected := OS.get_environment("LOCALAPPDATA").replace("\\", "/").path_join("Programs/One More Shift/OneMoreShift.exe")
	return OS.get_executable_path().replace("\\", "/").nocasecmp_to(expected) == 0

static func _location(token: String) -> String:
	return OS.get_environment("LOCALAPPDATA").path_join("OneMoreShiftUpdate-" + token)

func _cleanup() -> void:
	if _transfer != null or not FileAccess.file_exists(CLEANUP):
		return
	var token := FileAccess.get_file_as_string(CLEANUP)
	if token.length() != 32 or not token.is_valid_hex_number(false):
		return
	var dir := _location(token)
	var local := DirAccess.open(OS.get_environment("LOCALAPPDATA"))
	if not local or local.is_link(dir):
		return
	var path := dir.path_join(INSTALLER)
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		return
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CLEANUP))

static func transfer() -> HTTPRequest:
	var dl := HTTPRequest.new()
	dl.max_redirects = 4
	dl.timeout = 900
	dl.accept_gzip = false
	dl.download_chunk_size = 512 * 1024
	dl.use_threads = true
	return dl

static func verified(path: String, package: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() == package.bytes and FileAccess.get_sha256(path) == package.sha

func _open_release() -> void:
	if _transfer != null or not is_visible_in_tree() or not _session or _session.busy or not newer(_session.version, installed):
		return
	if not can_install() or _session.package.is_empty():
		OS.shell_open(release_page(_session.version))
		return
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	var dir := _location(token)
	if token.length() != 32 or DirAccess.make_dir_absolute(dir) != OK:
		_failure("Cannot create the download folder.")
		return
	_folder = dir
	var marker := FileAccess.open(CLEANUP, FileAccess.WRITE)
	if marker:
		marker.store_string(token)
		marker.close()
	_transfer = transfer()
	_transfer.download_file = dir.path_join(INSTALLER)
	_transfer.body_size_limit = _session.package.bytes
	add_child(_transfer)
	_transfer.request_completed.connect(_downloaded)
	_dialog = AcceptDialog.new()
	_dialog.title = "Updating One More Shift"
	_dialog.get_ok_button().text = "Cancel"
	_dialog.exclusive = true
	_dialog.confirmed.connect(_cancel)
	_dialog.canceled.connect(_cancel)
	add_child(_dialog)
	refresh_visibility()
	_dialog.popup_centered(Vector2i(430, 160))
	set_process(true)
	if _transfer.request(_session.package.url) != OK:
		_failure("Download could not start.")

func _cancel() -> void:
	if _transfer == null:
		return
	_transfer.cancel_request()
	_transfer.queue_free()
	_transfer = null
	_dialog.queue_free()
	_dialog = null
	if not _folder.is_empty():
		DirAccess.remove_absolute(_folder.path_join(INSTALLER))
		DirAccess.remove_absolute(_folder)
		_folder = ""
	refresh_visibility()

func _failure(reason: String) -> void:
	_cancel()
	var notice := AcceptDialog.new()
	notice.title = "Update failed"
	notice.dialog_text = reason + "\nYour game is still installed. Select Update to retry."
	add_child(notice)
	notice.visibility_changed.connect(func():
		if not notice.visible:
			notice.queue_free())
	notice.popup_centered()

func _downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if _transfer == null:
		return
	var path := _transfer.download_file
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_failure("Download interrupted. Check your connection and free space.")
	elif not verified(path, _session.package):
		_failure("Installer verification failed.")
	elif OS.create_process(path, ["--update-and-restart", str(OS.get_process_id())]) <= 0:
		_failure("Windows could not start the installer.")
	else:
		get_tree().quit()
