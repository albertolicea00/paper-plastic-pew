class_name EnemyTactics
extends RefCounted
## Special attack state for enemies with mechanics beyond pursuit and gunfire.

var enemy: Enemy
var pace_scale = 1.0
var locked_move = false
var timer = 0.8
var windup = 0.0
var charge = 0.0
var heading = Vector3.FORWARD
var lane: MeshInstance3D
var lane_material: StandardMaterial3D
var fuse_started = false
var pattern = 0

func plan(delta: float, toward: Vector3, distance: float, sees: bool) -> Vector3:
	pace_scale = 1.0
	locked_move = false
	timer = maxf(0.0, timer - delta)
	match enemy.kind:
		"pouncer":
			return _pounce(delta, toward, distance, sees)
		"needle_eye":
			return _snipe(delta, toward, distance, sees)
		"lobber":
			if timer <= 0.0 and distance < 19.0:
				timer = 3.5
				_zone(enemy.target.global_position + (enemy.target.velocity * 0.32).limit_length(2.3), 2.7, 17.0, 1.05)
			return _space(toward, distance, 12.0)
		"fusebug":
			if not fuse_started and distance < 3.9 and sees:
				fuse_started = true
				_zone(enemy.global_position, 3.8, 28.0, 0.8, true)
			return Vector3.ZERO if fuse_started else toward
		"mender":
			return _mend(toward)
		"siphon":
			return _seek_soul(toward)
		"ricochet":
			if timer <= 0.0 and distance < 18.0:
				timer = 2.0
				enemy.aim = _bank_heading(toward)
				_shoot(enemy.aim)
			return toward.rotated(Vector3.UP, 0.9 * enemy._strafe)
		"foldsmith":
			return _foldsmith(toward, distance)
	return toward

func _space(toward: Vector3, distance: float, desired: float) -> Vector3:
	if distance < desired - 2.0:
		return -toward
	if distance > desired + 2.0:
		return toward
	return toward.rotated(Vector3.UP, 1.57 * enemy._strafe)

func _pounce(delta: float, toward: Vector3, distance: float, sees: bool) -> Vector3:
	if charge > 0.0:
		charge -= delta
		pace_scale = 4.3
		locked_move = true
		enemy.aim = heading
		return heading
	if windup > 0.0:
		windup -= delta
		enemy.aim = heading
		_show_lane(6.8, 0.66)
		if windup <= 0.0:
			lane.hide()
			charge = 0.44
			timer = 3.5
			enemy.rig.dash = 1.0
			enemy.game.sfx.play("dash", enemy.global_position)
		return Vector3.ZERO
	if timer <= 0.0 and distance < 9.0 and sees:
		heading = toward
		windup = 0.62
		_show_lane(6.8, 0.66)
		return Vector3.ZERO
	return toward

func _snipe(delta: float, toward: Vector3, distance: float, sees: bool) -> Vector3:
	if windup > 0.0:
		windup -= delta
		enemy.aim = heading
		_show_lane(32.0, 0.20)
		if windup <= 0.0:
			lane.hide()
			timer = 3.15
			_shoot(heading)
		return Vector3.ZERO
	if timer <= 0.0 and distance < 27.0 and sees:
		heading = toward
		windup = 0.95
		_show_lane(32.0, 0.20)
		return Vector3.ZERO
	return _space(toward, distance, 15.0)

func _shoot(direction: Vector3) -> void:
	var weapon: Dictionary = enemy.game.weapons[enemy.weapon_id]
	var origin = enemy.global_position + Vector3.UP * Actor.MUZZLE_HEIGHT
	enemy.game.projectiles.spawn(origin, direction, weapon, enemy)
	enemy.rig.recoil = 1.0
	enemy.game.sfx.play(weapon.sound, enemy.global_position)

func _bank_heading(toward: Vector3) -> Vector3:
	var world = enemy.get_world_3d().direct_space_state
	var origin = enemy.global_position + Vector3.UP * Actor.MUZZLE_HEIGHT
	var target = enemy.target.global_position + Vector3.UP * Actor.MUZZLE_HEIGHT
	for angle in [-0.44, 0.44, -0.8, 0.8, -1.2, 1.2, -1.65, 1.65]:
		var trial = toward.rotated(Vector3.UP, angle)
		var wall = world.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + trial * 14.0, 1))
		if wall.is_empty():
			continue
		var reflected = trial.bounce(wall.normal).normalized()
		var leg: Vector3 = target - wall.position
		var travel = leg.dot(reflected)
		if travel <= 0.0 or leg.distance_squared_to(reflected * travel) > 1.0:
			continue
		var bounce: Vector3 = wall.position + reflected * 0.06
		if origin.distance_to(wall.position) + travel < 36.0 and world.intersect_ray(PhysicsRayQueryParameters3D.create(bounce, target, 1)).is_empty():
			return trial
	return toward

func _show_lane(length: float, width: float) -> void:
	if not is_instance_valid(lane):
		lane = MeshInstance3D.new()
		lane.mesh = BoxMesh.new()
		lane.mesh.size = Vector3(width, 0.018, 1.0)
		lane.top_level = true
		lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lane_material = StandardMaterial3D.new()
		lane_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lane_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lane.material_override = lane_material
		enemy.add_child(lane)
	var world = enemy.get_world_3d().direct_space_state
	var start = enemy.global_position + Vector3.UP * Actor.MUZZLE_HEIGHT
	var hit = world.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + heading * length, 1))
	if not hit.is_empty():
		length = maxf(0.1, start.distance_to(hit.position))
	lane.global_position = enemy.global_position + heading * length * 0.5 + Vector3.UP * 0.037
	lane.global_rotation.y = atan2(-heading.x, -heading.z)
	lane.scale.z = length
	lane_material.albedo_color = Color(enemy.game.dimensions.active.color("enemy_warning"), 0.82)
	lane.show()

func clear_lane() -> void:
	if is_instance_valid(lane):
		lane.hide()

func _zone(at: Vector3, radius: float, damage: float, delay: float, follow: bool = false) -> void:
	var marker = ThreatZone.new()
	marker.game = enemy.game
	marker.source = enemy
	marker.radius = radius
	marker.damage = damage * enemy.damage_scale
	marker.duration = delay
	marker.time_left = delay
	marker.follows_source = follow
	marker.position = Vector3(at.x, 0.035, at.z)
	enemy.game.add_child(marker)

func _mend(toward: Vector3) -> Vector3:
	var ally: Actor
	var best = 11.0 * 11.0
	for other in enemy.game.actors:
		if other == enemy or other.team != enemy.team or other.is_boss() or other.kind == "mender" or other.health >= other.max_health:
			continue
		var gap = other.global_position.distance_squared_to(enemy.global_position)
		if gap < best:
			best = gap
			ally = other
	if ally == null:
		return _space(toward, enemy.global_position.distance_to(enemy.target.global_position), 10.0)
	if best <= 36.0 and timer <= 0.0:
		timer = 4.2
		var at = enemy.global_position
		enemy.game.vfx.burst(at + Vector3.UP, "mender", 16, 7.0)
		for other in enemy.game.actors:
			if other.team == enemy.team and not other.is_boss() and other.kind != "mender" and other.health < other.max_health and at.distance_squared_to(other.global_position) <= 36.0 and enemy.game.clear_line(at, other.global_position):
				other.health = minf(other.max_health, other.health + 18.0)
				enemy.game.vfx.burst(other.global_position + Vector3.UP, "mender", 7, 3.0)
	return (ally.global_position - enemy.global_position).normalized() if best > 9.0 else Vector3.ZERO

func _seek_soul(toward: Vector3) -> Vector3:
	var closest: Node3D
	var best = 16.0 * 16.0
	for pickup in enemy.game.pickups:
		if pickup.get_meta("what") != "soul":
			continue
		var gap = enemy.global_position.distance_squared_to(pickup.position)
		if gap < best and enemy.game.clear_line(enemy.global_position, Vector3(pickup.position.x, 0.0, pickup.position.z)):
			closest = pickup
			best = gap
	if closest == null:
		return toward
	if best < 1.35 * 1.35:
		enemy.stolen_souls += int(closest.get_meta("value"))
		enemy.game.vfx.burst(closest.position, "siphon", 10, 4.0)
		enemy.game.remove_pickup(closest)
		return toward
	var offset = closest.position - enemy.global_position
	offset.y = 0.0
	return offset.normalized()

func _foldsmith(toward: Vector3, distance: float) -> Vector3:
	if timer <= 0.0:
		timer = 2.65 if enemy.health < enemy.max_health * 0.5 else 3.6
		match pattern:
			0:
				var at = enemy.target.global_position
				var side = toward.rotated(Vector3.UP, PI * 0.5) * 4.6
				_zone(at - side, 3.2, 21.0, 1.1)
				_zone(at + side, 3.2, 21.0, 1.1)
				_zone(at, 3.0, 18.0, 1.64)
			1:
				var at = enemy.global_position + Vector3.UP * Actor.MUZZLE_HEIGHT
				var weapon: Dictionary = enemy.game.weapons[enemy.weapon_id]
				for i in [-2, -1, 0, 1, 2]:
					enemy.game.projectiles.spawn(at, toward.rotated(Vector3.UP, i * 0.22), weapon, enemy)
				enemy.rig.recoil = 1.0
				enemy.game.sfx.play("boss_shot", enemy.global_position)
			2:
				enemy.game.director.reinforce(enemy.global_position, 1, "bulwark")
				enemy.game.director.reinforce(enemy.global_position, 2, "fusebug")
		pattern = (pattern + 1) % 3
	return _space(toward, distance, 11.0)
