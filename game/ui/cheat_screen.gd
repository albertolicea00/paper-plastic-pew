class_name CheatScreen
extends ColorRect
## Pause-only controls for setting up repeatable playtest scenarios.

signal closed

var game: GameMatch
var status: Label
var tabs: TabContainer
var ability: OptionButton
var rank: SpinBox
var wave: SpinBox
var enemy: OptionButton
var dimension: OptionButton
var souls: SpinBox
var health: SpinBox

func open(match_game: GameMatch) -> void:
	game = match_game
	var pack = game.dimensions.active
	color = Color(pack.color("ink"), 0.85)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = game.hud._font()
	theme.default_font_size = 18
	for type in ["Label", "Button", "OptionButton", "LineEdit", "CheckButton"]:
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			theme.set_color(state, type, pack.color("ui_fg"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill = pack.color("ui_bg").lightened(0.16 if state == "hover" else 0.08)
		var style = game.hud._box(pack, fill)
		style.shadow_size = 0
		style.set_content_margin_all(10.0)
		theme.set_stylebox(state, "Button", style)
		theme.set_stylebox(state, "OptionButton", style)
	var input_style = game.hud._box(pack, pack.color("ui_bg").lightened(0.06))
	input_style.shadow_size = 0
	input_style.set_content_margin_all(8.0)
	theme.set_stylebox("normal", "LineEdit", input_style)
	var centre = CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset = TouchSticks.safe_insets(self)
	centre.offset_left = inset[0] + 16.0
	centre.offset_top = inset[1] + 16.0
	centre.offset_right = -inset[2] - 16.0
	centre.offset_bottom = -inset[3] - 16.0
	var panel = PanelContainer.new()
	var frame = game.hud._box(pack, pack.color("ui_bg"))
	frame.set_content_margin_all(20.0)
	panel.add_theme_stylebox_override("panel", frame)
	panel.custom_minimum_size = Vector2(minf(930.0, size.x - inset[0] - inset[2] - 32.0), minf(550.0, size.y - inset[1] - inset[3] - 32.0))
	centre.add_child(panel)
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	var title = _label(body, "Cheat Mode")
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", pack.color("ui_accent"))
	status = _label(body, "")
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL
	body.add_child(tabs)
	_build_tab(_page(tabs, "Abilities"))
	_wave_tab(_page(tabs, "Waves & enemies"))
	_player_tab(_page(tabs, "Player"))
	_refresh_stats()
	var back = _button(body, "Back to pause", func(): closed.emit())
	game.hud._skin_status_button(back, 22, true)
	back.grab_focus()

func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll = ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(margin)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return column

func _build_tab(column: VBoxContainer) -> void:
	_label(column, "Set a card's rank directly. Rank 0 removes it.")
	ability = _choice(column, RunBuild.CARDS.keys(), func(id): return RunBuild.CARDS[id].name)
	ability.item_selected.connect(func(_index): _refresh_rank())
	var controls = _row(column)
	_label(controls, "Rank")
	rank = _number(controls, 0, 4)
	_button(controls, "Apply rank", func(): _set_rank(int(rank.value)))
	_button(controls, "Max selected", func(): _set_rank(int(rank.max_value)))
	_button(controls, "Remove", func(): _set_rank(0))
	_button(column, "Reset build", func():
		game.cheats.reset_build()
		_refresh_stats()
	)
	_label(column, "Adding a fusion grants its prerequisites. This editor can combine any number of families.", true)

func _wave_tab(column: VBoxContainer) -> void:
	var waves = _row(column)
	_label(waves, "Wave")
	wave = _number(waves, 1, 10000)
	_button(waves, "Jump to wave", func(): _jump(int(wave.value)))
	_button(waves, "Next wave", func(): _jump(game.director.wave + 1))
	_checkbox(column, "Freeze wave progression", game.cheats.freeze_waves, game.cheats.set_wave_freeze)
	var enemies = _row(column)
	enemy = _choice(enemies, game.kinds.keys().filter(func(id): return id != "player"), func(id): return game.kinds[id].name)
	_button(enemies, "Spawn enemy", func():
		game.cheats.spawn_enemy(enemy.get_item_metadata(enemy.selected))
		_refresh_stats()
	)
	_button(enemies, "Clear arena", func():
		game.cheats.clear_arena()
		_refresh_stats()
	)
	var worlds = _row(column)
	dimension = _choice(worlds, game.dimensions.ids(), func(id): return game.dimensions.by_id(id).title)
	dimension.select(game.dimensions.ids().find(game.dimensions.active.id))
	_button(worlds, "Shift dimension", func():
		game.cheats.shift_dimension(dimension.get_item_metadata(dimension.selected))
		_refresh_stats()
	)

func _player_tab(column: VBoxContainer) -> void:
	var bank = _row(column)
	_label(bank, "Souls")
	souls = _number(bank, 0, 1000000)
	_button(bank, "Set souls", func(): _set_souls(int(souls.value)))
	_button(bank, "+ Next draft cost", func(): _set_souls(game.souls + game.soul_target))
	_button(bank, "Clear souls", func(): _set_souls(0))
	var vitals = _row(column)
	_label(vitals, "Health")
	health = _number(vitals, 0, game.player.max_health)
	_button(vitals, "Set health", func(): _set_health(health.value))
	_button(vitals, "Full health", func(): _set_health(game.player.max_health))
	_button(vitals, "1 HP", func(): _set_health(1.0))
	_checkbox(column, "Infinite health", game.cheats.infinite_health, game.cheats.set_infinite_health)
	_label(column, "Setting health to 0 ends the run.")

func _refresh_rank() -> void:
	var id: String = ability.get_item_metadata(ability.selected)
	rank.max_value = game.player.build.cap(id)
	rank.set_value_no_signal(game.player.build.rank(id))

func _refresh_stats() -> void:
	status.text = "Wave %d   ·   %d enemies   ·   %d souls   ·   %.0f HP" % [game.director.wave, game.director.hostiles, game.souls, game.player.health]
	if game.cheats.used:
		status.text += "   ·   Test run"
	_refresh_rank()
	wave.set_value_no_signal(maxi(1, game.director.wave))
	souls.set_value_no_signal(game.souls)
	health.max_value = game.player.max_health
	health.set_value_no_signal(game.player.health)

func _set_rank(value: int) -> void:
	game.cheats.set_rank(ability.get_item_metadata(ability.selected), value)
	_refresh_stats()

func _jump(value: int) -> void:
	game.cheats.jump_to_wave(value)
	_refresh_stats()

func _set_souls(value: int) -> void:
	game.cheats.set_souls(value)
	_refresh_stats()

func _set_health(value: float) -> void:
	game.cheats.set_health(value)
	if not game.over:
		_refresh_stats()

func _label(parent: Control, text: String, wrap: bool = false) -> Label:
	var label = Label.new()
	label.text = text
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _row(parent: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row

func _choice(parent: Control, ids: Array, title: Callable) -> OptionButton:
	var option = OptionButton.new()
	option.custom_minimum_size = Vector2(190, 48)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in ids:
		option.add_item(title.call(id))
		option.set_item_metadata(option.item_count - 1, id)
	option.select(0)
	parent.add_child(option)
	return option

func _number(parent: Control, minimum: int, maximum: float) -> SpinBox:
	var field = SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.custom_minimum_size = Vector2(112, 48)
	parent.add_child(field)
	return field

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 48)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _checkbox(parent: Control, text: String, value: bool, action: Callable) -> void:
	var check = CheckButton.new()
	check.text = text
	check.button_pressed = value
	check.custom_minimum_size.y = 48.0
	check.toggled.connect(func(enabled):
		action.call(enabled)
		_refresh_stats()
	)
	parent.add_child(check)
