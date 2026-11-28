class_name Director
extends Node
## Spawns endless waves and a boss every fifth wave.

const BOSS_INTERVAL = 5
const BOSS_ROSTER = ["warden"]
const TOUGHNESS = [0.7, 1.0, 1.35]
const WOBBLE = [9.0, 4.0, 1.0]

var game: GameMatch
var level = 1
var wave = 0
var state = "rest"
var timer = 2.0
var queue: Array[String] = []
var drip = 0.0
var hostiles = 0
var boss: Actor
var shift_timer = 0.0

func start() -> void:
	level = clampi(int(game.config.get("difficulty", 1)), 0, 2)
	shift_timer = randf_range(10.0, 15.0)

func _physics_process(delta: float) -> void:
	if not game.playing:
		return
	if game.shifting and game.dimensions.packs.size() > 1:
		shift_timer -= delta
		if shift_timer <= 0.0:
			shift_timer = randf_range(11.0, 19.0)
			game.dimensions.shift_to(game.dimensions.random_other())
	match state:
		"rest":
			timer -= delta
			if timer <= 0.0:
				_begin_wave()
		"fight":
			drip -= delta
			if not queue.is_empty() and drip <= 0.0 and hostiles < 28:
				drip = 0.4
				_spawn_enemy(queue.pop_back(), _far_spawn())
			if queue.is_empty() and hostiles <= 0:
				_wave_cleared()

func is_boss_wave(number: int) -> bool:
	return number % BOSS_INTERVAL == 0

func _begin_wave() -> void:
	wave += 1
	state = "fight"
	var budget = int((4 + wave * 2) * TOUGHNESS[level])
	if is_boss_wave(wave):
		var kind: String = BOSS_ROSTER[(wave / BOSS_INTERVAL - 1) % BOSS_ROSTER.size()]
		queue.append(kind)
		budget /= 2
		game.hud.announce(game.dimensions.active.label(kind, game.kinds[kind].name), "", 2.0)
		game.sfx.play("boss")
	else:
		game.hud.announce("Wave %d" % wave, "", 1.4)
		game.sfx.play("wave")
	var choices = ["grunt"]
	if wave >= 2:
		choices.append("runner")
	if wave >= 4:
		choices.append("tank")
	while budget > 0:
		var kind: String = choices.pick_random()
		budget -= int(game.kinds[kind].cost)
		queue.push_front(kind)

func _spawn_enemy(kind: String, at: Vector3) -> Actor:
	var enemy = game.spawn(kind, at, GameMatch.ENEMY_TEAM)
	enemy.max_health *= (1.0 + wave * 0.06) * (TOUGHNESS[level] if enemy.is_boss() else 1.0)
	enemy.health = enemy.max_health
	enemy.damage_scale = TOUGHNESS[level]
	enemy.aim_error = WOBBLE[level]
	enemy.prefer_range = float(enemy.spec.get("range", 8.0))
	hostiles += 1
	if enemy.is_boss():
		boss = enemy
	game.vfx.burst(at + Vector3(0, 0.5, 0), enemy.spec.look.get("color", "grunt"), 8, 4.0)
	return enemy

## Boss call for help: runners appear around a point.
func reinforce(at: Vector3, count: int) -> void:
	for i in count:
		_spawn_enemy("runner", game.arena.clamp_inside(at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 3.0))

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

func summary() -> String:
	return "Wave %d   Score %d" % [wave, game.score]
