class_name Player
extends Actor
## Twin-stick player: move with one stick, aim and fire with the other.

const DASH_SPEED = 22.0
const DASH_TIME = 0.16
const DASH_COOLDOWN = 1.1
var build = RunBuild.new()
var arsenal: Arsenal
var dash_cooldown = DASH_COOLDOWN
var soul_reach = 1.3
var blaster: Dictionary
var dash_left = 0.0
var dash_wait = 0.0
var dash_dir = Vector3.ZERO
var _orbit = 1.0

func _ready() -> void:
	blaster = game.weapons[weapon_id].duplicate()
	_create_arsenal()

func _create_arsenal() -> void:
	arsenal = Arsenal.new()
	arsenal.player = self
	add_child(arsenal)

func firing_weapon() -> Dictionary:
	return blaster

func volley_effect() -> Dictionary:
	return arsenal.next_volley()

func apply_upgrade(id: String) -> bool:
	if not build.take(id):
		return false
	_apply_rank(id)
	if id == "vigor":
		heal(20.0)
	return true

func refresh_test_build() -> void:
	blaster = game.weapons[weapon_id].duplicate()
	max_health = float(spec.health)
	speed = float(spec.speed)
	dash_cooldown = DASH_COOLDOWN
	soul_reach = 1.3
	for id in build.ranks:
		_apply_rank(id)
	health = minf(health, max_health)
	dash_wait = minf(dash_wait, dash_cooldown)
	remove_child(arsenal)
	arsenal.queue_free()
	_create_arsenal()

func _apply_rank(id: String) -> void:
	var value = build.value(id)
	match id:
		"size":
			blaster.size = 1.0 + value / 100.0
			blaster.hit_radius = 0.13 + value * 0.0026
		"rate":
			blaster.rate = value
		"spread":
			blaster.pellets = int(value)
			blaster.fan_step = 12.0
		"force":
			blaster.damage = value
		"pierce":
			blaster.pierce = int(value)
		"vigor":
			max_health = float(spec.health) + value
		"dash":
			dash_cooldown = value
		"magnet":
			soul_reach = value
		"haste":
			speed = value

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
		dash_wait = dash_cooldown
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

func take_damage(amount: float, from: Actor) -> void:
	if not game.cheats.infinite_health:
		super.take_damage(amount, from)

func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
