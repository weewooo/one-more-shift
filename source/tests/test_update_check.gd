extends RefCounted

const Check := preload("res://game/ui/update_check.gd")

func _release(tag: String) -> Dictionary:
	return {
		"tag_name": tag, "prerelease": true, "draft": false,
		"html_url": "https://example.invalid",
		"assets": [{"name": "OneMoreShift-Setup.exe", "state": "uploaded", "browser_download_url": "file:///ignored"}]
	}

func run() -> Array:
	var failures := []
	var release := _release("v0.4.0")
	var asset: Dictionary = release.assets[0]
	var hash_hex := "a".repeat(64)
	asset.merge({"size": 123.0, "digest": "sha256:" + hash_hex, "browser_download_url": Check.DOWNLOAD + "0.4.0/" + Check.INSTALLER}, true)
	if Check.package_for([release], "0.4.0").get("sha") != hash_hex:
		failures.append("Pinned installer missing")
	for bad_item in [{"size": 0}, {"size": 0.1}, {"size": 1100000000}, {"state": "new"}, {"digest": "sha256:z" + hash_hex.substr(1)}, {"digest": null}, {"browser_download_url": "https://example.invalid"}]:
		var bad_release := release.duplicate(true)
		bad_release.assets[0].merge(bad_item, true)
		if not Check.package_for([bad_release], "0.4.0").is_empty():
			failures.append("Untrusted package metadata accepted")
	for invalid in ["", "v0.3.4", "0.03.4", "0.3", "0.3.4.5.6", "0.3.4.01", "0.3.4.", "0.3.4.1/../x", "0.3.5-beta", "0.+3.4", "0.3.4/../x", "0.3.4?x", "0.3.4#x", "0.3.4\n", "0.3.4 ", "0.3.99999999999999999999"]:
		if not Check.release_page(invalid).is_empty() or not Check.latest([_release("v" + invalid)]).is_empty():
			failures.append("Accepted a noncanonical version " + invalid)
	if not Check.newer("0.3.10", "0.3.9") or not Check.newer("1.0.0", "0.99.99"):
		failures.append("Numeric comparison lost a version upgrade")
	if Check.newer("0.3.4", "0.3.4") or Check.newer("0.3.99", "0.4.0"):
		failures.append("Offered an equal or older build")
	for pair in [["0.3.5.1", "0.3.5"], ["0.3.4.1", "0.3.4"], ["0.3.5", "0.3.4.1"], ["0.3.4.10", "0.3.4.9"]]:
		if not Check.newer(pair[0], pair[1]) or Check.newer(pair[1], pair[0]):
			failures.append("Incorrect Windows revision order " + str(pair))
	if Check.newer("0.3.4.0", "0.3.4") or Check.newer("0.3.4", "0.3.4.0"):
		failures.append("A zero Windows revision must not prompt for an update")
	var patch := Check.latest([_release("v0.3.5"), _release("v0.3.5.1"), _release("v0.3.4.1")])
	if Check.release_page(patch) != "https://github.com/weewooo/one-more-shift/releases/tag/v0.3.5.1":
		failures.append("Windows patch must link to the public release page")
	var draft := _release("v7.0.0")
	draft.draft = true
	var wrong := _release("v8.0.0")
	wrong.assets[0].name = "Setup.exe"
	var partial := _release("v9.0.0")
	partial.assets[0].state = "starter"
	var invalid_rows := [null, {}, 23, draft, wrong, partial, _release("0.3.6"),
		{"draft": "false", "assets": []}, {"draft": false, "tag_name": 5},
		{"draft": false, "tag_name": "v6.0.0", "assets": [null, {"name": []}]}]
	if not Check.latest(invalid_rows).is_empty() or not Check.latest({"message": "offline"}).is_empty():
		failures.append("Accepted an unusable release")
	if Check.latest([_release("v0.3.4")]) != "0.3.4":
		failures.append("Expected canonical prerelease with Windows installer")
	var best := Check.latest(invalid_rows + [_release("v0.3.10"), _release("v0.3.4")])
	if Check.release_page(best) != "https://github.com/weewooo/one-more-shift/releases/tag/v0.3.10":
		failures.append("Expected the highest eligible tag at a fixed GitHub origin")
	var json := JSON.stringify([_release("v0.3.10")]).to_utf8_buffer()
	var too_large := PackedByteArray()
	too_large.resize(Check.LIMIT + 1)
	for bad in [[HTTPRequest.RESULT_TIMEOUT, 200, json], [HTTPRequest.RESULT_SUCCESS, 302, json],
			[HTTPRequest.RESULT_SUCCESS, 403, json], [HTTPRequest.RESULT_SUCCESS, 200, too_large],
			[HTTPRequest.RESULT_SUCCESS, 200, "not json".to_utf8_buffer()]]:
		if not Check.response_version(bad[0], bad[1], bad[2]).is_empty():
			failures.append("Accepted a failed, redirected or corrupt response")
	var missing := _release("v0.4.0")
	missing.assets[0].erase("state")
	if not Check.latest([missing]).is_empty():
		failures.append("Installer upload must be complete")
	if Check.API != "https://api.github.com/repos/weewooo/one-more-shift/releases?per_page=100":
		failures.append("Release checks must use the pinned public endpoint")
	if not Check.automatic_allowed(false, false) or Check.automatic_allowed(true, false) or Check.automatic_allowed(false, true):
		failures.append("Only public builds may perform a silent lookup")
	var session := Check.create_session()
	if not session.begin(false, 0) or session.begin(true, 1) or session.begin(false, 1):
		failures.append("A pending automatic check must exclude simultaneous requests")
	if session.max_redirects != 0 or session.body_size_limit != Check.LIMIT or session.timeout != 10.0:
		failures.append("Unexpected request limits")
	session.request_completed.emit(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), json)
	if session.version != "0.3.10":
		failures.append("Session did not cache the latest version")
	if session.busy or session.begin(false, 10) or Check.message(session, "0.3.10") != "Up to date":
		failures.append("Automatic checks must run only once and report an equal version")
	if not Check.message(session, "0.3.9").contains("v0.3.10") or Check.message(session, "0.3.11") != "No newer public release":
		failures.append("Status should distinguish new installs and internal builds ahead of public releases")
	if not session.begin(true, 1000) or session.remaining(1000) != 60:
		failures.append("Manual check should start a shared cooldown")
	session.request_completed.emit(HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray())
	if session.busy or not session.version.is_empty() or not Check.message(session, "0.3.9").contains("Offline"):
		failures.append("Timeout must clear stale offers and allow later recovery")
	if session.begin(true, 60999) or session.remaining(60999) != 1 or not session.begin(true, 61000):
		failures.append("Manual retry respected neither cooldown nor expiry")
	session.request_completed.emit(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), json)
	if session.version != "0.3.10" or session.busy:
		failures.append("A retry after a timeout must deliver its response")
	session.free()
	# Right after the start the first request often breaks: silent, asked again, only the last one says so.
	var start := Check.create_session()
	for i in Check.QUIET_TRIES + 1:
		if not start.begin(false, i):
			failures.append("Quiet check %d did not start" % i)
		start.request_completed.emit(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())
		if Check.message(start, "0.3.9").contains("Offline") != (i == Check.QUIET_TRIES):
			failures.append("Offline shown at the wrong time, check %d" % i)
	if start.begin(false, 99):
		failures.append("Quiet checks must end")
	start.free()
	return failures
