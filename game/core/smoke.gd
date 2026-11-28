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
	game.choose_upgrade("spread")
	check(game.choosing_upgrade and game.player.blaster.pellets == 3, "overflow did not open the next selection")
	check(not game.player.available_upgrades().has("spread"), "a capped card was still available")
	game.choose_upgrade("rate")
	check(game.choosing_upgrade and is_equal_approx(game.player.blaster.rate, 6.5), "rapid fire did not change the rate")
	game.choose_upgrade("size")
	check(game.playing and float(game.player.blaster.get("size", 1.0)) > 1.0, "bigger shots did not grow")
	check(float(game.weapons.blaster.rate) == 5.0 and int(game.weapons.blaster.pellets) == 1, "player upgraded the shared weapon data")

	# This shot misses a grunt's centerline but clips it with the larger projectile.
	var target = game.spawn("grunt", Vector3(0.57, 0.0, -3.0), GameMatch.ENEMY_TEAM)
	target.speed = 0.0
	await get_tree().physics_frame
	game.projectiles.spawn(Vector3(0.0, Actor.MUZZLE_HEIGHT, 0.0), Vector3.FORWARD, game.player.blaster, game.player)
	await get_tree().create_timer(0.3).timeout
	check(target.health < target.max_health, "wide projectile missed an enemy in its expanded hit area")
	target.die(game.player)

	# Verify that the normal survival entry starts and continues its waves.
	main.start({"dimension": dimensions.packs[0].id})
	await get_tree().process_frame
	game = main.game
	check(game.player.upgrades.is_empty() and game.souls == 0, "a new match inherited upgrades")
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
