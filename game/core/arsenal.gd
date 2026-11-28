class_name Arsenal
extends Node3D
## Resolves player-owned effects. Secondary hits are direct damage and never
## enter the blaster impact path, so fusions cannot retrigger one another.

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
