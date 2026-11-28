class_name MainMenu
extends Control
## Main menu: the Workbench. A 3D artist's desk (ui/menu/desk.gd) carries one
## object per dimension pack; picking one lifts it and themes the whole menu
## with that pack. Contract with core/main.gd: setup(main) is called before
## the node enters the tree, and start_requested carries a match config:
## {dimension: <pack id>}
## Developer arguments: --menu-pick=<pack id>
##   --menu-objects=<kind,kind,...> (force desk objects by pack order)
##   --menu-start (press Start after a moment, for automated checks)

signal start_requested(config: Dictionary)

const SUBTITLE = "A multiverse twin-stick shooter where the entire world—art, animation, sound, and vibe—shifts mid-fight across Paper Plastic dimensions"
const SIDE = 404.0
const SIDE_PADDING = 14.0
const EDGE = 16.0

var main: Node
var packs: Array = []
var pick = 0
var desk: MenuDesk
var title: Label
var subtitle: Label
var version_credit: Label
var card: PanelContainer
var card_name: Label
var card_family: Label
var card_tagline: Label
var prev: Button
var next: Button
var side: PanelContainer
var side_content: VBoxContainer
var survival_title: Label
var best_score: Label
var info_buttons: Array[Button] = []
var go: Button
var quit: Button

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
	subtitle.clip_text = false
	subtitle.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	version_credit = _label(self, HORIZONTAL_ALIGNMENT_LEFT)
	_build_card()
	_build_side()
	resized.connect(_layout)
	_refresh()
	_layout()
	go.grab_focus.call_deferred()
	if options.has("menu-start"):
		get_tree().create_timer(0.6).timeout.connect(_start)
	if options.has("menu-info"):
		var screen = InfoScreen.new()
		add_child(screen)
		screen.open(_pack(), options.get("menu-info", "controls"), func(): go.grab_focus())
		if options.has("menu-device"):
			screen.call_deferred("_switch", options.get("menu-device", "keyboard"))
	if options.has("menu-settings"):
		_open_settings()

func _build_card() -> void:
	prev = _button("<", func(): _step(-1))
	next = _button(">", func(): _step(1))
	for arrow in [prev, next]:
		# Keyboard and gamepad change dimension with left/right instead.
		arrow.focus_mode = Control.FOCUS_NONE
		add_child(arrow)
	card = PanelContainer.new()
	add_child(card)
	var lines = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(lines)
	card_family = _label(lines)
	card_name = _label(lines)
	card_tagline = _label(lines)

func _build_side() -> void:
	side = PanelContainer.new()
	add_child(side)
	# A scroll wrapper so the lower buttons (Credits, Quit) are never clipped
	# when the panel is short or the fonts are tall.
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	side_content = VBoxContainer.new()
	side_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_content.add_theme_constant_override("separation", 6)
	scroll.add_child(side_content)
	survival_title = _label(side_content, HORIZONTAL_ALIGNMENT_LEFT)
	survival_title.custom_minimum_size.y = 38
	best_score = _label(side_content, HORIZONTAL_ALIGNMENT_LEFT)
	best_score.custom_minimum_size.y = 28
	go = _button("", _start)
	go.custom_minimum_size = Vector2(0, 64)
	side_content.add_child(go)
	var settings = _button("Settings", _open_settings)
	settings.custom_minimum_size = Vector2(0, 50)
	side_content.add_child(settings)
	var info = _row(side_content)
	var controls = _button("Controls", func(): _info("controls"))
	var credits = _button("Credits", func(): _info("credits"))
	for button in [controls, credits]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(button)
	info_buttons = [controls, credits, settings]
	quit = _button("Quit", func(): get_tree().quit())
	quit.visible = not (OS.has_feature("mobile") or OS.has_feature("web"))
	side_content.add_child(quit)

# Credits / Controls overlay, themed by the picked dimension.
func _info(which: String) -> void:
	var screen = InfoScreen.new()
	add_child(screen)
	screen.open(_pack(), which, func(): go.grab_focus())

func _open_settings() -> void:
	var screen = SettingsScreen.new()
	add_child(screen)
	screen.open(main, _pack(), func(): go.grab_focus())

func _row(parent: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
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
	button.pressed.connect(_refresh)
	return button

func _pack() -> DimensionPack:
	return packs[pick]

func _step(by: int) -> void:
	_choose(posmod(pick + by, packs.size()))

func _choose(index: int) -> void:
	if index == pick:
		return
	pick = index
	main.sfx.play("swap")
	_refresh()
	_layout()

func _start() -> void:
	start_requested.emit({"dimension": _pack().id})

func _input(event: InputEvent) -> void:
	var by = 0
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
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
	if event is InputEventMouseMotion:
		desk.hovered = desk.pick(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if desk.hovered >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit = desk.pick(event.position)
		if hit >= 0:
			_choose(hit)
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
	var fg = pack.color("ui_fg")
	var accent = pack.color("ui_accent")
	desk.select(pick)
	var panel = _box(Color(pack.color("ui_bg"), 0.94))
	panel.set_content_margin_all(SIDE_PADDING)
	side.add_theme_stylebox_override("panel", panel)
	var plate = _box(Color(pack.color("ui_bg"), 0.94))
	plate.content_margin_left = 18
	plate.content_margin_right = 18
	plate.content_margin_top = 8
	plate.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", plate)
	_write(survival_title, "Endless Survival", 27, fg)
	var score: int = main.best.get("endless_survival", 0)
	best_score.visible = score > 0
	_write(best_score, "Best score %d" % score, 18, accent)
	for button in info_buttons:
		_skin(button, false, 20)
		button.text = _case(button.text)
	_skin(go, true, 30)
	go.text = _case("Start")
	_skin(quit, false, 18)
	quit.text = _case("Quit")
	for arrow in [prev, next]:
		_skin(arrow, false, 30)
		arrow.add_theme_stylebox_override("normal", _box(pack.color("ui_bg").lightened(0.1)))
		arrow.visible = packs.size() > 1
	_layout()

func _layout() -> void:
	if side == null or size.x <= 0.0:
		return
	var pack = _pack()
	var inset = TouchSticks.safe_insets(self)
	var left = inset[0] + EDGE
	var top = inset[1] + EDGE
	var right = size.x - inset[2] - EDGE
	var bottom = size.y - inset[3] - EDGE
	var wide = minf(SIDE, size.x * 0.44)
	side.position = Vector2(right - wide, top)
	var panel_height = side_content.get_combined_minimum_size().y + SIDE_PADDING * 2.0
	side.size = Vector2(wide, minf(panel_height, bottom - top))
	var open = Rect2(left, top, right - wide - EDGE - left, bottom - top)
	# Title, top left of the open area.
	_write(title, "Paper, Plastic, Pew!", 52, pack.color("ui_accent"), open.size.x - 24.0, 12)
	title.reset_size()
	title.position = Vector2(left + 12.0, top + 10.0)
	title.pivot_offset = Vector2(0, title.size.y * 0.5)
	title.rotation_degrees = -float(pack.hud.tilt)
	var text_width = maxf(0.0, open.size.x - 24.0)
	var title_height = title.size.y + absf(sin(title.rotation)) * title.size.x * 0.5
	_write(subtitle, SUBTITLE, 18, pack.color("ui_fg"), 0.0, 6, true)
	subtitle.position = Vector2(title.position.x, title.position.y + title_height + 4.0)
	subtitle.size = Vector2(minf(text_width, 680.0), 0.0)
	var credit = "by @albertolicea00"
	if main.app_version != "":
		credit = "v%s   ·   %s" % [main.app_version, credit]
	_write(version_credit, credit, 15, pack.color("ui_accent"), text_width, 5, true)
	version_credit.position = subtitle.position + Vector2(0.0, subtitle.size.y + 8.0)
	version_credit.size = Vector2(text_width, 0.0)
	# Name card with prev/next, bottom centre of the open area.
	var arrow = Vector2(64, 64)
	var plate_wide = clampf(open.size.x - arrow.x * 2.0 - 40.0, 240.0, 520.0)
	var text_room = plate_wide - 40.0
	_write(card_family, "%s family  -  %d of %d" % [pack.family, pick + 1, packs.size()], 14, pack.color("ui_accent"), text_room)
	_write(card_name, pack.title, 32, pack.color("ui_fg"), text_room)
	_write(card_tagline, pack.tagline, 16, Color(pack.color("ui_fg"), 0.85), text_room)
	card_tagline.visible = pack.tagline != ""
	card.size = Vector2(plate_wide, 0)
	card.reset_size()
	card.size.x = plate_wide
	card.position = Vector2(open.get_center().x - plate_wide * 0.5, bottom - card.size.y - 4.0)
	prev.size = arrow
	next.size = arrow
	prev.position = Vector2(card.position.x - arrow.x - 12.0, card.position.y + (card.size.y - arrow.y) * 0.5)
	next.position = Vector2(card.position.x + plate_wide + 12.0, prev.position.y)
	# The desk shows through between the title and the card.
	var stage_top = version_credit.position.y + version_credit.size.y + 8.0
	desk.frame(size, Rect2(open.position.x, stage_top, open.size.x, card.position.y - stage_top))
	queue_redraw()

func _process(_delta: float) -> void:
	queue_redraw()

# Name tags under the objects still lying on the desk.
func _draw() -> void:
	if desk == null or desk.objects.size() != packs.size() or not desk.settled:
		return
	var pack = _pack()
	var font = _font()
	for i in packs.size():
		if i == pick:
			continue
		var text = _case(packs[i].title)
		var at = desk.tag_point(i)
		var width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var tag = Rect2(at.x - width * 0.5 - 10.0, at.y - 13.0, width + 20.0, 26.0)
		# Tags never slide under the side panel or the name card.
		if tag.end.x > side.position.x - 4.0 or tag.position.x < 0.0 or tag.end.y > card.position.y - 4.0:
			continue
		var box = _box(Color(pack.color("ui_bg"), 0.85 if i != desk.hovered else 1.0), false)
		box.set_border_width_all(mini(2, int(pack.hud.border)))
		box.set_corner_radius_all(mini(13, int(pack.hud.radius)))
		draw_style_box(box, tag)
		draw_string(font, Vector2(tag.position.x + 10.0, tag.position.y + 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, pack.color("ui_accent") if i == desk.hovered else pack.color("ui_fg"))
