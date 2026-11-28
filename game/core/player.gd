class_name Player
extends Actor
## Twin-stick player: move with one stick, aim and fire with the other.

const DASH_SPEED = 22.0
const DASH_TIME = 0.16
const DASH_COOLDOWN = 1.1
const UPGRADES = {
	"size": {"name":	"Bigger Shots",	"cap": 4},
	"rate": {"name":	"Rapid Fire",	"cap": 4},
	"spread": {"name":	"Spread Shot",	"cap": 2},
}
const SIZE_STEP = 0.35
const RATE_STEP = 1.5

var upgrades: Dictionary = {}
var blaster: Dictionary
var dash_left = 0.0
var dash_wait = 0.0
var dash_dir = Vector3.ZERO
var _orbit = 1.0

func _ready() -> void:
	blaster = game.weapons[weapon_id].duplicate()

func firing_weapon() -> Dictionary:
	return blaster

func available_upgrades() -> Array:
	return UPGRADES.keys().filter(func(id): return upgrades.get(id, 0) < UPGRADES[id].cap)

func upgrade_effect(id: String) -> String:
	var next: int = upgrades.get(id, 0) + 1
	match id:
		"size":
			return "%d%% wider shots" % roundi(SIZE_STEP * next * 100.0)
		"rate":
			return "%.1f shots / sec" % (float(game.weapons[weapon_id].rate) + RATE_STEP * next)
		"spread":
			return "%d shots in a fan" % (next + 1)
	return ""

func apply_upgrade(id: String) -> void:
	var rank: int = upgrades.get(id, 0) + 1
	upgrades[id] = rank
	match id:
		"size":
			blaster.size = 1.0 + SIZE_STEP * rank
			blaster.hit_radius = 0.13 + SIZE_STEP * rank * 0.26
		"rate":
			blaster.rate = float(game.weapons[weapon_id].rate) + RATE_STEP * rank
		"spread":
			blaster.pellets = rank + 1
			blaster.fan_step = 12.0

func think(delta: float) -> void:
	dash_wait = maxf(0.0, dash_wait - delta)
	var move = Vector3.ZERO
	var firing = false
	var dashing = false
	if game.autopilot:
		# Test pilot: circle the nearest hostile and shoot it.
		var target = game.nearest_hostile(self)
		if target != null:
			var to = target.global_position - global_position
			aim = to.normalized()
			if randf() < delta * 0.4:
				_orbit = -_orbit
			move = aim.rotated(Vector3.UP, PI * 0.5 * _orbit) + aim * (0.6 if to.length() > 9.0 else -0.6)
			firing = game.clear_line(global_position, target.global_position)
	else:
		var input = game.input
		move = Vector3(input.move.x, 0, input.move.y)
		if game.view != "top":
			# Behind and weapon views: turn with the look input, move relative to facing.
			aim = aim.rotated(Vector3.UP, -input.take_look())
			move = aim * -input.move.y + aim.rotated(Vector3.UP, -PI * 0.5) * input.move.x
		elif input.aim.length_squared() > 0.01:
			aim = Vector3(input.aim.x, 0, input.aim.y).normalized()
		elif move.length_squared() > 0.04 and input.device != "mouse":
			aim = move.normalized()
		firing = input.firing
		dashing = Input.is_action_just_pressed("dash")
	if dashing and dash_wait <= 0.0:
		dash_left = DASH_TIME
		dash_wait = DASH_COOLDOWN
		dash_dir = move.normalized() if move.length_squared() > 0.04 else aim
		shield = maxf(shield, DASH_TIME + 0.08)
		rig.dash = 1.0
		game.sfx.play("dash", global_position)
		game.vfx.impact(0.8)
	if dash_left > 0.0:
		dash_left -= delta
		velocity = dash_dir * DASH_SPEED
	else:
		velocity = velocity.move_toward(move.limit_length() * speed, 70.0 * delta)
	if firing:
		fire()

func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
