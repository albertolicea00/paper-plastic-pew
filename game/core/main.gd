extends Node
## Entry point: owns the dimension registry and sound, and swaps between the
## menu and a match.
## Developer arguments (after `--`):
##   --smoke                      headless gameplay check, see core/smoke.gd
##   --play --dimension=<id>      start an endless survival match directly
##   --shift                    preview dimension shifts during survival
##   --touch                      show touch controls on desktop
##   --mute                       silence music and effects (for test captures)
##   --view=top|shoulder|weapon   camera view for this run
##   --autopilot                  let the test pilot play
##   --capture=<file.png>         save a frame after --capture-after seconds (default 4) and quit;
##                                without --play it captures the menu
##   --menu-pick=<id> --menu-start   preselect in the menu; see ui/menu.gd

const SAVE = "user://save.cfg"
var dimensions: Dimensions
var sfx: Sfx
var menu: MainMenu
var game: GameMatch
var options: Dictionary = {}
var best: Dictionary = {}
# The wave, kills and souls of each mode's best run.
var best_runs: Dictionary = {}
var app_version = ""
var next_shift_line = 0
var cheats_unlocked = false
# Player options, kept between runs and applied by _apply_settings().
# view: top | shoulder | weapon; quality: low | high; volumes 0..1.
var settings: Dictionary = {"view": "top", "music": 0.6, "sfx": 0.8, "touch": false, "fullscreen": false, "fps": false, "quality": "high", "auto_fire": false}

func _ready() -> void:
	app_version = _read_version()
	for argument in OS.get_cmdline_user_args():
		var pair = argument.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else "1"
	TwinInput.register_actions()
	dimensions = Dimensions.new()
	add_child(dimensions)
	sfx = Sfx.new()
	if options.has("mute"):
		sfx.effects_volume = 0.0
		sfx.music_volume = 0.0
	add_child(sfx)
	var save = ConfigFile.new()
	if save.load(SAVE) == OK:
		for mode in save.get_section_keys("best"):
			best[mode] = save.get_value("best", mode, 0)
			best_runs[mode] = save.get_value("best_run", mode, {})
		for key in settings.keys():
			settings[key] = save.get_value("settings", key, settings[key])
	if options.has("autofire"):
		settings["auto_fire"] = true
	_apply_settings()
	if options.has("smoke"):
		add_child(Smoke.new())
	elif options.has("play") or options.has("shift"):
		var staged_capture = options.has("capture-upgrades") or options.has("capture-enemies") or options.has("capture-abilities") or options.has("capture-cheats")
		start({"dimension": options.get("dimension", dimensions.active.id), "shift": options.has("shift"),
			"autopilot": options.has("autopilot") or (options.has("capture") and not staged_capture)})
		if options.has("capture") and options.has("capture-upgrades"):
			_preview_upgrade_cards()
		if options.has("capture") and options.has("capture-enemies"):
			_preview_enemies(options["capture-enemies"])
		if options.has("capture") and options.has("capture-abilities"):
			_preview_abilities(options["capture-abilities"])
		if options.has("capture") and options.has("capture-cheats"):
			_preview_cheats(options["capture-cheats"])
	else:
		show_menu()
	if options.has("capture"):
		_capture()

func _read_version() -> String:
	var presets = ConfigFile.new()
	if FileAccess.file_exists("res://export_presets.cfg") and presets.load("res://export_presets.cfg") == OK:
		for section in presets.get_sections():
			if presets.get_value(section, "name", "") == "Android":
				return presets.get_value(section + ".options", "version/name", "")
	return FileAccess.get_file_as_string("res://build_version.txt").strip_edges() if FileAccess.file_exists("res://build_version.txt") else ""

func _clear() -> void:
	if is_instance_valid(game):
		game.queue_free()
		game = null
	if is_instance_valid(menu):
		menu.queue_free()
		menu = null

func show_menu() -> void:
	_clear()
	sfx.danger = 0.0
	sfx.duck(1.0)
	# The menu has its own shared tune, distinct from the dimension tracks.
	sfx.music("menu", true)
	menu = MainMenu.new()
	menu.setup(self)
	menu.start_requested.connect(start)
	add_child(menu)

func start(config: Dictionary) -> void:
	_clear()
	var full = config.duplicate()
	if options.has("touch") or OS.has_feature("mobile") or settings.get("touch", false):
		full["touch"] = true
	if options.has("view"):
		full["view"] = options.view
	game = GameMatch.new()
	game.setup(self, full)
	add_child(game)

func record(mode: String, score: int, run: Dictionary = {}) -> void:
	if options.has("smoke") or score <= best.get(mode, 0):
		return
	best[mode] = score
	best_runs[mode] = run
	_save()

func set_setting(key: String, value) -> void:
	settings[key] = value
	_apply_settings()
	if not options.has("smoke"):
		_save()

# Push the stored settings into the systems that use them.
func _apply_settings() -> void:
	if not options.has("mute"):
		sfx.music_volume = float(settings.get("music", 0.6))
		sfx.effects_volume = float(settings.get("sfx", 0.8))
	if not OS.has_feature("mobile") and not options.has("capture"):
		var mode = DisplayServer.WINDOW_MODE_FULLSCREEN if settings.get("fullscreen", false) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	var viewport = get_viewport()
	var low = settings.get("quality", "high") == "low"
	viewport.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	viewport.scaling_3d_scale = 0.75 if low else 1.0

func _save() -> void:
	var save = ConfigFile.new()
	for key in best:
		save.set_value("best", key, best[key])
	for key in best_runs:
		save.set_value("best_run", key, best_runs[key])
	for key in settings:
		save.set_value("settings", key, settings[key])
	save.save(SAVE)

func _preview_upgrade_cards() -> void:
	var preview = game
	if options.get("capture-upgrades") == "arsenal":
		for family in ["frost", "bird", "kunai"]:
			for i in 2:
				preview.player.apply_upgrade(family)
		preview.soul_target += preview.player.build.picks * GameMatch.SOUL_TARGET_STEP
	await get_tree().create_timer(2.8).timeout
	if is_instance_valid(preview) and preview == game:
		preview.drop(preview.player.position, "soul", preview.soul_target)

func _preview_abilities(view: String) -> void:
	var preview = game
	for id in ["size", "size", "spread", "spread", "frost", "frost", "bird", "bird", "kunai", "kunai", "ice_blades", "feather_guard", "dash"]:
		preview.player.apply_upgrade(id)
	preview.soul_target += preview.player.build.picks * GameMatch.SOUL_TARGET_STEP
	preview.souls = 18
	if view == "details":
		await get_tree().create_timer(2.65).timeout
		if is_instance_valid(preview) and preview == game:
			preview.set_abilities_open(true)

func _preview_cheats(view: String) -> void:
	cheats_unlocked = true
	var preview = game
	await get_tree().create_timer(2.6).timeout
	if preview != game:
		return
	preview.set_paused(true)
	if view != "pause":
		preview.hud.open_cheats()
		preview.hud.cheat_screen.tabs.current_tab = {"abilities": 0, "waves": 1, "player": 2}.get(view, 0)

func _preview_enemies(group: String) -> void:
	game.director.timer = 300.0
	if group == "attacks":
		game.spawn("needle_eye", Vector3(7, 0, -6), GameMatch.ENEMY_TEAM)
		game.spawn("pouncer", Vector3(-6, 0, -4), GameMatch.ENEMY_TEAM)
		game.spawn("lobber", Vector3(-3, 0, -8), GameMatch.ENEMY_TEAM)
		game.spawn("fusebug", Vector3(0, 0, 5), GameMatch.ENEMY_TEAM)
		return
	var lineup = ["pouncer", "fusebug", "lobber", "bulwark", "needle_eye"] if group == "early" else ["mender", "splitter", "siphon", "ricochet", "foldsmith"]
	game._suspend_fight(true)
	game.hud.hide()
	game.player.hide()
	for i in lineup.size():
		var at = Vector3((i - 1) * 6.0, 0, -4.8) if i < 3 else Vector3((i - 3.5) * 7.5, 0, 3.4)
		var enemy = game.spawn(lineup[i], at, GameMatch.ENEMY_TEAM)
		enemy.rotation.y = PI * 0.78
		var title = Label3D.new()
		title.text = enemy.display_name()
		title.font = dimensions.active.font
		title.font_size = 46
		title.pixel_size = 0.009
		title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		title.position = at + Vector3.UP * (enemy.rig.base_scale * 2.1 + 0.5)
		game.add_child(title)

func _capture() -> void:
	await get_tree().create_timer(float(options.get("capture-after", "4"))).timeout
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(options.capture)
	# Free the scene and audio first, or Godot reports leaked resources at exit.
	_clear()
	sfx.stop_all()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()
