class_name Smoke
extends Node
## Headless gameplay check, run by tools/check.py with `-- --smoke`.

var main: Node
var failures: Array[String] = []

func _ready() -> void:
	main = get_parent()
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		print("SMOKE FAIL: ", message)

func check_build_limits() -> void:
	var build = RunBuild.new()
	check(build.draft() == RunBuild.OPENING, "opening draft omitted a blaster card")
	check(not build.take("thermal"), "fusion unlocked without prerequisites")
	for id in ["ember", "frost", "arc"]:
		for i in 2:
			check(build.take(id), "failed to rank an available family")
	check(build.families == 3 and not build.take("bird"), "a fourth family was accepted")
	check(build.draft().any(func(id): return RunBuild.CARDS[id].has("requires")), "eligible fusion was missing")
	check(build.take("thermal") and build.take("wildfire"), "qualified fusions were not accepted")

	var fusion_build = RunBuild.new()
	for id in ["frost", "bird", "kunai"]:
		for i in 2:
			fusion_build.take(id)
	check(fusion_build.take("ice_blades") and fusion_build.take("feather_guard"), "companion fusions were not accepted")
	check(not fusion_build.take("ice_blades"), "a rank-one fusion was repeated")

	var test_build = RunBuild.new()
	while test_build.picks < RunBuild.LIMIT:
		var options = test_build.draft()
		if options.is_empty():
			check(false, "draft ran out before reaching the run cap")
			return
		test_build.take(options[0])
	check(test_build.draft().is_empty() and not test_build.take("haste"), "build exceeded the run cap")
	# The current fusion graph admits at most two pairs for any three families.
	check(build.fusions == RunBuild.FUSION_LIMIT, "fusion limit does not match taken fusions")

func start_combat_check(ids: Array) -> GameMatch:
	main.start({"dimension": main.dimensions.packs[0].id})
	await get_tree().process_frame
	var game: GameMatch = main.game
	game.director.timer = 300.0
	game.soul_target = 10000
	for id in ids:
		game.player.apply_upgrade(id)
	return game

func stationary_target(game: GameMatch, at: Vector3) -> Enemy:
	var target = game.spawn("tank", at, GameMatch.ENEMY_TEAM) as Enemy
	target.speed = 0.0
	return target

func check_elemental_arsenal() -> void:
	var game = await start_combat_check(["ember", "ember", "frost", "frost", "arc", "arc", "thermal", "wildfire"])
	var near = stationary_target(game, Vector3(2.0, 0.0, -4.0))
	var next = stationary_target(game, Vector3(3.5, 0.0, -4.0))
	var far = stationary_target(game, Vector3(6.8, 0.0, -4.0))
	await get_tree().physics_frame
	var arsenal: Arsenal = game.player.arsenal
	for i in 3:
		check(arsenal.next_volley().is_empty(), "arc charged before the fourth volley")
	var charged = arsenal.next_volley()
	check(charged.get("arc", false), "fourth volley didn't enable arc")
	arsenal.blaster_hit(near, 20.0, {})
	check(near.chill_left > 0.0 and near.burn_left > 0.0, "ink did not apply both statuses")
	arsenal.blaster_hit(near, 20.0, charged)
	check(not charged.arc and is_equal_approx(next.health, next.max_health - 26.0), "arc and thermal fusion did not combine")
	check(is_equal_approx(far.health, far.max_health - 8.0) and far.burn_left > 0.0, "Wildfire did not ignite the last arc target")
	arsenal.blaster_hit(near, 20.0, charged)
	check(is_equal_approx(next.health, next.max_health - 26.0), "the same volley triggered arc or thermal twice")
	await get_tree().create_timer(0.58).timeout
	check(is_equal_approx(far.health, far.max_health - 12.0), "burn did not tick")

func check_companions() -> void:
	var game = await start_combat_check(["frost", "frost", "kunai", "kunai", "bird", "bird", "ice_blades", "feather_guard"])
	var arsenal: Arsenal = game.player.arsenal
	var angle = arsenal.blade_phase
	var chilled = stationary_target(game, Vector3(cos(angle), 0, sin(angle)) * Arsenal.ORBIT_RADIUS)
	chilled.chill(0.3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(arsenal.blades.size() == 2 and chilled.health <= chilled.max_health - 15.59, "second blade or chilled blade hit failed")
	chilled.die(null)
	var victim = stationary_target(game, Vector3(0.0, 0.0, -4.8))
	victim.health = 20.0
	var near = stationary_target(game, Vector3(0.0, 0.0, 1.2))
	arsenal.bird_target = victim
	await get_tree().create_timer(0.55).timeout
	check(is_instance_valid(arsenal.bird) and not victim.alive, "Inkwing did not land its swoop")
	check(is_equal_approx(near.health, near.max_health - 10.0), "Feather Guard did not pulse around the player")

	game = await start_combat_check(["arc", "arc", "bird", "bird", "stormwing"])
	victim = stationary_target(game, Vector3(0.0, 0.0, -3.0))
	near = stationary_target(game, Vector3(1.5, 0.0, -3.0))
	await get_tree().physics_frame
	game.player.arsenal._bird_hit(victim)
	check(is_equal_approx(near.health, near.max_health - 10.4), "Stormwing did not chain from the bird hit")

func check_piercing() -> void:
	var game = await start_combat_check(["pierce", "force"])
	var near = stationary_target(game, Vector3(0.0, 0.0, -2.0))
	var far = stationary_target(game, Vector3(0.0, 0.0, -4.0))
	await get_tree().physics_frame
	game.projectiles.spawn(Vector3(0, Actor.MUZZLE_HEIGHT, 0), Vector3.FORWARD, game.player.blaster, game.player)
	await get_tree().create_timer(0.26).timeout
	check(is_equal_approx(near.health, near.max_health - 15.0), "piercing shot hit the first enemy more than once")
	check(is_equal_approx(far.health, far.max_health - 10.8), "piercing shot did not hit its second enemy at reduced damage")

func check_enemy_roster(game: GameMatch) -> void:
	var director = game.director
	check(director.wave_budget(1) == 4 and is_equal_approx(Director.damage_scale(1), 0.70), "opening wave is not the gentle start")
	check(director.wave_budget(8) > director.wave_budget(1) and Director.damage_scale(8) > Director.damage_scale(1), "mid-game pressure did not grow")
	check(is_equal_approx(Director.damage_scale(30), 1.35) and director.wave_budget(31) > director.wave_budget(18), "late damage did not cap while wave budgets kept growing")
	for kind in game.kinds:
		var spec: Dictionary = game.kinds[kind]
		if not spec.look.has("badge") or spec.get("boss", false):
			continue
		var first: int = spec.wave
		check(not director.wave_roster(first - 1, 60).has(kind), kind + " spawned before its debut")
		check(director.wave_roster(first, director.wave_budget(first)).has(kind), kind + " was missing on its debut")
	director.wave = 4
	director._begin_wave()
	check(director.queue.back() == "warden", "wave 5 did not open with The Warden")
	director.wave = 9
	director._begin_wave()
	check(director.queue.back() == "foldsmith", "wave 10 did not open with The Foldsmith")
	director.queue.clear()
	director.state = "rest"

func check_new_enemies() -> void:
	var game = await start_combat_check([])
	check_enemy_roster(game)
	var director = game.director
	var splitter = director._spawn_enemy("splitter", Vector3(5, 0, -3))
	splitter.die(game.player)
	check(director.hostiles == 2 and game.actors.filter(func(actor): return actor.kind == "runner").size() == 2, "split runners were not counted in the wave")
	for actor in game.actors.duplicate():
		if actor.kind == "runner":
			actor.die(null)
	check(director.hostiles == 0, "split runners did not clear from wave accounting")

	var siphon = director._spawn_enemy("siphon", Vector3(4, 0, 2)) as Enemy
	game.drop(siphon.global_position, "soul", 7)
	var count = game.pickups.size()
	siphon.tactics._seek_soul(Vector3.FORWARD)
	check(siphon.stolen_souls == 7 and game.pickups.size() == count - 1, "Siphon did not take the soul")
	siphon.die(game.player)
	var refund = game.pickups.any(func(pickup): return pickup.get_meta("what") == "soul" and pickup.get_meta("value") == 9)
	check(refund, "Siphon did not refund stolen souls")

	var shield = director._spawn_enemy("bulwark", Vector3(0, 0, -5)) as Enemy
	shield.aim = Vector3.FORWARD
	check(is_equal_approx(shield.projectile_damage(Vector3.BACK), 0.28), "Bulwark didn't block a frontal hit")
	check(is_equal_approx(shield.projectile_damage(Vector3.FORWARD), 1.0), "Bulwark blocked a rear hit")
	var mender = director._spawn_enemy("mender", Vector3(3, 0, -5)) as Enemy
	shield.health = shield.max_health - 30.0
	mender.tactics.timer = 0.0
	mender.tactics._mend(Vector3.FORWARD)
	check(is_equal_approx(shield.health, shield.max_health - 12.0), "Mender did not heal its wounded ally")

	var bomber = director._spawn_enemy("fusebug", Vector3(3, 0, 0)) as Enemy
	var hp = game.player.health
	bomber.tactics._zone(bomber.global_position, 4.0, 28.0, 0.12, true)
	bomber.die(game.player)
	await get_tree().create_timer(0.18).timeout
	check(game.player.health == hp, "defeated Fusebug still exploded")
	var lobber = director._spawn_enemy("lobber", Vector3(4, 0, 0)) as Enemy
	lobber.tactics._zone(Vector3.ZERO, 2.7, 17.0, 0.12)
	await get_tree().create_timer(0.18).timeout
	check(is_equal_approx(game.player.health, hp - 17.0 * lobber.damage_scale), "Lobber's marked area did not deal scaled damage")

func check_enemy_reflection() -> void:
	var game = await start_combat_check([])
	var wall = StaticBody3D.new()
	var box = CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(0.4, 2.0, 3.0)
	wall.add_child(box)
	wall.position = Vector3(-4, 1, -4)
	game.add_child(wall)
	var shooter = game.spawn("ricochet", Vector3(-3, 0, -4), GameMatch.ENEMY_TEAM)
	shooter.speed = 0.0
	await get_tree().physics_frame
	game.projectiles.spawn(Vector3(-3, Actor.MUZZLE_HEIGHT, -4), Vector3.LEFT, game.weapons.enemy_bounce, shooter)
	await get_tree().create_timer(0.12).timeout
	var shots = game.projectiles.shots.filter(func(shot): return shot.shooter == shooter)
	check(shots.size() == 1 and shots[0].heading.x > 0.9 and shots[0].bounces == 0, "bank shot did not reflect once")

func check_abilities_hud() -> void:
	var game = await start_combat_check(["size", "size", "spread"])
	await get_tree().process_frame
	await get_tree().process_frame
	var hud = game.hud
	var labels = hud.abilities_summary.find_children("*", "Label", true, false)
	check(labels.any(func(label): return label.text.contains("LV. 2") or label.text.contains("Lv. 2")), "the HUD omitted the acquired ability level")
	var tap = InputEventScreenTouch.new()
	tap.position = hud.abilities_button.get_global_rect().get_center()
	tap.pressed = true
	get_viewport().push_input(tap, true)
	check(game.inspecting_abilities and not game.playing and is_instance_valid(hud.abilities_overlay), "tapping Abilities did not pause the fight")
	if not is_instance_valid(hud.abilities_overlay):
		return
	var rows = hud.abilities_overlay.find_children("*", "Label", true, false)
	check(rows.any(func(label): return label.text.to_upper() == "RANK 2 / 4"), "the ability details omitted the active rank")
	check(rows.any(func(label): return label.text.to_upper() == "70% WIDER SHOTS"), "the ability details showed the next rank instead of the active effect")
	var timer = game.director.timer
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(game.director.timer == timer, "the wave advanced while viewing abilities")
	var back = get_viewport().gui_get_focus_owner() as Button
	if back != null:
		back.pressed.emit()
	check(game.playing and not game.inspecting_abilities, "closing Abilities did not resume the fight")
	check(hud.handle_touch_press(hud.pause_button.get_global_rect().get_center()) and game.paused and not game.inspecting_abilities, "the relocated Pause button did not open the pause menu")

func check_shift_offer() -> void:
	var menu: MainMenu = main.menu
	menu.recent_steps.append(Time.get_ticks_msec() - MainMenu.SHIFT_WINDOW_MS * 2)
	var scroll = InputEventMouseButton.new()
	scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN
	scroll.position = menu.desk_area.get_center()
	scroll.pressed = true
	for i in MainMenu.SHIFT_STEPS - 1:
		get_viewport().push_input(scroll, true)
	check(menu.shift_offer == null, "an expired step counted toward the shift offer")
	get_viewport().push_input(scroll, true)
	var next_line = main.next_shift_line
	check(is_instance_valid(menu.shift_offer), "fast scrolling did not open the shift offer")
	if not is_instance_valid(menu.shift_offer):
		return
	var pick = menu.pick
	menu._step(1)
	check(menu.pick == pick, "the desk responded through the shift offer")

	var primary = get_viewport().gui_get_focus_owner() as Button
	var dismiss = primary.get_node(primary.focus_next) as Button if primary != null else null
	if dismiss == null or dismiss.text != "Keep browsing":
		check(false, "the shift offer did not provide a browsing button")
		return
	dismiss.pressed.emit()
	check(menu.shift_offer == null and get_viewport().gui_get_focus_owner() == menu.go, "dismissing the shift offer did not restore menu focus")
	for i in MainMenu.SHIFT_STEPS - 1:
		menu._step(1)
	check(menu.shift_offer == null, "the reopened shift offer counted steps from before dismissal")
	menu._step(1)
	check(main.next_shift_line != next_line, "the reopened shift offer did not advance its joke")

	var start = get_viewport().gui_get_focus_owner() as Button
	if menu.shift_offer == null or start == null or start.text != "Play Multiverse Shift":
		check(false, "the shift offer did not focus its mode button")
		return
	var chosen = menu._pack()
	start.pressed.emit()
	await get_tree().process_frame
	var game: GameMatch = main.game
	check(game.shifting and game.dimensions.active == chosen, "the shift offer did not start the selected dimension in shift mode")
	var player = game.player
	var arena = game.arena
	game.director.shift_timer = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(game.dimensions.active != chosen and game.player == player and game.arena == arena, "shift mode did not change dimensions mid-run")

func check_update_screen() -> void:
	var menu: MainMenu = main.menu
	check(menu.updates.visible, "the main menu has no Updates action")
	check(UpdateScreen.compare_versions("v0.2.0", "0.1.9") == 1 and UpdateScreen.compare_versions("v0.1.1-beta", "0.1.1") == 0 and UpdateScreen.compare_versions("0.1", "0.1.1") == -1, "release versions compare incorrectly")
	check(UpdateScreen.classify_asset("paper-plastic-pew-v0.1.1-2-release.apk").label == "Android (.apk)", "release assets are mislabelled")
	menu.updates.pressed.emit()
	var screen = menu.active_screen
	check(screen is UpdateScreen and screen.request == null, "the update check opened without its screen or contacted the network in smoke mode")
	screen._close()

func check_cheat_mode() -> void:
	var game = await start_combat_check([])
	game.set_paused(true)
	var visible_buttons = game.hud.sheet.get_children().filter(func(child): return child is Button and child.visible)
	check(visible_buttons.map(func(button): return button.text) == ["Resume", "Restart", "Controls", "Settings", "Main Menu"], "the locked pause menu has the wrong actions")
	game.hud.open_cheats()
	game.cheats.set_souls(9)
	check(game.hud.cheat_screen == null and game.souls == 0, "the locked cheat mode accepted an edit")

	main.show_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: MainMenu = main.menu
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = menu.username.get_global_rect().get_center()
	for i in MainMenu.CHEAT_CLICKS:
		click.pressed = true
		get_viewport().push_input(click, true)
		click.pressed = false
		get_viewport().push_input(click, true)
		if i < MainMenu.CHEAT_CLICKS - 1:
			check(not main.cheats_unlocked, "cheat mode unlocked too early")
	check(main.cheats_unlocked and menu.cheat_notice.visible, "clicking the username did not unlock cheat mode")
	menu.go.pressed.emit()
	await get_tree().process_frame
	game = main.game
	game.set_paused(true)
	game.hud.cheat_button.pressed.emit()
	var screen = game.hud.cheat_screen
	check(is_instance_valid(screen) and not game.cheats.used, "opening the test tools modified the run")
	if not is_instance_valid(screen):
		return
	check(game.hud.sheet.get_child(-1) == game.hud.cheat_button and game.hud.cheat_button.visible, "Cheat Mode is not last in the pause menu")
	screen._set_rank(3)
	check(game.player.build.rank("size") == 3 and game.player.blaster.size > 2.0, "the ability editor did not set the requested rank")
	game.cheats.set_rank("stormwing", 1)
	check(game.player.build.rank("bird") == 2 and game.player.build.rank("arc") == 2, "the fusion editor did not grant prerequisites")
	game.cheats.set_rank("bird", 0)
	check(game.player.build.rank("stormwing") == 0, "removing a prerequisite left its fusion enabled")
	game.cheats.reset_build()
	check(game.player.build.picks == 0 and not game.player.blaster.has("hit_radius"), "resetting the build left an upgraded weapon")

	screen._set_souls(20)
	screen._set_health(1.0)
	game.cheats.set_infinite_health(true)
	game.player.take_damage(1000.0, null)
	check(game.souls == 20 and game.player.health == 1.0 and game.cheats.used, "the player test controls failed")
	game.cheats.spawn_enemy("splitter")
	check(game.director.hostiles == 1 and game.actors.back().kind == "splitter", "the enemy spawn tool failed")
	screen._jump(10)
	check(game.director.wave == 10 and game.director.queue.back() == "foldsmith" and game.actors.size() == 1 and game.director.hostiles == 0, "jumping waves did not replace the old arena with the boss wave")
	var next_world = game.dimensions.following()
	game.cheats.shift_dimension(next_world)
	check(game.dimensions.active.id == next_world, "the dimension test tool failed")
	game.cheats.set_wave_freeze(true)
	game.hud.close_cheats()
	check(game.paused and game.hud.sheet.visible, "closing the tools did not return to pause")
	game.set_paused(false)
	# Leave the soul balance below the next draft cost while testing wave freeze.
	game.souls = 0
	var queued = game.director.queue.size()
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(game.director.queue.size() == queued, "the frozen wave continued to spawn")
	game.cheats.set_souls(21)
	check(game.souls == 0, "cheat edits were accepted while playing")
	game.set_paused(true)
	game.hud.open_cheats()
	game.cheats.set_health(0.0)
	check(game.over and game.hud.cheat_screen == null and not game.hud.cheat_button.visible, "setting zero HP did not open the defeat menu")
	check(game.hud.credits_button.visible, "the defeat menu lost its Credits action")
	game.hud.restart.pressed.emit()
	await get_tree().process_frame
	game = main.game
	game.set_paused(true)
	check(game.hud.cheat_button.visible and not game.cheats.used and not game.cheats.infinite_health and not game.cheats.freeze_waves, "restarting did not reset the test controls while keeping Cheat Mode unlocked")

func run() -> void:
	var dimensions: Dimensions = main.dimensions
	check(dimensions.packs.size() >= 3, "expected at least three dimension packs")
	main.start({"dimension": dimensions.packs[0].id})
	await get_tree().process_frame
	var game: GameMatch = main.game
	check(game.arena.endless and not game.arena.chunks.is_empty(), "procedural arena did not build")
	var far = Vector3(500, 0, 500)
	check(game.arena.clamp_inside(far) == far, "arena still clamps the player")
	game.player.position = far
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.arena.chunks.has(Vector2i(35, 35)), "props did not stream around the player")
	game.player.position = Vector3.ZERO
	for pack in dimensions.packs:
		check(pack.data.has("palette") and pack.animator != null, pack.id + " failed to load")
		dimensions.shift_to(pack.id)
		check(dimensions.active == pack and game.player.global_position == Vector3.ZERO, "dimension shift changed the player position")

	game.director.timer = 300.0
	# Defeating a heavy enemy creates one larger pickup that carries excess progress.
	var heavy = game.spawn("warden", game.player.position, GameMatch.ENEMY_TEAM)
	heavy.die(game.player)
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.souls == 8 and game.choosing_upgrade and not game.playing, "collecting a boss soul did not open the cards")
	check(is_instance_valid(game.hud.upgrade_overlay) and game.hud.upgrade_overlay.visible, "upgrade cards are missing")
	var timer = game.director.timer
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(game.director.timer == timer, "wave timer advanced during upgrade selection")
	var first_card = get_viewport().gui_get_focus_owner()
	check(first_card is Button, "upgrade cards did not get keyboard and gamepad focus")
	game.choose_upgrade("spread")
	check(game.playing and game.souls == 4 and game.soul_target == 7, "choosing a card did not preserve surplus")
	game.player.fire()
	check(game.projectiles.shots.size() == 2 and game.projectiles.shots[0].heading != game.projectiles.shots[1].heading, "spread did not fire two distinct shots")
	game.projectiles.clear()

	game.drop(game.player.position, "soul", 26)
	await get_tree().process_frame
	await get_tree().process_frame
	var offered: Array = game.offered_upgrades.duplicate()
	check(offered.size() == 3 and offered[0] != offered[1] and offered[0] != offered[2] and offered[1] != offered[2], "draft repeated a card")
	game.choose_upgrade("unknown")
	check(game.choosing_upgrade and game.souls == 30, "an invalid card consumed souls")
	game.choose_upgrade(offered[0])
	check(game.choosing_upgrade and game.soul_target == 10, "overflow did not open the next draft")
	while game.choosing_upgrade:
		game.choose_upgrade(game.offered_upgrades[0])
	while game.player.build.can_take("spread"):
		game.player.apply_upgrade("spread")
	check(int(game.player.blaster.pellets) == 3, "spread cap did not yield three shots")
	if game.player.build.rank("rate") == 0:
		game.player.apply_upgrade("rate")
	check(float(game.player.blaster.rate) >= 6.5, "rapid fire did not change the rate")
	if game.player.build.rank("size") == 0:
		game.player.apply_upgrade("size")
	check(float(game.player.blaster.get("size", 1.0)) > 1.0, "bigger shots did not grow")
	check(float(game.weapons.blaster.rate) == 5.0 and int(game.weapons.blaster.pellets) == 1, "player upgraded the shared weapon data")

	# This shot misses a grunt's centerline but clips it with the larger projectile.
	var target = game.spawn("grunt", Vector3(0.57, 0.0, -3.0), GameMatch.ENEMY_TEAM)
	target.speed = 0.0
	await get_tree().physics_frame
	game.projectiles.spawn(Vector3(0.0, Actor.MUZZLE_HEIGHT, 0.0), Vector3.FORWARD, game.player.blaster, game.player)
	await get_tree().create_timer(0.3).timeout
	check(target.health < target.max_health, "wide projectile missed an enemy in its expanded hit area")
	target.die(game.player)

	check_build_limits()
	await check_elemental_arsenal()
	await check_companions()
	await check_piercing()
	await check_new_enemies()
	await check_enemy_reflection()
	await check_abilities_hud()

	# Start from the main menu and verify that waves advance.
	main.show_menu()
	await get_tree().process_frame
	check(main.menu.desk_area.size.y > 0.0 and main.menu.desk_area.end.y < main.menu.play_actions.position.y, "main menu has no room for its desk")
	var previous_subtitle: String = main.menu.subtitle.text
	check(not main.app_version.is_empty() and main.menu.version_credit.text.begins_with("v%s" % main.app_version), "main menu is missing its version")
	var next_pack = (main.menu.pick + 1) % dimensions.packs.size()
	main.menu._choose(next_pack)
	var pack: DimensionPack = dimensions.packs[next_pack]
	check(main.menu.subtitle.text != previous_subtitle and main.menu.subtitle.text == "%s: %s" % [pack.title, pack.tagline], "subtitle did not follow the selected dimension")
	main.menu.go.pressed.emit()
	await get_tree().process_frame
	game = main.game
	check(dimensions.active == pack and not game.shifting, "Start did not use ordinary survival in the selected dimension")
	check(game.player.build.picks == 0 and game.souls == 0, "a new match inherited upgrades")
	game.director.timer = 0.0
	for i in 3:
		await get_tree().physics_frame
	check(game.director.wave == 1 and game.director.hostiles > 0, "the first wave did not spawn")
	for actor in game.actors.duplicate():
		if actor != game.player:
			actor.die(null)
	game.director.queue.clear()
	await get_tree().physics_frame
	await get_tree().physics_frame
	game.director.timer = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(game.director.wave == 2, "the next wave did not start")
	game.player.take_damage(1000000.0, null)
	check(game.over and not game.playing, "player death did not end the match")
	main.show_menu()
	await get_tree().process_frame
	check(is_instance_valid(main.menu), "menu did not open")
	check_update_screen()
	await check_shift_offer()
	await check_cheat_mode()
	if failures.is_empty():
		print("SMOKE PASS: %d dimensions, endless survival, soul pickups, abilities HUD, enemy tactics, the update check, the shift offer and cheat mode" % dimensions.packs.size())
	main.sfx.stop_all()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if failures.is_empty() else 1)
