class_name RunCheats
extends RefCounted
## Mutations available from the unlocked pause tools.

var game: GameMatch
var used = false
var infinite_health = false
var freeze_waves = false

func _begin_edit() -> bool:
	if not game.main.cheats_unlocked or not game.paused or game.over:
		return false
	used = true
	return true

func set_rank(id: String, level: int) -> void:
	if not RunBuild.CARDS.has(id) or not _begin_edit():
		return
	game.player.build.set_test_rank(id, level)
	_refresh_build()

func reset_build() -> void:
	if _begin_edit():
		game.player.build = RunBuild.new()
		_refresh_build()

func _refresh_build() -> void:
	game.player.refresh_test_build()
	game.soul_target = GameMatch.FIRST_SOUL_TARGET + game.player.build.picks * GameMatch.SOUL_TARGET_STEP

func set_souls(amount: int) -> void:
	if _begin_edit():
		game.souls = maxi(0, amount)

func set_health(amount: float) -> void:
	if not _begin_edit():
		return
	game.player.health = clampf(amount, 0.0, game.player.max_health)
	if game.player.health <= 0.0:
		game.player.die(null)

func set_infinite_health(value: bool) -> void:
	if _begin_edit():
		infinite_health = value

func set_wave_freeze(value: bool) -> void:
	if _begin_edit():
		freeze_waves = value

func jump_to_wave(number: int) -> void:
	if _begin_edit():
		game.director.jump_to_test_wave(clampi(number, 1, 10000))

func clear_arena() -> void:
	if _begin_edit():
		game.director.clear_test_wave()

func spawn_enemy(id: String) -> void:
	if id != "player" and game.kinds.has(id) and game.director.hostiles < Director.HOSTILE_LIMIT and _begin_edit():
		game.director.spawn_test_enemy(id)

func shift_dimension(id: String) -> void:
	if game.dimensions.ids().has(id) and _begin_edit():
		game.dimensions.shift_to(id)
