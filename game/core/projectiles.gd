class_name Projectiles
extends Node3D
## All bullets in one place: swept ray checks on the CPU, drawn with two
## MultiMeshes (friendly and hostile colours) so a full screen costs two draws.

const CAPACITY = 384
const KEYS = ["bullet_player", "bullet_enemy"]
var game: GameMatch
var shots: Array[Dictionary] = []
var meshes: Array[MultiMeshInstance3D] = []
var wide_cast: ShapeCast3D
var wide_shape = SphereShape3D.new()

func _ready() -> void:
	game = get_parent()
	wide_cast = ShapeCast3D.new()
	wide_cast.enabled = false
	wide_cast.shape = wide_shape
	wide_cast.collision_mask = 3
	add_child(wide_cast)
	add_to_group(Dimensions.REBUILT)
	for key in KEYS:
		var node = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.instance_count = CAPACITY
		node.multimesh.visible_instance_count = 0
		node.multimesh.mesh = Dimensions.hub.active.builder.bullet_mesh()
		node.custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 10, 200))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		Dimensions.hub.style(node, "bullet", key)
		meshes.append(node)

func rebuild() -> void:
	for node in meshes:
		node.multimesh.mesh = Dimensions.hub.active.builder.bullet_mesh()

func spawn(origin: Vector3, heading: Vector3, weapon: Dictionary, shooter: Actor, volley: Dictionary = {}) -> void:
	if shots.size() >= CAPACITY:
		return
	shots.append({
		"at": origin, "heading": heading.normalized(), "speed": float(weapon.speed), "damage": float(weapon.damage) * shooter.damage_scale,
		"life": float(weapon.range) / float(weapon.speed), "team": shooter.team, "shooter": shooter,
		"bounces": int(weapon.get("bounces", 0)), "pierce": int(weapon.get("pierce", 0)), "passed": [], "volley": volley,
		"radius": float(weapon.get("hit_radius", 0.0)),
		"splash": float(weapon.get("splash", 0.0)), "size": float(weapon.get("size", 1.0)), "hostile": 0 if shooter.team == game.player.team else 1 })

func _physics_process(delta: float) -> void:
	if not game.playing:
		return
	var space = get_world_3d().direct_space_state
	var kept: Array[Dictionary] = []
	for shot in shots:
		shot.life -= delta
		var to: Vector3 = shot.at + shot.heading * shot.speed * delta
		if _resolve_path(space, shot, to):
			continue
		if shot.life <= 0.0:
			if shot.splash > 0.0:
				_land(shot, to, null)
			continue
		kept.append(shot)
	shots = kept

# Return true when an impact consumes the shot. Sweep again with already-hit
# bodies excluded so a piercing shot can hit multiple targets in one tick.
func _resolve_path(space: PhysicsDirectSpaceState3D, shot: Dictionary, to: Vector3) -> bool:
	var excluded: Array[RID] = []
	excluded.assign(shot.passed)
	if is_instance_valid(shot.shooter):
		excluded.append(shot.shooter.get_rid())
	while true:
		var hit = _wide_hit(shot, to, excluded) if shot.radius > 0.0 else _ray_hit(space, shot, to, excluded)
		if hit.is_empty():
			shot.at = to
			return false
		var victim = hit.collider
		if victim is Actor and (not victim.alive or victim.team == shot.team):
			excluded.append(victim.get_rid())
			continue
		if not victim is Actor and shot.bounces > 0:
			shot.heading = shot.heading.bounce(hit.normal).normalized()
			shot.at = hit.position + shot.heading * 0.06
			shot.bounces -= 1
			game.vfx.burst(hit.position, "ricochet", 8, 4.5)
			return false
		_land(shot, hit.position, victim)
		if not victim is Actor or shot.pierce <= 0:
			return true
		shot.pierce -= 1
		shot.damage *= 0.72
		var rid: RID = victim.get_rid()
		shot.passed.append(rid)
		excluded.append(rid)
	return false

func _ray_hit(space: PhysicsDirectSpaceState3D, shot: Dictionary, to: Vector3, excluded: Array[RID]) -> Dictionary:
	var query = PhysicsRayQueryParameters3D.create(shot.at, to, 3, excluded)
	return space.intersect_ray(query)

func _wide_hit(shot: Dictionary, to: Vector3, excluded: Array[RID]) -> Dictionary:
	wide_shape.radius = shot.radius
	wide_cast.global_position = shot.at
	wide_cast.target_position = to - shot.at
	wide_cast.clear_exceptions()
	for rid in excluded:
		wide_cast.add_exception_rid(rid)
	wide_cast.force_shapecast_update()
	var hit: Dictionary = {}
	for index in wide_cast.get_collision_count():
		var collider = wide_cast.get_collider(index)
		hit = {"position": wide_cast.get_collision_point(index), "collider": collider, "normal": wide_cast.get_collision_normal(index)}
		if not collider is Actor:
			break
	return hit

func _land(shot: Dictionary, at: Vector3, victim) -> void:
	var shooter: Actor = shot.shooter if is_instance_valid(shot.shooter) else null
	if shot.splash > 0.0:
		for actor in game.actors:
			if actor.alive and actor.team != shot.team:
				var gap = actor.global_position.distance_to(at)
				if gap < shot.splash:
					actor.take_damage(shot.damage * (1.0 - 0.6 * gap / shot.splash), shooter)
		game.vfx.burst(at, KEYS[shot.hostile], 26, 9.0)
		game.vfx.shake(0.5)
		game.sfx.play("explosion", at)
	elif victim is Actor:
		var tint = KEYS[shot.hostile]
		if shooter == game.player and victim is Enemy:
			tint = game.player.arsenal.blaster_hit(victim, shot.damage, shot.volley)
		var damage: float = shot.damage * (victim.projectile_damage(shot.heading) if victim is Enemy else 1.0)
		victim.take_damage(damage, shooter)
		game.vfx.burst(at, tint, 5, 5.0)
	else:
		game.vfx.burst(at, KEYS[shot.hostile], 3, 3.0)

func _process(_delta: float) -> void:
	var centre = game.player.global_position
	var counts = [0, 0]
	for shot in shots:
		var which: int = shot.hostile
		var thickness: float = 0.26 * shot.size
		# Scale in the bullet's own axes so it stretches along its flight.
		var basis = Basis.looking_at(shot.heading, Vector3.UP) * Basis.from_scale(Vector3(thickness, thickness, thickness * 2.4))
		meshes[which].multimesh.set_instance_transform(counts[which], Transform3D(basis, shot.at - centre))
		counts[which] += 1
	for which in 2:
		meshes[which].global_position = centre
		meshes[which].multimesh.visible_instance_count = counts[which]

func clear() -> void:
	shots.clear()
