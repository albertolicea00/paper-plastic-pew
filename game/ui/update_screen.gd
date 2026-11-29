class_name UpdateScreen
extends InfoScreen
## Checks GitHub Releases for a newer build and lists its downloads and notes.
## Shares the Controls and Credits overlay's frame, buttons and theme.

const REPO_URL = "https://github.com/albertolicea00/paper-plastic-pew"
const RELEASES_PAGE_URL = REPO_URL + "/releases"
const RELEASES_API_URL = "https://api.github.com/repos/albertolicea00/paper-plastic-pew/releases?per_page=8"

var installed = ""
var title: Label
var subtitle: Label
var header_actions: HBoxContainer
var body: VBoxContainer
var back: Button
var footer: HBoxContainer
var request: HTTPRequest
var dots: Timer

func open_updates(active_pack: DimensionPack, version: String, closer: Callable) -> void:
	pack = active_pack
	installed = version
	on_close = closer
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = Color(pack.color("ink"), 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(pack.color("ui_bg"), 3))
	frame.anchor_left = 0.5
	frame.anchor_top = 0.5
	frame.anchor_right = 0.5
	frame.anchor_bottom = 0.5
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(frame)
	frame.custom_minimum_size = Vector2(minf(size.x - 48.0, 1040.0), minf(size.y - 40.0, 680.0))
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	# Check again and View source sit beside the title; the GitHub link beside Back.
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	title = _text(header, "", 40, pack.color("ui_accent"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_actions = HBoxContainer.new()
	header_actions.add_theme_constant_override("separation", 12)
	header.add_child(header_actions)
	subtitle = _text(column, "", 18, pack.color("ui_fg"))
	column.add_child(_rule())
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	back = _mk_button("Back", _close)
	back.custom_minimum_size = Vector2(0, 60)
	back.add_theme_font_size_override("font_size", 26)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	footer.add_child(back)
	check()

func check() -> void:
	_cancel_request()
	_reset("Checking for updates…", "Installed %s · contacting GitHub Releases" % _shown(installed))
	_actions(false)
	var status = _text(body, "Connecting to github.com/albertolicea00/paper-plastic-pew ·", 18, pack.color("ui_fg"))
	back.grab_focus.call_deferred()
	if "--smoke" in OS.get_cmdline_user_args():
		return
	var step = [1]
	dots = Timer.new()
	dots.wait_time = 0.35
	dots.autostart = true
	dots.timeout.connect(func():
		step[0] = step[0] % 3 + 1
		status.text = _case("Connecting to github.com/albertolicea00/paper-plastic-pew " + "·".repeat(step[0]))
	)
	add_child(dots)
	request = HTTPRequest.new()
	request.timeout = 12.0
	add_child(request)
	request.request_completed.connect(_on_response)
	var headers = PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: paper-plastic-pew/" + installed])
	var err = request.request(RELEASES_API_URL, headers)
	if err != OK:
		_show_error("Could not start the network request (error %d)." % err)

func _on_response(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	_cancel_request()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_show_error(("Could not reach GitHub Releases (HTTP %d). " % code if code > 0 else "Could not reach GitHub Releases. ") + "Check your Internet connection and try again.")
		return
	var parsed = JSON.parse_string(data.get_string_from_utf8())
	if not (parsed is Array) or parsed.is_empty():
		_show_error("No published releases were found on GitHub yet.")
		return
	# The newest stable release wins; with none, fall back to the newest prerelease.
	var chosen: Dictionary = {}
	for entry in parsed:
		if entry is Dictionary and not bool(entry.get("draft", false)):
			if chosen.is_empty():
				chosen = entry
			if not bool(entry.get("prerelease", false)):
				chosen = entry
				break
	if chosen.is_empty():
		_show_error("No public releases are available yet.")
		return
	_show_release(chosen)

func _show_error(message: String) -> void:
	_reset("Updates", "Installed version %s" % _shown(installed))
	_actions(true)
	_text(body, "Could not check automatically", 24, pack.color("ui_accent"))
	_text(body, message, 18, pack.color("ui_fg")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_link("Open GitHub Releases", RELEASES_PAGE_URL)

func _show_release(release: Dictionary) -> void:
	var tag = str(release.get("tag_name", "v" + installed))
	var clean_tag = tag.trim_prefix("v").trim_prefix("V")
	var published = str(release.get("published_at", "")).left(10)
	var date_note = " · published " + published if published != "" else ""
	var newer = compare_versions(tag, installed)
	if newer > 0:
		_reset("Update available · v" + clean_tag, "Installed %s · new version v%s%s" % [_shown(installed), clean_tag, date_note])
	elif newer == 0:
		_reset("Up to date · " + _shown(installed), "You have the latest GitHub release (v%s%s)" % [clean_tag, date_note])
	else:
		_reset("Up to date · " + _shown(installed), "Installed v%s is ahead of the latest published release (v%s%s)" % [installed, clean_tag, date_note])
	_actions(true)

	_text(body, "Direct downloads · v" + clean_tag, 24, pack.color("ui_accent"))
	var downloads: Array[Dictionary] = []
	for item in release.get("assets", []):
		if item is Dictionary and str(item.get("browser_download_url", "")) != "":
			var info = classify_asset(str(item.get("name", "build")))
			var mb = float(item.get("size", 0)) / 1048576.0
			downloads.append({"label": info.label + (" · %.1f MB" % mb if mb >= 0.1 else ""), "url": str(item.browser_download_url), "preferred": info.preferred})
	# Builds for this device come first, highlighted when they are an update.
	downloads.sort_custom(func(a, b): return a.preferred and not b.preferred)
	var grid = GridContainer.new()
	grid.columns = clampi(downloads.size(), 1, 3)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	if downloads.is_empty() and str(release.get("zipball_url", "")) != "":
		grid.add_child(_mk_button("Source archive (.zip)", OS.shell_open.bind(str(release.zipball_url))))
	for download in downloads:
		var button = _mk_button(download.label, OS.shell_open.bind(download.url))
		button.add_theme_font_size_override("font_size", 19)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_skin(button, download.preferred and newer > 0)
		grid.add_child(button)

	var notes_title = str(release.get("name", "")).strip_edges()
	_text(body, "Release notes · " + (notes_title if notes_title != "" else "v" + clean_tag), 24, pack.color("ui_accent"))
	_link("Open release on GitHub", str(release.get("html_url", RELEASES_PAGE_URL)))
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var notes = RichTextLabel.new()
	notes.bbcode_enabled = true
	notes.fit_content = true
	notes.scroll_active = false
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_font_override("normal_font", _font())
	notes.add_theme_font_override("bold_font", _font())
	notes.add_theme_font_size_override("normal_font_size", 18)
	notes.add_theme_font_size_override("bold_font_size", 18)
	notes.add_theme_color_override("default_color", pack.color("ui_fg"))
	notes.text = format_notes(str(release.get("body", "")), pack.color("ui_accent"))
	scroll.add_child(notes)

static func parse_version(raw: String) -> Array[int]:
	var clean = raw.strip_edges().trim_prefix("v").trim_prefix("V").get_slice("-", 0).get_slice("+", 0)
	var parts: Array[int] = []
	for token in clean.split("."):
		if token.is_valid_int():
			parts.append(int(token))
	return parts

## 1 when candidate is newer than current, -1 when older, 0 when equal.
static func compare_versions(candidate: String, current: String) -> int:
	var a = parse_version(candidate)
	var b = parse_version(current)
	for i in maxi(a.size(), b.size()):
		var av = a[i] if i < a.size() else 0
		var bv = b[i] if i < b.size() else 0
		if av != bv:
			return 1 if av > bv else -1
	return 0

## GitHub release Markdown to BBCode: headings, bullets, bold and code spans.
static func format_notes(markdown: String, accent: Color) -> String:
	var trimmed = markdown.strip_edges()
	if trimmed.is_empty():
		return "No release notes were provided for this release."
	var out: PackedStringArray = []
	for raw_line in trimmed.split("\n"):
		var line = raw_line.strip_edges(false, true).replace("[", "[lb]")
		var stripped = line.strip_edges()
		if stripped.begins_with("### "):
			line = "[b]%s[/b]" % stripped.substr(4)
		elif stripped.begins_with("## "):
			line = "[font_size=24][b]%s[/b][/font_size]" % stripped.substr(3)
		elif stripped.begins_with("# "):
			line = "[font_size=26][b]%s[/b][/font_size]" % stripped.substr(2)
		elif stripped.begins_with("- ") or stripped.begins_with("* "):
			line = "  • " + stripped.substr(2)
		line = _wrap_pairs(line, "**", "[b]", "[/b]")
		line = _wrap_pairs(line, "`", "[color=#%s]" % accent.to_html(false), "[/color]")
		out.append(line)
	return "\n".join(out)

static func _wrap_pairs(line: String, mark: String, open_tag: String, close_tag: String) -> String:
	while mark in line:
		var first = line.find(mark)
		var second = line.find(mark, first + mark.length())
		if second < 0:
			break
		line = line.substr(0, first) + open_tag + line.substr(first + mark.length(), second - first - mark.length()) + close_tag + line.substr(second + mark.length())
	return line

static func classify_asset(asset_name: String) -> Dictionary:
	var lower = asset_name.to_lower()
	var current_os = OS.get_name()
	if lower.ends_with(".dmg"):
		return {"label": "macOS (.dmg)", "preferred": current_os == "macOS"}
	if ("macos" in lower or ".app" in lower) and lower.ends_with(".zip"):
		return {"label": "macOS (.zip)", "preferred": current_os == "macOS"}
	if lower.ends_with(".exe.zip") or ("windows" in lower and lower.ends_with(".zip")):
		return {"label": "Windows (.zip)", "preferred": current_os == "Windows"}
	if lower.ends_with(".exe") or "windows" in lower:
		return {"label": "Windows (.exe)", "preferred": current_os == "Windows"}
	if lower.ends_with(".apk"):
		return {"label": "Android debug (.apk)" if "debug" in lower else "Android (.apk)", "preferred": current_os == "Android"}
	if lower.ends_with(".ipa") or "ios" in lower:
		return {"label": "iOS (.ipa)", "preferred": current_os == "iOS"}
	if ".x86_64" in lower or "linux" in lower:
		return {"label": "Linux (.zip)" if lower.ends_with(".zip") else "Linux (x86_64)", "preferred": current_os == "Linux"}
	return {"label": asset_name, "preferred": false}

func _actions(retry: bool) -> void:
	if retry:
		header_actions.add_child(_mk_button("Check again", check))
	header_actions.add_child(_mk_button("View source code", OS.shell_open.bind(REPO_URL)))

func _link(text: String, url: String) -> void:
	var button = _mk_button(text, OS.shell_open.bind(url))
	button.add_theme_font_size_override("font_size", 26)
	footer.add_child(button)

func _reset(heading: String, note: String) -> void:
	title.text = _case(heading)
	subtitle.text = _case(note)
	var stale = body.get_children() + header_actions.get_children() + footer.get_children().filter(func(child): return child != back)
	for child in stale:
		child.get_parent().remove_child(child)
		child.queue_free()

func _text(parent: Control, text: String, text_size: int, tone: Color) -> Label:
	var label = Label.new()
	label.text = _case(text)
	label.add_theme_font_override("font", _font())
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", tone)
	parent.add_child(label)
	return label

func _shown(version: String) -> String:
	return "v" + version if version != "" else "an unknown version"

func _cancel_request() -> void:
	if is_instance_valid(dots):
		dots.queue_free()
	if is_instance_valid(request):
		request.cancel_request()
		request.queue_free()

func _close() -> void:
	_cancel_request()
	super._close()
