class_name ThreatZone
extends Node3D
## A visible warning on the ground before enemy area damage lands.

var game: GameMatch
var source: Enemy
var radius: float
var damage: float
var time_left: float
var duration: float
var follows_source: bool
var ring: MeshInstance3D
var fill: MeshInstance3D
var material_ring: StandardMaterial3D
var material_fill: StandardMaterial3D

func _ready() -> void:
	var band = TorusMesh.new()
	band.inner_radius = radius - 0.10
	band.outer_radius = radius
	band.rings = 24
	band.ring_segments = 6
	ring = _marker(band)
	material_ring = ring.material_override
	var disc = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.015
	disc.radial_segments = 32
	fill = _marker(disc)
	material_fill = fill.material_override

func _marker(mesh: Mesh) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(game.dimensions.active.color("enemy_warning"), 0.65)
	node.material_override = mat
	add_child(node)
	return node

func _physics_process(delta: float) -> void:
	if not game.playing:
		return
	if follows_source:
		if not is_instance_valid(source) or not source.alive:
			queue_free()
			return
		position = source.global_position + Vector3.UP * 0.035
	time_left -= delta
	var charge = clampf(1.0 - time_left / duration, 0.0, 1.0)
	var color = game.dimensions.active.color("enemy_warning")
	material_ring.albedo_color = Color(color, 0.96)
	material_fill.albedo_color = Color(color, 0.16 + 0.34 * charge)
	fill.scale = Vector3(maxf(0.03, charge), 1.0, maxf(0.03, charge))
	if time_left <= 0.0:
		var at = position - Vector3.UP * 0.035
		var player = game.player
		if player.global_position.distance_squared_to(at) <= radius * radius and game.clear_line(at, player.global_position):
			player.take_damage(damage, source if is_instance_valid(source) else null)
		game.vfx.burst(at + Vector3.UP * 0.4, "enemy_warning", 22, 7.0)
		game.sfx.play("explosion", at)
		if follows_source:
			source.die(null)
		queue_free()
