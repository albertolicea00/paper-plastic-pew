class_name GameMatch
extends Node3D
## One play session: arena, actors, camera and the systems around them.
## config: {dimension, touch, autopilot, shift}

const PLAYER_TEAM = 1
const ENEMY_TEAM = 2
const CAMERA_OFFSET = Vector3(0, 21, 12)
# Camera views, chosen in the options: from above, behind the character, from the weapon.
const VIEWS = ["top", "shoulder", "weapon"]
const VIEW_NAMES = {"top": "Top-down", "shoulder": "Behind", "weapon": "Weapon"}
const VIEW_FOV = {"top": 45.0, "shoulder": 62.0, "weapon": 74.0}
const WARM_ROLES = ["floor", "wall", "prop", "character", "weapon", "bullet", "pickup", "flash"]
const FIRST_SOUL_TARGET = 4
const SOUL_TARGET_STEP = 3
const DATA = "res://core/data/"

var main: Node
var cheats = RunCheats.new()
var config: Dictionary = {}
var dimensions: Dimensions
var sfx: Sfx
var weapons: Dictionary = {}
var kinds: Dictionary = {}
var playing = false
var paused = false
var over = false
var choosing_upgrade = false
var inspecting_abilities = false
var offered_upgrades: Array = []
var souls = 0
var souls_collected = 0
var soul_target = FIRST_SOUL_TARGET
var autopilot = false
var shifting = false
var time_scale = 1.0
var score = 0
var arena: Arena
var player: Player
var projectiles: Projectiles
var vfx: Vfx
var director: Director
var camera: Camera3D
var input: TwinInput
var touch: TouchSticks
var hud: Hud
var world: WorldEnvironment
var sun: DirectionalLight3D
var actors: Array[Actor] = []
var pickups: Array[Node3D] = []
var view = "top"
var focus = Vector3.ZERO

static func read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA + file))

func setup(owner_main: Node, match_config: Dictionary) -> void:
	main = owner_main
	cheats.game = self
	config = match_config
	dimensions = main.dimensions
	sfx = main.sfx
	autopilot = config.get("autopilot", false)
	shifting = config.get("shift", false)

func _ready() -> void:
	weapons = read("weapons.json")
	kinds = read("enemies.json")
	dimensions.shift_to(config.get("dimension", dimensions.active.id))
	world = WorldEnvironment.new()
	world.environment = Environment.new()
	add_child(world)
	sun = DirectionalLight3D.new()
	add_child(sun)
	arena = Arena.new()
	add_child(arena)
	arena.build({"name": "Endless", "size": [60, 60], "player": [0, 0], "spawns": [], "endless": true})
	projectiles = Projectiles.new()
	vfx = Vfx.new()
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 150.0
	camera.position = CAMERA_OFFSET
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	player = spawn("player", arena.player_start, PLAYER_TEAM) as Player
	player.persistent = true
	add_child(projectiles)
	add_child(vfx)
	focus = player.position
	var layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	touch = TouchSticks.new()
	touch.visible = config.get("touch", false)
	touch.auto_fire = main.settings.get("auto_fire", false)
	touch.save_auto = func(value): main.set_setting("auto_fire", value)
	layer.add_child(touch)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	touch.hud = hud
	input = TwinInput.new()
	input.game = self
	input.touch = touch
	if touch.visible:
		input.device = "touch"
	add_child(input)
	director = Director.new()
	director.game = self
	add_child(director)
	dimensions.shifted.connect(_on_shift)
	_apply_environment(dimensions.active)
	_warm_up()
	sfx.music()
	Input.emulate_mouse_from_touch = false
	playing = true
	set_view(config.get("view", main.settings.get("view", "top")))
	director.start()

func spawn(kind: String, at: Vector3, team: int) -> Actor:
	var actor: Actor = Player.new() if kind == "player" else Enemy.new()
	actor.setup(self, kind, team)
	actor.position = at
	add_child(actor)
	actor.died.connect(_on_died)
	actors.append(actor)
	return actor

func clear_test_arena() -> void:
	for child in get_children():
		if child is Enemy or child is ThreatZone:
			remove_child(child)
			child.queue_free()
	actors.assign([player])
	for pickup in pickups.duplicate():
		pickup.hide()
		remove_pickup(pickup)
	projectiles.clear()

func nearest_hostile(actor: Actor) -> Actor:
	var best: Actor = null
	var best_gap = INF
	for other in actors:
		if other.alive and other.team != actor.team:
			var gap = other.global_position.distance_squared_to(actor.global_position)
			if gap < best_gap:
				best_gap = gap
				best = other
	return best

## True when no world geometry blocks the straight line between two points.
func clear_line(from: Vector3, to: Vector3) -> bool:
	var lift = Vector3(0, Actor.MUZZLE_HEIGHT, 0)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + lift, to + lift, 1)).is_empty()

func on_hit(actor: Actor, _amount: float, from: Actor) -> void:
	if actor == player:
		vfx.shake(0.35)
		vfx.impact(0.6)
		sfx.play("hurt")
		if is_instance_valid(from):
			hud.hit_from(from.global_position)
	else:
		sfx.play("hit", actor.global_position)

func _on_died(actor: Actor, killer: Actor) -> void:
	if not actor.persistent:
		actors.erase(actor)
	vfx.burst(actor.global_position + Vector3(0, 0.8, 0), actor.spec.look.get("color", "grunt"), 18 if not actor.is_boss() else 60, 8.0)
	sfx.play("die", actor.global_position)
	if killer == player and actor != player:
		score += int(actor.spec.get("score", 0)) * (2 if shifting else 1)
		vfx.hitstop(3.0 if actor.is_boss() else 1.0)
		vfx.impact(0.5)
		if actor.team == ENEMY_TEAM:
			if player.build.picks < RunBuild.LIMIT:
				drop(actor.global_position, "soul", int(actor.spec.get("souls", 1)) + (actor as Enemy).stolen_souls)
			if randf() < 0.09:
				drop(actor.global_position + Vector3(0.65, 0, 0), "health")
	director.on_death(actor)

func set_view(next: String) -> void:
	view = next if next in VIEWS else "top"
	camera.fov = VIEW_FOV[view]
	player.rig.set_first_person(view == "weapon")
	_update_mouse()

# Views that turn with the mouse need it captured while the fight is on.
func _update_mouse() -> void:
	var grab = playing and view != "top" and not autopilot and input.device == "mouse"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if grab else Input.MOUSE_MODE_VISIBLE

func _place_camera() -> void:
	var at = player.global_position
	var aim = player.aim
	match view:
		"shoulder":
			var head = at + Vector3(0, 1.5, 0)
			var seat = head - aim * 5.0 + Vector3(0, 1.7, 0) + aim.rotated(Vector3.UP, -PI * 0.5) * 0.7
			# Walls push the camera in instead of hiding the character.
			var hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, seat, 1))
			if not hit.is_empty():
				seat = hit.position + (head - seat).normalized() * 0.3
			camera.position = seat
			camera.look_at(at + aim * 6.0 + Vector3(0, 1.0, 0))
		"weapon":
			camera.position = at + Vector3(0, 1.3, 0) - aim * 0.25
			camera.look_at(camera.position + aim)
		_:
			camera.position = focus + CAMERA_OFFSET
			camera.look_at(focus)
	camera.position += vfx.camera_offset() * (0.25 if view != "top" else 1.0)

func drop(at: Vector3, what: String, value: int = 0) -> void:
	var node = Node3D.new()
	node.position = arena.clamp_inside(at) + Vector3(0, 0.6, 0)
	node.set_meta("what", what)
	node.set_meta("value", value)
	node.set_meta("life", 30.0 if what == "soul" else 14.0)
	add_child(node)
	_style_pickup(node, dimensions.active)
	pickups.append(node)

func remove_pickup(node: Node3D) -> void:
	pickups.erase(node)
	node.queue_free()

func _style_pickup(node: Node3D, pack: DimensionPack) -> void:
	if node.get_meta("what") == "health":
		pack.builder.pickup(node, "health")
		return
	var value: int = node.get_meta("value")
	var radius = 0.15 + 0.085 * sqrt(float(value))
	var sphere = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var light = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = pack.color("pickup_soul")
	var orb = MeshInstance3D.new()
	orb.mesh = sphere
	orb.material_override = light
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(orb)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("abilities"):
		set_abilities_open(not inspecting_abilities)
	elif Input.is_action_just_pressed("pause"):
		if is_instance_valid(hud.cheat_screen):
			hud.close_cheats()
		elif inspecting_abilities:
			set_abilities_open(false)
		else:
			set_paused(not paused)
	if Input.is_action_just_pressed("view") and playing:
		set_view(VIEWS[(VIEWS.find(view) + 1) % VIEWS.size()])
		main.set_setting("view", view)
		hud.announce(VIEW_NAMES[view], "", 1.0)
	if not playing:
		return
	_update_mouse()
	if arena.endless and player.alive:
		arena.stream(player.global_position)
	# Heartbeat rises as the player nears death (below a third of health).
	var frac = player.health / player.max_health if player.alive else 1.0
	sfx.danger = clampf((0.33 - frac) / 0.33, 0.0, 1.0)
	var lead = player.aim * 2.0 if player.alive else Vector3.ZERO
	focus = focus.lerp(arena.clamp_inside(player.global_position + lead, 3.0), 1.0 - exp(-delta * 6.0))
	_place_camera()
	for node in pickups.duplicate():
		node.rotation.y += delta * 2.5
		node.position.y = 0.6 + sin(node.rotation.y * 1.3) * 0.12
		var life: float = node.get_meta("life") - delta
		node.set_meta("life", life)
		node.visible = life > 3.0 or fmod(life, 0.3) > 0.12
		var what: String = node.get_meta("what")
		var reach = player.soul_reach if what == "soul" else 1.3
		var taken = player.alive and node.position.distance_to(player.global_position + Vector3(0, 0.6, 0)) < reach
		if taken:
			if what == "health":
				player.heal(30.0)
			else:
				souls += int(node.get_meta("value"))
				souls_collected += int(node.get_meta("value"))
			sfx.play("pickup")
			vfx.burst(node.position, "pickup_" + what, 10, 5.0)
		if taken or life <= 0.0:
			remove_pickup(node)
	_offer_upgrade()

func _offer_upgrade() -> void:
	if souls < soul_target:
		return
	offered_upgrades = player.build.draft()
	if offered_upgrades.is_empty():
		return
	choosing_upgrade = true
	_suspend_fight(true)
	sfx.duck(0.35)
	hud.show_upgrades(offered_upgrades)

func choose_upgrade(id: String) -> void:
	if not choosing_upgrade or not offered_upgrades.has(id) or not player.apply_upgrade(id):
		return
	offered_upgrades.clear()
	souls -= soul_target
	soul_target += SOUL_TARGET_STEP
	choosing_upgrade = false
	sfx.play("swap")
	if souls >= soul_target and player.build.picks < RunBuild.LIMIT:
		_offer_upgrade()
		return
	hud.hide_upgrades()
	_suspend_fight(false)
	sfx.duck(1.0)

func _suspend_fight(value: bool) -> void:
	playing = not value
	touch.reset()
	input.take_look()
	touch.visible = not value and (input.device == "touch" or config.get("touch", false))
	Input.emulate_mouse_from_touch = value
	_update_mouse()

func set_abilities_open(value: bool) -> void:
	if value == inspecting_abilities or (value and not playing):
		return
	inspecting_abilities = value
	_suspend_fight(value)
	sfx.duck(0.35 if value else 1.0)
	if value:
		hud.show_abilities()
	else:
		hud.hide_abilities()

func set_paused(value: bool) -> void:
	if over or choosing_upgrade or inspecting_abilities or is_instance_valid(hud.cheat_screen):
		return
	paused = value
	_suspend_fight(value)
	# Dip the music while paused so the menu reads as a lull.
	sfx.duck(0.35 if value else 1.0)
	sfx.play("swap")
	hud.show_sheet("Paused" if value else "", "")

func end() -> void:
	if over:
		return
	over = true
	paused = false
	hud.close_cheats()
	inspecting_abilities = false
	hud.hide_abilities()
	_suspend_fight(true)
	Engine.time_scale = time_scale
	sfx.danger = 0.0
	sfx.duck(0.5)
	sfx.play("lose")
	if not cheats.used:
		main.record("endless_survival", score, {"wave": director.wave, "kills": player.kills, "souls": souls_collected})
	hud.show_sheet("Game over", director.summary())

func _on_shift(pack: DimensionPack) -> void:
	_apply_environment(pack)
	vfx.shift_flash(pack)
	sfx.play("shift")
	sfx.music()
	hud.announce(pack.title, pack.tagline, 2.2)
	for node in pickups:
		for child in node.get_children():
			child.free()
		_style_pickup(node, pack)

func _apply_environment(pack: DimensionPack) -> void:
	var settings = pack.environment
	var environment = world.environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = pack.color("bg")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.html(settings.ambient)
	environment.ambient_light_energy = float(settings.ambient_energy)
	sun.light_color = Color.html(settings.light)
	sun.light_energy = float(settings.light_energy)
	sun.rotation_degrees = Vector3(float(settings.light_pitch), float(settings.light_yaw), 0)
	sun.shadow_enabled = bool(settings.shadows)

# Draw one tiny mesh per shader of every pack for a few frames so the first
# real dimension shift does not stall on shader compilation.
func _warm_up() -> void:
	var holder = Node3D.new()
	holder.position = Vector3(focus.x, -0.6, focus.z)
	add_child(holder)
	var quad = QuadMesh.new()
	quad.size = Vector2.ONE * 0.05
	var swarm = MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.mesh = quad
	swarm.instance_count = 1
	swarm.set_instance_transform(0, Transform3D.IDENTITY)
	for pack in dimensions.packs:
		for role in WARM_ROLES:
			var node: GeometryInstance3D
			if role == "bullet":
				node = MultiMeshInstance3D.new()
				node.multimesh = swarm
			else:
				node = MeshInstance3D.new()
				node.mesh = quad
			node.material_override = pack.material(role, "flash")
			holder.add_child(node)
		if pack.overlay != null:
			var dot = ColorRect.new()
			dot.size = Vector2(2, 2)
			dot.material = pack.overlay
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vfx.layer.add_child(dot)
			get_tree().create_timer(0.5).timeout.connect(dot.queue_free)
	get_tree().create_timer(0.5).timeout.connect(holder.queue_free)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Input.emulate_mouse_from_touch = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
