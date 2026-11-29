class_name MainMenu
extends Control
## Main menu: the Workbench. A 3D artist's desk (ui/menu/desk.gd) carries one
## object per dimension pack; picking one lifts it and themes the whole menu
## with that pack. Contract with core/main.gd: setup(main) is called before
## the node enters the tree, and start_requested carries a match config:
## {dimension: <pack id>, shift: bool}
## Developer arguments: --menu-pick=<pack id>
##   --menu-objects=<kind,kind,...> (force desk objects by pack order)
##   --menu-start (press Start after a moment, for automated checks)
##   --menu-shift-offer (preview the rapid-browsing prompt in a capture)
##   --menu-updates (open the GitHub Releases update check)

signal start_requested(config: Dictionary)

const EDGE = 16.0
const CHEAT_CLICKS = 7
const CHEAT_WINDOW_MS = 3500
const SHIFT_STEPS = 6
const SHIFT_WINDOW_MS = 1600
const SHIFT_LINES = [
	["Careful! Space-time has corners.", "You moved so fast you nearly folded reality in half."],
	["Oh no. You again.", "Reality just put the fragile worlds on the top shelf."],
	["The multiverse felt that.", "Somewhere, a paper universe just got a crease."],
	["Please stop shaking the universe.", "The Plastic Blocks are starting to rattle."],
	["Time called. It wants a break.", "Apparently six dimension hops count as a workout."],
]

var main: Node
var packs: Array = []
var pick = 0
var desk: MenuDesk
var title: Label
var subtitle: Label
var version_credit: Label
var credit_line: HBoxContainer
var username: Button
var cheat_notice: Label
var credit_clicks = 0
var first_credit_click = 0
var prev: Button
var next: Button
var desk_area: Rect2
var top_actions: HBoxContainer
var play_actions: VBoxContainer
var best_score: Label
var best_run: Label
var go: Button
var controls: Button
var settings: Button
var credits: Button
var updates: Button
var active_screen: Control
var shift_offer: ColorRect
var recent_steps: Array[int] = []

func setup(owner_main: Node) -> void:
	main = owner_main

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	packs = main.dimensions.packs
	var options: Dictionary = main.options
	for i in packs.size():
		if packs[i].id == options.get("menu-pick", main.dimensions.active.id):
			pick = i
	desk = MenuDesk.new()
	desk.setup(packs, Array(str(options.get("menu-objects", "")).split(",", false)))
	desk.selected = pick
	add_child(desk)
	title = Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	subtitle = _label(self, HORIZONTAL_ALIGNMENT_LEFT)
	credit_line = _row(self)
	version_credit = _label(credit_line, HORIZONTAL_ALIGNMENT_LEFT)
	version_credit.clip_text = false
	version_credit.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	username = _button("by @albertolicea00", _tap_username)
	username.custom_minimum_size = Vector2(0.0, 28.0)
	username.focus_mode = Control.FOCUS_NONE
	username.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	credit_line.add_child(username)
	cheat_notice = _label(credit_line, HORIZONTAL_ALIGNMENT_LEFT)
	cheat_notice.clip_text = false
	cheat_notice.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_build_actions()
	resized.connect(_layout)
	_refresh()
	go.grab_focus.call_deferred()
	if options.has("menu-start"):
		get_tree().create_timer(0.6).timeout.connect(_start)
	if options.has("menu-info"):
		_info(options.get("menu-info", "controls"))
		if options.has("menu-device"):
			active_screen.call_deferred("_switch", options.get("menu-device", "keyboard"))
	if options.has("menu-updates"):
		_open_updates()
	if options.has("menu-settings"):
		_open_settings()
	if options.has("capture") and options.has("menu-shift-offer"):
		_preview_shift_offer.call_deferred(2 if options["menu-shift-offer"] == "repeat" else 1)

func _tap_username() -> void:
	if main.cheats_unlocked:
		return
	var now = Time.get_ticks_msec()
	if credit_clicks == 0 or now - first_credit_click > CHEAT_WINDOW_MS:
		first_credit_click = now
		credit_clicks = 0
	credit_clicks += 1
	if credit_clicks == CHEAT_CLICKS:
		main.cheats_unlocked = true
		main.sfx.play("pickup")
		_layout()

func _build_actions() -> void:
	top_actions = _row(self)
	credits = _button("Credits", func(): _info("credits"))
	credits.custom_minimum_size.x = 112.0
	top_actions.add_child(credits)
	updates = _button("Updates", _open_updates)
	updates.custom_minimum_size.x = 112.0
	top_actions.add_child(updates)
	best_score = _label(self, HORIZONTAL_ALIGNMENT_RIGHT)
	best_run = _label(self, HORIZONTAL_ALIGNMENT_RIGHT)

	play_actions = VBoxContainer.new()
	play_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_actions.add_theme_constant_override("separation", 10)
	add_child(play_actions)
	go = _button("Start", _start)
	go.custom_minimum_size.y = 64.0
	play_actions.add_child(go)
	var support = _row(play_actions)
	controls = _button("Controls", func(): _info("controls"))
	settings = _button("Settings", _open_settings)
	for button in [controls, settings]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		support.add_child(button)
	controls.focus_neighbor_right = controls.get_path_to(settings)
	settings.focus_neighbor_left = settings.get_path_to(controls)
	credits.focus_neighbor_right = credits.get_path_to(updates)
	updates.focus_neighbor_left = updates.get_path_to(credits)

	prev = _button("<", func(): _step(-1))
	next = _button(">", func(): _step(1))
	for arrow in [prev, next]:
		# Arrow keys and shoulder buttons also cycle dimensions.
		arrow.focus_mode = Control.FOCUS_NONE
		add_child(arrow)

# Credits / Controls overlay, themed by the picked dimension.
func _info(which: String) -> void:
	var screen = InfoScreen.new()
	active_screen = screen
	add_child(screen)
	screen.open(_pack(), which, _restore_menu_focus)

func _open_updates() -> void:
	var screen = UpdateScreen.new()
	active_screen = screen
	add_child(screen)
	screen.open_updates(_pack(), main.app_version, _restore_menu_focus)

func _open_settings() -> void:
	var screen = SettingsScreen.new()
	active_screen = screen
	add_child(screen)
	screen.open(main, _pack(), _restore_menu_focus)

func _restore_menu_focus() -> void:
	active_screen = null
	go.grab_focus()

func _row(parent: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row

func _label(parent: Control, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label = Label.new()
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	return label

func _button(text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(56, 48)
	button.pressed.connect(action)
	return button

func _pack() -> DimensionPack:
	return packs[pick]

func _step(by: int) -> void:
	_choose(posmod(pick + by, packs.size()))

func _choose(index: int) -> void:
	if index == pick or is_instance_valid(active_screen):
		return
	pick = index
	main.sfx.play("swap")
	_refresh()

	_record_dimension_change(Time.get_ticks_msec())

func _record_dimension_change(now: int) -> void:
	while not recent_steps.is_empty() and recent_steps.front() < now - SHIFT_WINDOW_MS:
		recent_steps.pop_front()
	recent_steps.append(now)
	if recent_steps.size() == SHIFT_STEPS:
		recent_steps.clear()
		_show_shift_offer()

func _show_shift_offer() -> void:
	var pack = _pack()
	shift_offer = ColorRect.new()
	shift_offer.color = Color(pack.color("ink"), 0.80)
	active_screen = shift_offer
	add_child(shift_offer)
	shift_offer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre = CenterContainer.new()
	shift_offer.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	var frame = _box(pack.color("ui_bg"))
	frame.border_color = pack.color("ui_accent")
	frame.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", frame)
	panel.custom_minimum_size.x = minf(size.x - 2.0 * EDGE, 570.0)
	centre.add_child(panel)
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	panel.add_child(content)

	var line: Array = SHIFT_LINES[main.next_shift_line]
	main.next_shift_line = (main.next_shift_line + 1) % SHIFT_LINES.size()
	var heading = _label(content)
	_write(heading, line[0], 32, pack.color("ui_accent"), panel.custom_minimum_size.x - 48.0, 0, true)
	heading.custom_minimum_size.y = 46.0
	var detail = _label(content)
	detail.clip_text = false
	detail.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_write(detail, "%s In Multiverse Shift, dimensions change while you fight." % line[1], 19, pack.color("ui_fg"), 0.0, 0, true)
	var play_shift = _button("Play Multiverse Shift", func(): _start(true))
	play_shift.custom_minimum_size.y = 58.0
	_skin(play_shift, true, 24)
	content.add_child(play_shift)
	var dismiss = _button("Keep browsing", _dismiss_shift_offer)
	_skin(dismiss, false, 18)
	content.add_child(dismiss)
	for pair in [[play_shift, dismiss], [dismiss, play_shift]]:
		var button: Button = pair[0]
		var other = button.get_path_to(pair[1])
		button.focus_next = other
		button.focus_previous = other
		button.focus_neighbor_top = other
		button.focus_neighbor_bottom = other
		button.focus_neighbor_left = other
		button.focus_neighbor_right = other
	play_shift.grab_focus()

func _dismiss_shift_offer() -> void:
	shift_offer.hide()
	shift_offer.queue_free()
	shift_offer = null
	_restore_menu_focus()

func _preview_shift_offer(count: int) -> void:
	for i in count:
		if shift_offer != null:
			_dismiss_shift_offer()
		for step in SHIFT_STEPS:
			_step(1)

func _start(shift: bool = false) -> void:
	start_requested.emit({"dimension": _pack().id, "shift": shift})

func _input(event: InputEvent) -> void:
	if is_instance_valid(active_screen):
		if active_screen == shift_offer and event.is_action_pressed("ui_cancel"):
			_dismiss_shift_offer()
			get_viewport().set_input_as_handled()
		return
	var by = 0
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		var focused = get_viewport().gui_get_focus_owner()
		if focused != null and focused != go:
			return
		by = -1 if event.is_action_pressed("ui_left", true) else 1
	elif event is InputEventJoypadButton and event.pressed:
		by = -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else 0
	elif event is InputEventKey and event.pressed and not event.echo:
		by = -1 if event.keycode == KEY_Q else 1 if event.keycode == KEY_E else 0
	if by != 0:
		_step(by)
		get_viewport().set_input_as_handled()

# Clicks and taps that no button took land here: pick the object under them.
func _gui_input(event: InputEvent) -> void:
	if is_instance_valid(active_screen):
		return
	if event is InputEventMouseMotion:
		desk.hovered = desk.pick(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if desk.hovered >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit = desk.pick(event.position)
			if hit >= 0:
				_choose(hit)
				accept_event()
		elif desk_area.has_point(event.position):
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
					_step(-1)
					accept_event()
				MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
					_step(1)
					accept_event()

func _font() -> Font:
	return _pack().font if _pack().font != null else get_theme_default_font()

func _case(text: String) -> String:
	return text.to_upper() if _pack().hud.uppercase else text

func _box(fill: Color, shadow: bool = true) -> StyleBoxFlat:
	var pack = _pack()
	var box = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = pack.color("ink")
	box.set_border_width_all(int(pack.hud.border))
	box.set_corner_radius_all(int(pack.hud.radius))
	if shadow and float(pack.hud.shadow) > 0.0:
		box.shadow_color = Color(pack.color("ink"), 0.9)
		box.shadow_size = 1
		box.shadow_offset = Vector2.ONE * float(pack.hud.shadow)
	box.anti_aliasing = true
	return box

# Text in a size that shrinks until it fits the width it is given.
func _write(label: Label, text: String, text_size: float, tone: Color, width: float = 0.0, outline: int = 0, preserve_case: bool = false) -> void:
	var font = _font()
	var shown = text if preserve_case else _case(text)
	var scaled = int(text_size * clampf(float(_pack().hud.font_scale), 0.8, 1.15))
	while width > 0.0 and scaled > 11 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, scaled).x > width:
		scaled -= 1
	label.text = shown
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", scaled)
	label.add_theme_color_override("font_color", tone)
	label.add_theme_color_override("font_outline_color", _pack().color("ink"))
	label.add_theme_constant_override("outline_size", outline)

func _skin(button: Button, chosen: bool, text_size: int = 22) -> void:
	var pack = _pack()
	var fill = pack.color("ui_accent") if chosen else pack.color("ui_bg").lightened(0.1)
	var tone = _on(fill)
	button.add_theme_font_override("font", _font())
	button.add_theme_font_size_override("font_size", text_size)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, tone)
	button.add_theme_stylebox_override("normal", _box(fill, false))
	button.add_theme_stylebox_override("hover", _box(fill.lightened(0.14), false))
	button.add_theme_stylebox_override("pressed", _box(fill.darkened(0.2), false))
	var halo = _box(Color.TRANSPARENT, false)
	halo.draw_center = false
	halo.border_color = pack.color("ui_fg")
	halo.set_border_width_all(3)
	halo.set_expand_margin_all(4)
	halo.set_corner_radius_all(int(pack.hud.radius) + 4)
	button.add_theme_stylebox_override("focus", halo)

# Readable text colour on a fill: the pack's ink or foreground, whichever contrasts more.
func _on(fill: Color) -> Color:
	var ink = _pack().color("ink")
	var fg = _pack().color("ui_fg")
	return ink if absf(fill.get_luminance() - ink.get_luminance()) > absf(fill.get_luminance() - fg.get_luminance()) else fg

func _refresh() -> void:
	var pack = _pack()
	desk.select(pick)
	var score: int = main.best.get("endless_survival", 0)
	best_score.visible = score > 0
	_write(best_score, "Best score %d" % score, 15, pack.color("ui_accent"), 0.0, 5)
	# Saves from before run stats were kept have a score but no run line.
	var run: Dictionary = main.best_runs.get("endless_survival", {})
	best_run.visible = score > 0 and run.has("wave")
	_write(best_run, "Wave %d · %d kills · %d souls" % [run.get("wave", 0), run.get("kills", 0), run.get("souls", 0)], 13, pack.color("ui_fg"), 0.0, 4)
	for button in [controls, settings, credits, updates]:
		_skin(button, false, 20)
	_skin(go, true, 32)
	for arrow in [prev, next]:
		_skin(arrow, false, 30)
		arrow.add_theme_stylebox_override("normal", _box(pack.color("ui_bg").lightened(0.1)))
		arrow.visible = packs.size() > 1
	_layout()

func _layout() -> void:
	if play_actions == null or size.x <= 0.0:
		return
	var pack = _pack()
	var inset = TouchSticks.safe_insets(self)
	var left = inset[0] + EDGE
	var top = inset[1] + EDGE
	var right = size.x - inset[2] - EDGE
	var bottom = size.y - inset[3] - EDGE
	var centre = (left + right) * 0.5
	top_actions.reset_size()
	top_actions.position = Vector2(right - top_actions.size.x, top)
	best_score.position = top_actions.position + Vector2(0.0, top_actions.size.y + 9.0)
	best_score.size = Vector2(top_actions.size.x, 0.0)
	best_run.position = best_score.position + Vector2(0.0, best_score.get_combined_minimum_size().y + 2.0)
	best_run.size = Vector2(top_actions.size.x, 0.0)

	var text_left = left + 12.0
	var text_width = maxf(0.0, top_actions.position.x - text_left - 18.0)
	_write(title, "Paper, Plastic, Pew!", 52, pack.color("ui_accent"), text_width, 12)
	title.reset_size()
	title.position = Vector2(text_left, top + 10.0)
	title.pivot_offset = Vector2(0, title.size.y * 0.5)
	title.rotation_degrees = -float(pack.hud.tilt)
	var title_height = title.size.y + absf(sin(title.rotation)) * title.size.x * 0.5
	var world = pack.title if pack.tagline.is_empty() else "%s: %s" % [pack.title, pack.tagline]
	_write(subtitle, world, 22, pack.color("ui_fg"), text_width, 6, true)
	subtitle.position = Vector2(text_left, title.position.y + title_height + 4.0)
	subtitle.size = Vector2(text_width, 0.0)
	version_credit.visible = not main.app_version.is_empty()
	_write(version_credit, "v%s   ·" % main.app_version, 15, pack.color("ui_accent"), 0.0, 5, true)
	username.add_theme_font_override("font", _font())
	username.add_theme_font_size_override("font_size", version_credit.get_theme_font_size("font_size"))
	username.add_theme_color_override("font_color", pack.color("ui_accent"))
	username.add_theme_color_override("font_hover_color", pack.color("ui_fg"))
	username.add_theme_color_override("font_pressed_color", pack.color("ui_accent").darkened(0.18))
	username.add_theme_color_override("font_outline_color", pack.color("ink"))
	username.add_theme_constant_override("outline_size", 5)
	for state in ["normal", "hover", "pressed", "focus"]:
		username.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	cheat_notice.visible = main.cheats_unlocked
	_write(cheat_notice, "Cheat Mode unlocked", 14, pack.color("pickup_health"), 0.0, 5, true)
	credit_line.reset_size()
	credit_line.position = subtitle.position + Vector2(0.0, subtitle.size.y + 8.0)

	var arrow_size = 56.0
	var arrow_gap = 14.0
	var arrow_space = 2.0 * (arrow_size + arrow_gap) if prev.visible else 0.0
	play_actions.size = Vector2(minf(356.0, right - left - arrow_space), play_actions.get_combined_minimum_size().y)
	play_actions.position = Vector2(centre - play_actions.size.x * 0.5, bottom - play_actions.size.y)
	var stage_top = credit_line.position.y + credit_line.size.y + 12.0
	var stage_bottom = play_actions.position.y - 44.0
	desk_area = Rect2(left, stage_top, right - left, maxf(0.0, stage_bottom - stage_top))
	desk.frame(size, desk_area)

	prev.size = Vector2(arrow_size, arrow_size)
	next.size = prev.size
	var arrow_y = play_actions.position.y + (go.get_combined_minimum_size().y - arrow_size) * 0.5
	prev.position = Vector2(play_actions.position.x - arrow_size - arrow_gap, arrow_y)
	next.position = Vector2(play_actions.position.x + play_actions.size.x + arrow_gap, arrow_y)
