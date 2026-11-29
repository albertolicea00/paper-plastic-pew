class_name Director
extends Node
## Spawns endless waves and a boss every fifth wave.

const BOSS_INTERVAL = 5
const BOSS_ROSTER = ["warden", "foldsmith"]
const HOSTILE_LIMIT = 28
const FULL_PRESSURE_WAVE = 18

var game: GameMatch
var wave = 0
var state = "rest"
var timer = 2.0
var queue: Array[String] = []
var drip = 0.0
var hostiles = 0
var boss: Actor
var shift_timer = 0.0

func start() -> void:
	shift_timer = randf_range(10.0, 15.0)

func _physics_process(delta: float) -> void:
	if not game.playing:
		return
	if game.shifting and game.dimensions.packs.size() > 1:
		shift_timer -= delta
		if shift_timer <= 0.0:
			shift_timer = randf_range(11.0, 19.0)
			game.dimensions.shift_to(game.dimensions.random_other())
	if game.cheats.freeze_waves:
		return
	match state:
		"rest":
			timer -= delta
			if timer <= 0.0:
				_begin_wave()
		"fight":
			drip -= delta
			if not queue.is_empty() and drip <= 0.0 and hostiles < HOSTILE_LIMIT:
				drip = lerpf(0.55, 0.30, pressure(wave))
				_spawn_enemy(queue.pop_back(), _far_spawn())
			if queue.is_empty() and hostiles <= 0:
				_wave_cleared()

func clear_test_wave() -> void:
	game.clear_test_arena()
	queue.clear()
	hostiles = 0
	boss = null
	state = "rest"
	timer = 2.0
	drip = 0.0

func jump_to_test_wave(number: int) -> void:
	clear_test_wave()
	wave = number - 1
	_begin_wave()

func spawn_test_enemy(kind: String) -> void:
	var origin = game.player.global_position
	var heading = game.player.aim
	var at = _far_spawn()
	for angle in [0.0, 0.6, -0.6, 1.2, -1.2, PI]:
		var point = origin + heading.rotated(Vector3.UP, angle) * 7.0
		if game.clear_line(origin, point) and not game.actors.any(func(actor): return actor.global_position.distance_squared_to(point) < 3.0):
			at = point
			break
	_spawn_enemy(kind, at)
	state = "fight"

func is_boss_wave(number: int) -> bool:
	return number % BOSS_INTERVAL == 0

static func pressure(number: int) -> float:
	return clampf(float(number - 1) / (FULL_PRESSURE_WAVE - 1), 0.0, 1.0)

static func damage_scale(number: int) -> float:
	return lerpf(0.70, 1.35, pressure(number))

func wave_budget(number: int) -> int:
	var budget = int((4 + number * 2) * damage_scale(number))
	return budget / 2 if is_boss_wave(number) else budget

func _begin_wave() -> void:
	wave += 1
	state = "fight"
	var boss_kind = ""
	if is_boss_wave(wave):
		boss_kind = BOSS_ROSTER[(wave / BOSS_INTERVAL - 1) % BOSS_ROSTER.size()]
		game.hud.announce(game.dimensions.active.label(boss_kind, game.kinds[boss_kind].name), "", 2.0)
		game.sfx.play("boss")
	else:
		game.hud.announce("Wave %d" % wave, "", 1.4)
		game.sfx.play("wave")
	queue = wave_roster(wave, wave_budget(wave))
	if boss_kind != "":
		queue.append(boss_kind)

func wave_roster(number: int, budget: int) -> Array[String]:
	var roster: Array[String] = []
	var available: Array[String] = []
	for kind in game.kinds:
		var spec: Dictionary = game.kinds[kind]
		var debut: int = spec.get("wave", 0)
		if debut <= 0 or debut > number:
			continue
		available.append(kind)
		if debut == number and budget >= int(spec.cost):
			budget -= int(spec.cost)
			roster.append(kind)
	while budget > 0:
		var affordable = available.filter(func(kind): return int(game.kinds[kind].cost) <= budget)
		if affordable.is_empty():
			break
		var kind: String = affordable.pick_random()
		budget -= int(game.kinds[kind].cost)
		roster.append(kind)
	roster.reverse()
	return roster

func _spawn_enemy(kind: String, at: Vector3) -> Actor:
	var enemy = game.spawn(kind, at, GameMatch.ENEMY_TEAM)
	var damage = damage_scale(wave)
	enemy.max_health *= (1.0 + wave * 0.06) * (damage if enemy.is_boss() else 1.0)
	enemy.health = enemy.max_health
	enemy.damage_scale = damage
	enemy.aim_error = lerpf(9.0, 1.0, pressure(wave))
	enemy.prefer_range = float(enemy.spec.get("range", 8.0))
	hostiles += 1
	if enemy.is_boss():
		boss = enemy
	game.vfx.burst(at + Vector3(0, 0.5, 0), enemy.spec.look.get("color", "grunt"), 8, 4.0)
	return enemy

## Reinforcements count as living members of the current wave.
func reinforce(at: Vector3, count: int, kind: String = "runner", radius: float = 3.0) -> void:
	var phase = randf() * TAU
	for i in count:
		if hostiles >= HOSTILE_LIMIT:
			break
		var direction = Vector3.FORWARD.rotated(Vector3.UP, phase + TAU * float(i) / count)
		var point = at + direction * radius
		if not game.clear_line(at, point):
			point = at - direction * radius
			if not game.clear_line(at, point):
				point = _far_spawn()
		_spawn_enemy(kind, point)

func _far_spawn() -> Vector3:
	return game.arena.ring_spawn(game.player.global_position, game.player.velocity)

func _wave_cleared() -> void:
	state = "rest"
	timer = 3.0
	game.player.heal(15.0)
	game.score += wave * 25
	game.sfx.play("clear")
	game.hud.announce("Wave %d cleared" % wave, "", 1.4)

func on_death(actor: Actor) -> void:
	if actor == game.player:
		game.end()
	elif actor.team == GameMatch.ENEMY_TEAM:
		hostiles -= 1
		if actor.kind == "splitter":
			reinforce(actor.global_position, 2, "runner", 1.75)

func summary() -> String:
	return "Wave %d   Score %d" % [wave, game.score]
