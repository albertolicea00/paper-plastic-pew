class_name Arsenal
extends Node3D
## Resolves player-owned effects. Secondary hits are direct damage and never
## enter the blaster impact path, so fusions cannot retrigger one another.

const ORBIT_RADIUS = 2.6
const ORBIT_SPEED = 2.7

var bird: Node3D
var wings: Array[MeshInstance3D] = []
var bird_target: Enemy
var bird_wait = 0.0
var blades: Array[Node3D] = []
var phase = 0.0
var blade_phase = 0.0
var player: Player
var arc_volley = 0

func next_volley() -> Dictionary:
	if player.build.rank("arc") == 0:
		return {}
	arc_volley = (arc_volley + 1) % 4
	return {"arc": true} if arc_volley == 0 else {}

func blaster_hit(target: Enemy, damage: float, volley: Dictionary) -> String:
	var build = player.build
	var tint = "bullet_player"
	if build.rank("thermal") > 0 and target.chill_left > 0.0 and target.thermal_wait <= 0.0:
		target.thermal_wait = 1.5
		_burst_damage(target.global_position, 2.8, build.value("thermal"), "effect_ember")
	if build.rank("ember") > 0:
		target.ignite(build.value("ember"))
		tint = "effect_ember"
	if build.rank("frost") > 0:
		target.chill(build.value("frost") / 100.0)
		tint = "effect_frost"
	if volley.get("arc", false):
		volley.arc = false
		_chain(target, damage * 0.4)
		tint = "effect_arc"
	return tint

func _chain(first: Enemy, damage: float) -> void:
	var build = player.build
	var rank = build.rank("arc")
	var visited: Array[Actor] = [first]
	var at = first.global_position
	for i in rank:
		var target = _nearest(at, 4.0 + rank, visited)
		if target == null:
			break
		visited.append(target)
		var next = target.global_position
		for step in 4:
			player.game.vfx.burst(at.lerp(next, float(step + 1) / 4.0) + Vector3.UP, "effect_arc", 3, 2.0)
		if build.rank("wildfire") > 0:
			target.ignite(build.value("ember"))
		target.take_damage(damage, player)
		at = next

func _nearest(at: Vector3, reach: float, excluded: Array[Actor]) -> Enemy:
	var best: Enemy
	var distance = reach * reach
	for actor in player.game.actors:
		if not actor is Enemy or not actor.alive or excluded.has(actor):
			continue
		var gap = at.distance_squared_to(actor.global_position)
		if gap < distance and player.game.clear_line(at, actor.global_position):
			distance = gap
			best = actor
	return best

func _burst_damage(at: Vector3, reach: float, damage: float, tint: String) -> void:
	var game = player.game
	game.vfx.burst(at + Vector3.UP, tint, 22, 8.0)
	for actor in game.actors.duplicate():
		if actor is Enemy and actor.alive and at.distance_squared_to(actor.global_position) < reach * reach and game.clear_line(at, actor.global_position):
			actor.take_damage(damage, player)

func _physics_process(delta: float) -> void:
	if not player.game.playing or not player.alive:
		return
	if player.build.rank("bird") > 0:
		_fly_bird(delta)
	if player.build.rank("kunai") > 0:
		_orbit_blades(delta)

func _fly_bird(delta: float) -> void:
	phase += delta * 4.0
	var idle = player.global_position + Vector3(cos(phase * 0.6) * 1.45, 2.35 + 0.18 * sin(phase), sin(phase * 0.6) * 1.45)
	if not is_instance_valid(bird):
		_make_bird(idle)
	for i in wings.size():
		wings[i].rotation.z = cos(phase * 2.8) * (0.53 if i == 0 else -0.53)
	bird_wait = maxf(0.0, bird_wait - delta)
	if not is_instance_valid(bird_target) or not bird_target.alive or bird_target.global_position.distance_squared_to(player.global_position) > 324.0:
		bird_target = null
	if bird_target == null and bird_wait <= 0.0:
		bird_target = _nearest(player.global_position, 14.0, [])
		# Avoid a full target scan every physics frame while the arena is empty.
		if bird_target == null:
			bird_wait = 0.2
	var destination = idle if bird_target == null else bird_target.global_position + Vector3.UP * 1.35
	var heading = destination - bird.global_position
	heading.y = 0.0
	if heading.length_squared() > 0.0025:
		bird.global_rotation.y = atan2(-heading.x, -heading.z)
	bird.global_position = bird.global_position.move_toward(destination, (10.0 if bird_target == null else 23.0) * delta)
	if bird_target != null and bird.global_position.distance_squared_to(destination) < 0.36:
		_bird_hit(bird_target)
		bird_target = null
		bird_wait = RunBuild.CARDS.bird.intervals[player.build.rank("bird") - 1]

func _bird_hit(target: Enemy) -> void:
	var build = player.build
	var damage = build.value("bird")
	target.take_damage(damage, player)
	player.game.vfx.burst(target.global_position + Vector3.UP, "companion_bird", 9, 5.0)
	if build.rank("stormwing") > 0:
		_chain(target, damage * build.value("stormwing"))
	if not target.alive and build.rank("feather_guard") > 0:
		_burst_damage(player.global_position, 4.5, build.value("feather_guard") * build.rank("kunai"), "companion_blade")

func _make_bird(at: Vector3) -> void:
	bird = Node3D.new()
	bird.top_level = true
	add_child(bird)
	bird.global_position = at
	var shapes = Dimensions.hub.active.builder
	shapes.add(bird, shapes.box(Vector3(0.34, 0.23, 0.72)), Vector3.ZERO, "character", "companion_bird")
	shapes.add(bird, shapes.cone(0.15, 0.42), Vector3(0, 0, -0.44), "character", "flash", Vector3(-PI * 0.5, 0, 0))
	for side in [-1, 1]:
		wings.append(shapes.add(bird, shapes.box(Vector3(0.57, 0.08, 0.41)), Vector3(side * 0.38, 0, 0.1), "character", "companion_bird"))

func _orbit_blades(delta: float) -> void:
	var build = player.build
	var count = build.rank("kunai")
	while blades.size() < count:
		_make_blade()
	for i in count:
		var angle = blade_phase + TAU * i / count
		var offset = Vector3(cos(angle), 0, sin(angle)) * ORBIT_RADIUS
		var blade = blades[i]
		var at = player.global_position + offset
		blade.global_position = at + Vector3.UP * 0.85
		blade.global_rotation.y = -angle
		for target in player.game.actors.duplicate():
			if not target is Enemy or not target.alive or target.kunai_wait > 0.0:
				continue
			var reach = 0.58 + 0.3 * target.rig.base_scale
			if target.global_position.distance_squared_to(at) <= reach * reach and player.game.clear_line(player.global_position, target.global_position):
				_blade_hit(target)
	blade_phase = fposmod(blade_phase + delta * ORBIT_SPEED, TAU)

func _blade_hit(target: Enemy) -> void:
	var build = player.build
	var damage = 8.0 + 2.0 * build.rank("kunai")
	target.kunai_wait = 0.65
	if build.rank("ice_blades") > 0:
		if target.chill_left > 0.0:
			damage *= build.value("ice_blades")
		target.chill(build.value("frost") / 100.0)
	target.take_damage(damage, player)
	player.game.vfx.burst(target.global_position + Vector3.UP, "companion_blade", 6, 4.0)

func _make_blade() -> void:
	var blade = Node3D.new()
	blade.top_level = true
	add_child(blade)
	var shapes = Dimensions.hub.active.builder
	shapes.add(blade, shapes.cone(0.23, 0.8), Vector3(0, 0, -0.2), "weapon", "companion_blade", Vector3(-PI * 0.5, 0, 0))
	shapes.add(blade, shapes.box(Vector3(0.14, 0.13, 0.33)), Vector3(0, 0, 0.25), "weapon", "ink")
	blades.append(blade)
