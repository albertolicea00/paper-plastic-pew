class_name Hud
extends Control
## In-game HUD. The layout never moves between dimensions; colours, font,
## corner radius, border, drop shadow and tilt come from the active pack's
## palette (ui_*) and "hud" block.

const METER_SIZE = Vector2(300, 34)
const SOUL_BLUE = Color("3288f5")
const PAUSE_WIDTH = 42.0
const STATUS_GAP = 10.0

var game: GameMatch
var banner = ""
var banner_sub = ""
var banner_left = 0.0
var banner_span = 1.0
# Where the last damage came from (horizontal world direction) and how long to show it.
var hurt_from = Vector3.ZERO
var hurt_left = 0.0
var sheet: VBoxContainer
var sheet_title: Label
var sheet_body: Label
var resume: Button
var restart: Button
var main_menu: Button
var cheat_button: Button
var credits_button: Button
var cheat_screen: CheatScreen
var upgrade_overlay: ColorRect
var abilities_overlay: ColorRect
var pause_button: Button
var abilities_button: Button
var abilities_summary: VBoxContainer
var summary_pack = ""
var summary_ranks: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_status_buttons()
	sheet = VBoxContainer.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.add_theme_constant_override("separation", 14)
	sheet.visible = false
	add_child(sheet)
	sheet_title = Label.new()
	sheet_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(sheet_title)
	sheet_body = Label.new()
	sheet_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(sheet_body)
	resume = _button("Resume", func(): game.set_paused(false))
	restart = _button("Restart", func(): game.main.start(game.config))
	_button("Controls", _info.bind("controls"))
	_button("Settings", _open_settings)
	main_menu = _button("Main Menu", func(): game.main.show_menu())
	credits_button = _button("Credits", _info.bind("credits"))
	cheat_button = _button("Cheat Mode", open_cheats)


func _build_status_buttons() -> void:
	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.tooltip_text = "Pause"
	pause_button.pressed.connect(game.set_paused.bind(true))
	abilities_button = Button.new()
	abilities_button.tooltip_text = "View abilities (B)"
	abilities_button.pressed.connect(game.set_abilities_open.bind(true))
	for button in [pause_button, abilities_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_child(button)
	abilities_summary = VBoxContainer.new()
	abilities_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	abilities_summary.add_theme_constant_override("separation", 6)
	abilities_button.add_child(abilities_summary)
	abilities_summary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	abilities_summary.offset_left = 12.0
	abilities_summary.offset_top = 8.0
	abilities_summary.offset_right = -12.0
	abilities_summary.offset_bottom = -8.0
	resized.connect(_layout_status)

func _soul_rect() -> Rect2:
	var inset = TouchSticks.safe_insets(self)
	return Rect2(Vector2(size.x - inset[2] - 24.0 - METER_SIZE.x - PAUSE_WIDTH - STATUS_GAP, inset[1] + 20.0), METER_SIZE)

func _layout_status() -> void:
	var souls = _soul_rect()
	pause_button.position = Vector2(souls.end.x + STATUS_GAP, souls.position.y)
	pause_button.size = Vector2(PAUSE_WIDTH, souls.size.y)
	abilities_button.position = souls.position + Vector2(0.0, souls.size.y + STATUS_GAP)
	abilities_button.size = Vector2(souls.size.x + PAUSE_WIDTH + STATUS_GAP, abilities_summary.get_combined_minimum_size().y + 18.0)

func _refresh_abilities_summary() -> void:
	var build = game.player.build
	var pack = game.dimensions.active
	if pack.id == summary_pack and build.ranks == summary_ranks:
		return
	summary_pack = pack.id
	summary_ranks = build.ranks.duplicate()
	_skin_status_button(pause_button, 24)
	_skin_status_button(abilities_button, 20)
	for child in abilities_summary.get_children():
		abilities_summary.remove_child(child)
		child.queue_free()
	_upgrade_label(abilities_summary, "Abilities  %d" % build.ranks.size(), 17, pack.color("ui_accent"))
	if build.ranks.is_empty():
		_upgrade_label(abilities_summary, "No upgrades yet", 14, pack.color("ui_fg"))
	else:
		var grid = GridContainer.new()
		grid.columns = 2
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 4)
		abilities_summary.add_child(grid)
		for id in build.ranks:
			var text = "%s  ·  Lv. %d" % [RunBuild.CARDS[id].name, build.rank(id)]
			var item = _upgrade_label(grid, text, 14, pack.color("ui_fg"), 143.0)
			item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_status()

func _skin_status_button(button: Button, text_size: int, primary: bool = false) -> void:
	var pack = game.dimensions.active
	var fill = pack.color("ui_accent") if primary else pack.color("ui_bg")
	var ink = pack.color("ink")
	var fg = pack.color("ui_fg")
	var text = ink if primary and absf(fill.get_luminance() - ink.get_luminance()) > absf(fill.get_luminance() - fg.get_luminance()) else fg
	for state in ["normal", "hover", "pressed", "disabled"]:
		var color = fill.lightened(0.12) if state == "hover" else fill
		button.add_theme_stylebox_override(state, _box(pack, color))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, text)
	button.add_theme_font_override("font", _font())
	button.add_theme_font_size_override("font_size", text_size)

func handle_touch_press(at: Vector2) -> bool:
	if not game.playing or not is_visible_in_tree():
		return false
	for button in [pause_button, abilities_button]:
		if button.get_global_rect().has_point(at):
			button.pressed.emit()
			return true
	return false

func show_abilities() -> void:
	var pack = game.dimensions.active
	var build = game.player.build
	abilities_overlay = ColorRect.new()
	abilities_overlay.color = Color(0.025, 0.035, 0.055, 0.84)
	add_child(abilities_overlay)
	abilities_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	abilities_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset = TouchSticks.safe_insets(self)
	center.offset_left = inset[0] + 18.0
	center.offset_top = inset[1] + 18.0
	center.offset_right = -inset[2] - 18.0
	center.offset_bottom = -inset[3] - 18.0
	var panel = PanelContainer.new()
	var frame = _box(pack, pack.color("ui_bg"))
	frame.set_content_margin_all(22.0)
	panel.add_theme_stylebox_override("panel", frame)
	var panel_width = minf(940.0, size.x - inset[0] - inset[2] - 36.0)
	panel.custom_minimum_size = Vector2(panel_width, 0.0)
	center.add_child(panel)

	# Every ability fits on one screen: a build holds at most 14 distinct cards,
	# so the list is two columns of one-line effects. Hover shows the details.
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	_upgrade_label(body, "Abilities", 34, pack.color("ui_accent"))
	_upgrade_label(body, "Upgrades %d / %d" % [build.picks, RunBuild.LIMIT], 15, pack.color("ui_fg"))
	var columns = 2 if panel_width >= 620.0 else 1
	var list = GridContainer.new()
	list.columns = columns
	list.add_theme_constant_override("h_separation", 8)
	list.add_theme_constant_override("v_separation", 8)
	body.add_child(list)
	if build.ranks.is_empty():
		_upgrade_label(body, "Collect souls and pick an upgrade to start your build.", 18, pack.color("ui_fg")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var entry_width = (panel_width - 44.0 - 8.0 * (columns - 1)) / columns
	for id in build.ranks:
		_add_ability_detail(list, build, id, entry_width)
	var close = Button.new()
	close.text = "Back to fight"
	close.custom_minimum_size.y = 48.0
	close.pressed.connect(game.set_abilities_open.bind(false))
	_skin_status_button(close, 22, true)
	body.add_child(close)
	close.grab_focus()

func _add_ability_detail(list: GridContainer, build: RunBuild, id: String, width: float) -> void:
	var pack = game.dimensions.active
	var card = PanelContainer.new()
	var style = _box(pack, pack.color("ui_bg").lightened(0.06))
	style.set_content_margin_all(8.0)
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size.x = width
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = build.description(id)
	list.add_child(card)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(AbilityIcon.make(id, pack, 40.0))
	var text_width = width - 16.0 - 50.0
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(content)
	var header = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)
	var rank = "Rank %d / %d" % [build.rank(id), build.cap(id)]
	var name = _upgrade_label(header, RunBuild.CARDS[id].name, 19, pack.color("ui_fg"), text_width - _font().get_string_size(_case(rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x - 12.0)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_upgrade_label(header, rank, 14, pack.color("ui_accent"))
	_upgrade_label(content, build.current_effect(id), 15, pack.color("ui_accent"), text_width).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func hide_abilities() -> void:
	if is_instance_valid(abilities_overlay):
		abilities_overlay.hide()
		abilities_overlay.queue_free()
		abilities_overlay = null

func show_upgrades(cards: Array) -> void:
	hide_upgrades()
	var pack = game.dimensions.active
	upgrade_overlay = ColorRect.new()
	upgrade_overlay.color = Color(0.025, 0.035, 0.055, 0.82)
	add_child(upgrade_overlay)
	upgrade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	upgrade_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset = TouchSticks.safe_insets(self)
	center.offset_left = inset[0]
	center.offset_top = inset[1]
	center.offset_right = -inset[2]
	center.offset_bottom = -inset[3]
	var available_width = size.x - inset[0] - inset[2]
	var compact = available_width < 760
	var panel = PanelContainer.new()
	var panel_style = _box(pack, pack.color("ui_bg"))
	panel_style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	_upgrade_label(column, "Choose an upgrade", 38 if not compact else 30, pack.color("ui_fg"))
	var build = game.player.build
	_upgrade_label(column, "Pick %d / %d" % [build.picks + 1, RunBuild.LIMIT], 16, pack.color("ui_accent"))
	if build.picks > 0:
		var slots = "Families %d / %d    ·    Fusions %d / %d" % [build.families, RunBuild.FAMILY_LIMIT, build.fusions, RunBuild.FUSION_LIMIT]
		_upgrade_label(column, slots, 15, pack.color("ui_fg"))
	var row = BoxContainer.new()
	row.vertical = compact
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	var buttons: Array[Button] = []
	var card_width = minf(300, available_width - 64) if compact else 232.0
	for id in cards:
		var button = Button.new()
		button.custom_minimum_size = Vector2(card_width, 112 if compact else 204)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var fill = pack.color("ui_bg").lightened(0.08)
		button.add_theme_stylebox_override("normal", _box(pack, fill))
		button.add_theme_stylebox_override("hover", _box(pack, fill.lightened(0.10)))
		button.add_theme_stylebox_override("pressed", _box(pack, fill.darkened(0.12)))
		var focus_style = _box(pack, Color.TRANSPARENT)
		focus_style.draw_center = false
		focus_style.border_color = pack.color("ui_accent")
		focus_style.set_border_width_all(3)
		button.add_theme_stylebox_override("focus", focus_style)
		button.pressed.connect(game.choose_upgrade.bind(id))
		row.add_child(button)
		buttons.append(button)

		# Wide cards stack the icon above the text; compact ones put it beside.
		var face = BoxContainer.new()
		face.vertical = not compact
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.alignment = BoxContainer.ALIGNMENT_CENTER
		face.add_theme_constant_override("separation", 12 if compact else 8)
		button.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.offset_left = 16
		face.offset_right = -16
		var icon = AbilityIcon.make(id, pack, 64.0 if compact else 58.0)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.add_child(icon)
		var text_width = card_width - 32.0 - (76.0 if compact else 0.0)
		var content = VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 5)
		face.add_child(content)
		var card: Dictionary = RunBuild.CARDS[id]
		var caption = "Rank %d / %d" % [build.rank(id) + 1, build.cap(id)]
		if card.has("requires"):
			var source = card.requires.keys().map(func(key): return RunBuild.CARDS[key].family)
			caption = "Fusion · " + " + ".join(source)
		elif card.has("family"):
			caption = "%s   ·   %s" % [card.family, caption]
		_upgrade_label(content, caption, 15, pack.color("ui_accent"), text_width)
		_upgrade_label(content, card.name, 24, pack.color("ui_fg"), text_width)
		var detail = _upgrade_label(content, build.preview(id), 16, pack.color("ui_fg"))
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	for i in buttons.size():
		var before = buttons[posmod(i - 1, buttons.size())]
		var after = buttons[(i + 1) % buttons.size()]
		if compact:
			buttons[i].focus_neighbor_top = buttons[i].get_path_to(before)
			buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(after)
		else:
			buttons[i].focus_neighbor_left = buttons[i].get_path_to(before)
			buttons[i].focus_neighbor_right = buttons[i].get_path_to(after)
	buttons[0].grab_focus()

func hide_upgrades() -> void:
	if is_instance_valid(upgrade_overlay):
		upgrade_overlay.hide()
		upgrade_overlay.queue_free()
		upgrade_overlay = null

func _upgrade_label(parent: Control, text: String, text_size: int, color: Color, width: float = 0.0) -> Label:
	var label = Label.new()
	label.text = _case(text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font = _font()
	while width > 0.0 and text_size > 10 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, text_size).x > width:
		text_size -= 1
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _info(which: String) -> void:
	var screen = InfoScreen.new()
	add_child(screen)
	screen.open(game.dimensions.active, which, _restore_pause_focus)

func open_cheats() -> void:
	if not game.main.cheats_unlocked or not game.paused or game.over or is_instance_valid(cheat_screen):
		return
	sheet.hide()
	cheat_screen = CheatScreen.new()
	add_child(cheat_screen)
	cheat_screen.closed.connect(close_cheats)
	cheat_screen.open(game)

func close_cheats() -> void:
	if not is_instance_valid(cheat_screen):
		return
	cheat_screen.hide()
	cheat_screen.queue_free()
	cheat_screen = null
	if game.paused and not game.over:
		show_sheet("Paused", "")
		cheat_button.grab_focus()

func _restore_pause_focus() -> void:
	if sheet.visible:
		if game.over:
			restart.grab_focus()
		else:
			resume.grab_focus()

func _open_settings() -> void:
	var screen = SettingsScreen.new()
	add_child(screen)
	screen.open(game.main, game.dimensions.active, _restore_pause_focus)

func _button(text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 64)
	button.pressed.connect(action)
	sheet.add_child(button)
	return button

func announce(text: String, sub: String = "", seconds: float = 1.6) -> void:
	banner = text
	banner_sub = sub
	banner_left = seconds
	banner_span = seconds

## Pause / result sheet. An empty title hides it.
func show_sheet(title: String, body: String) -> void:
	sheet.visible = title != ""
	if not sheet.visible:
		return
	var pack = game.dimensions.active
	sheet_title.text = _case(title)
	sheet_body.text = body
	sheet_body.visible = body != ""
	resume.visible = not game.over
	credits_button.visible = game.over
	if game.over:
		sheet.move_child(main_menu, restart.get_index() + 1)
	cheat_button.visible = game.paused and game.main.cheats_unlocked and not game.over
	var font = _font()
	sheet_title.add_theme_font_override("font", font)
	sheet_title.add_theme_font_size_override("font_size", 64)
	sheet_title.add_theme_color_override("font_color", pack.color("ui_accent"))
	sheet_title.add_theme_color_override("font_outline_color", pack.color("ink"))
	sheet_title.add_theme_constant_override("outline_size", 12)
	sheet_body.add_theme_font_override("font", font)
	sheet_body.add_theme_font_size_override("font_size", 28)
	sheet_body.add_theme_color_override("font_color", pack.color("ui_fg"))
	sheet_body.add_theme_color_override("font_outline_color", pack.color("ink"))
	sheet_body.add_theme_constant_override("outline_size", 8)
	for child in sheet.get_children():
		if child is Button:
			child.add_theme_font_override("font", font)
			child.add_theme_font_size_override("font_size", 28)
			child.add_theme_color_override("font_color", pack.color("ui_fg"))
			child.add_theme_color_override("font_hover_color", pack.color("ui_accent"))
			child.add_theme_stylebox_override("normal", _box(pack, pack.color("ui_bg")))
			child.add_theme_stylebox_override("hover", _box(pack, pack.color("ui_bg").lightened(0.15)))
			child.add_theme_stylebox_override("pressed", _box(pack, pack.color("ui_accent").darkened(0.3)))
			var focus_style = _box(pack, Color.TRANSPARENT)
			focus_style.draw_center = false
			focus_style.border_color = pack.color("ui_accent")
			child.add_theme_stylebox_override("focus", focus_style)
	_restore_pause_focus()

func _font() -> Font:
	var pack = game.dimensions.active
	return pack.font if pack.font != null else get_theme_default_font()

func _case(text: String) -> String:
	return text.to_upper() if game.dimensions.active.hud.uppercase else text

func _box(pack: DimensionPack, fill: Color) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = pack.color("ink")
	box.set_border_width_all(int(pack.hud.border))
	box.set_corner_radius_all(int(pack.hud.radius))
	box.shadow_color = Color(pack.color("ink"), 0.9)
	box.shadow_size = 1 if float(pack.hud.shadow) > 0.0 else 0
	box.shadow_offset = Vector2.ONE * float(pack.hud.shadow)
	box.anti_aliasing = true
	return box

## Flag the direction damage came from, for the hurt arrow.
func hit_from(world_pos: Vector3) -> void:
	var to = world_pos - game.player.global_position
	to.y = 0.0
	if to.length_squared() > 0.001:
		hurt_from = to.normalized()
		hurt_left = 1.1

# Screen bearing of a horizontal world direction, 0 = toward the top of the
# screen (where the camera looks), growing clockwise. Works in every view.
func _bearing(dir: Vector3) -> float:
	var basis = game.camera.global_transform.basis
	var right = Vector2(basis.x.x, basis.x.z)
	var ahead = Vector2(-basis.z.x, -basis.z.z)
	if ahead.length_squared() < 0.0001:
		ahead = Vector2(basis.y.x, basis.y.z)
	var flat = Vector2(dir.x, dir.z)
	return atan2(flat.dot(right.normalized()), flat.dot(ahead.normalized()))

func _process(delta: float) -> void:
	_refresh_abilities_summary()
	pause_button.disabled = not game.playing
	abilities_button.disabled = not game.playing
	banner_left = maxf(0.0, banner_left - delta / maxf(Engine.time_scale, 0.01))
	# Blink Restart on the Game Over sheet so the player sees the main action.
	if restart != null:
		restart.modulate.a = (0.5 + 0.5 * absf(sin(Time.get_ticks_msec() * 0.006))) if (sheet.visible and game.over) else 1.0
	hurt_left = maxf(0.0, hurt_left - delta)
	queue_redraw()

func _panel(rect: Rect2, fill: Color, tilt: float) -> void:
	var pack = game.dimensions.active
	draw_set_transform(rect.get_center(), deg_to_rad(tilt * float(pack.hud.tilt)), Vector2.ONE)
	draw_style_box(_box(pack, fill), Rect2(-rect.size * 0.5, rect.size))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _text(at: Vector2, text: String, text_size: int, tone: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0, max_width: float = 0.0) -> void:
	var pack = game.dimensions.active
	var font = _font()
	var scaled = int(text_size * float(pack.hud.font_scale))
	var shown = _case(text)
	# Shrink long names (some dimensions rename weapons) so they never overrun.
	while max_width > 0.0 and scaled > 10 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, scaled).x > max_width:
		scaled -= 1
	var width = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, scaled).x
	var origin = at - Vector2(width * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0), 0)
	if outline > 0:
		draw_string_outline(font, origin, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, scaled, outline, pack.color("ink"))
	draw_string(font, origin, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, scaled, tone)

func _bar(rect: Rect2, ratio: float, tone: Color) -> void:
	var pack = game.dimensions.active
	_panel(rect, pack.color("ui_bg"), 0.0)
	var inner = rect.grow(-float(pack.hud.border) - 2.0)
	inner.size.x *= clampf(ratio, 0.0, 1.0)
	if inner.size.x > 1.0:
		var fill = StyleBoxFlat.new()
		fill.bg_color = tone
		fill.set_corner_radius_all(int(maxf(0.0, float(pack.hud.radius) - float(pack.hud.border) - 2.0)))
		draw_style_box(fill, inner)

# A chevron at the screen edge pointing outward along `bearing` (0 = up).
func _edge_marker(bearing: float, tone: Color, strength: float, big: bool = false) -> void:
	var inset = TouchSticks.safe_insets(self)
	var centre = Vector2((inset[0] + size.x - inset[2]) * 0.5, (inset[1] + size.y - inset[3]) * 0.5)
	var radius = Vector2(size.x * 0.5 - inset[0] - 70.0, size.y * 0.5 - inset[1] - 70.0)
	var dir = Vector2(sin(bearing), -cos(bearing))
	var at = centre + dir * radius
	var out = dir
	var side = Vector2(-dir.y, dir.x)
	var span = (18.0 if big else 12.0) * clampf(strength, 0.3, 1.0)
	var alpha = Color(tone, clampf(strength, 0.0, 1.0))
	var ink = Color(game.dimensions.active.color("ink"), alpha.a)
	for scale in ([4.0, 2.0] if big else [3.0, 1.5]):
		var colour = ink if scale > 2.5 else alpha
		draw_line(at - side * span - out * span * 0.3, at + out * span, colour, scale, true)
		draw_line(at + side * span - out * span * 0.3, at + out * span, colour, scale, true)

func _draw() -> void:
	if game == null or game.player == null:
		return
	var pack = game.dimensions.active
	var inset = TouchSticks.safe_insets(self)
	var left = inset[0] + 24.0
	var top = inset[1] + 20.0
	var player = game.player
	var fg = pack.color("ui_fg")
	var accent = pack.color("ui_accent")
	var director = game.director
	# Optional FPS counter, bottom left (Settings → Show FPS).
	if game.main.settings.get("fps", false):
		_text(Vector2(left, size.y - inset[3] - 16.0), "%d FPS" % Engine.get_frames_per_second(), 16, Color(fg, 0.8), HORIZONTAL_ALIGNMENT_LEFT, 5)
	# Health, dash cooldown, and weapon on the left.
	_bar(Rect2(Vector2(left, top), METER_SIZE), player.health / player.max_health, pack.color("ui_danger") if player.health < 35 else pack.color("pickup_health"))
	_text(Vector2(left + 14, top + 25), "%d" % ceilf(player.health), 20, fg, HORIZONTAL_ALIGNMENT_LEFT, 6)
	_bar(Rect2(left, top + 39, 180, 14), 1.0 - player.dash_wait / player.dash_cooldown, accent)
	_panel(Rect2(left, top + 63, 210, 44), pack.color("ui_bg"), -1.0)
	_text(Vector2(left + 14, top + 94), pack.label(player.weapon_id, game.weapons[player.weapon_id].name), 22, accent, HORIZONTAL_ALIGNMENT_LEFT, 0, 182.0)

	var souls = _soul_rect()
	var maxed = player.build.picks >= RunBuild.LIMIT
	var progress = "Build complete" if maxed else "Souls  %d / %d" % [mini(game.souls, game.soul_target), game.soul_target]
	_bar(souls, 1.0 if maxed else float(game.souls) / game.soul_target, SOUL_BLUE)
	_text(souls.position + Vector2(14, 25), progress, 20, fg, HORIZONTAL_ALIGNMENT_LEFT, 6, souls.size.x - 28.0)

	var middle = size.x * 0.5
	_panel(Rect2(middle - 150, top, 300, 46), pack.color("ui_bg"), 1.0)
	_text(Vector2(middle - 134, top + 32), "Wave %d" % director.wave, 24, accent)
	_text(Vector2(middle + 134, top + 32), "%d" % game.score, 24, fg, HORIZONTAL_ALIGNMENT_RIGHT)
	if is_instance_valid(director.boss) and director.boss.alive:
		_bar(Rect2(middle - 220, top + 58, 440, 30), director.boss.health / director.boss.max_health, pack.color(director.boss.spec.look.color))
		_text(Vector2(middle, top + 80), director.boss.display_name(), 18, fg, HORIZONTAL_ALIGNMENT_CENTER, 5, 410.0)
	if game.shifting:
		var warn = director.shift_timer < 3.0
		_text(Vector2(middle, top + 112), "Shift in %d" % ceilf(director.shift_timer) if warn else pack.title, 30 if warn else 20, accent if warn else fg, HORIZONTAL_ALIGNMENT_CENTER, 8)
	# Behind and weapon views aim down the middle of the screen.
	if game.view != "top" and player.alive and game.playing:
		var centre = size * 0.5
		for arm in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(centre + arm * 7.0, centre + arm * 19.0, pack.color("ink"), 6.0, true)
			draw_line(centre + arm * 8.0, centre + arm * 18.0, accent, 3.0, true)
	# Edge chevrons for nearby threats you cannot see, in the body-locked views.
	if game.view != "top" and player.alive and game.playing:
		var near = game.actors.filter(func(a): return a.alive and a.team != player.team)
		near.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
		for enemy in near.slice(0, 5):
			var dir = enemy.global_position - player.global_position
			# Only flag what is off to the side or behind, not what is dead ahead.
			if absf(_bearing(dir)) > 0.5:
				_edge_marker(_bearing(dir), pack.color("ui_danger"), 0.55)
	# Hurt arrow: where the last hit came from, in every view.
	if hurt_left > 0.0 and player.alive and game.playing:
		_edge_marker(_bearing(hurt_from), pack.color("ui_danger"), hurt_left / 1.1, true)
	# Announcement banner.
	if banner_left > 0.0 and game.playing:
		var age = banner_span - banner_left
		var pop = minf(1.0, age * 8.0) * minf(1.0, banner_left * 4.0)
		var at = Vector2(middle, size.y * 0.3)
		draw_set_transform(at, deg_to_rad(-2.0 * float(pack.hud.tilt)), Vector2.ONE * (0.6 + 0.4 * pop))
		var tone = Color(accent, pop)
		var font = _font()
		var shown = _case(banner)
		var width = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
		draw_string_outline(font, Vector2(-width * 0.5, 0), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, 14, Color(pack.color("ink"), pop))
		draw_string(font, Vector2(-width * 0.5, 0), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, tone)
		if banner_sub != "":
			var sub_width = font.get_string_size(banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			draw_string_outline(font, Vector2(-sub_width * 0.5, 44), banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 8, Color(pack.color("ink"), pop))
			draw_string(font, Vector2(-sub_width * 0.5, 44), banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(fg, pop))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
