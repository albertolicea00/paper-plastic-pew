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

	# Verify that the normal survival entry starts and continues its waves.
	main.start({"dimension": dimensions.packs[0].id})
	await get_tree().process_frame
	game = main.game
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
	if failures.is_empty():
		print("SMOKE PASS: %d dimensions, endless survival, soul pickups and upgrades" % dimensions.packs.size())
	main.sfx.stop_all()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if failures.is_empty() else 1)
