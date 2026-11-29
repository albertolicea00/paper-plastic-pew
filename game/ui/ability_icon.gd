class_name AbilityIcon
extends Control
## A round badge with one symbol per draft card. Family tints stay the same in
## every dimension so a card reads at a glance; fusions blend their parents.

const TINTS = {
	"Fire": Color("ff7a2f"),
	"Ice": Color("5fd0ff"),
	"Lightning": Color("ffd23f"),
	"Familiar": Color("b98cff"),
	"Blades": Color("c7d2de"),
}

var id = ""
var pack: DimensionPack

static func make(card_id: String, world: DimensionPack, side: float) -> AbilityIcon:
	var icon = AbilityIcon.new()
	icon.id = card_id
	icon.pack = world
	icon.custom_minimum_size = Vector2.ONE * side
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

static func tint(card_id: String, world: DimensionPack) -> Color:
	var card: Dictionary = RunBuild.CARDS[card_id]
	if card.has("requires"):
		var parents = card.requires.keys()
		return tint(parents[0], world).lerp(tint(parents[1], world), 0.5)
	return TINTS.get(card.get("family", ""), world.color("ui_accent"))

func _draw() -> void:
	var r = minf(size.x, size.y) * 0.5
	var at = size * 0.5
	var ink = pack.color("ink")
	draw_circle(at, r, ink)
	draw_circle(at, r - maxf(2.0, r * 0.09), tint(id, pack))
	if RunBuild.CARDS[id].has("requires"):
		draw_arc(at, r * 0.8, 0.0, TAU, 32, Color(ink, 0.45), maxf(1.5, r * 0.05), true)
	_glyph(at, r * 0.58, ink, maxf(2.0, r * 0.12))

func _glyph(at: Vector2, r: float, col: Color, w: float) -> void:
	match id:
		"size":
			draw_circle(at + Vector2(r * 0.22, r * 0.12), r * 0.62, col)
			draw_circle(at + Vector2(-r * 0.62, -r * 0.55), r * 0.26, col)
		"rate":
			for x in [-0.7, 0.0, 0.7]:
				_chevron(at + Vector2(x * r, 0.0), r * 0.42, col, w)
		"spread":
			var base = at + Vector2(0.0, r * 0.85)
			for angle in [-0.55, 0.0, 0.55]:
				var tip = base + Vector2(0.0, -r * 1.7).rotated(angle)
				draw_line(base, tip, col, w, true)
				draw_circle(tip, w * 0.9, col)
		"force":
			_drop(at + Vector2(0.0, r * 0.1), r * 0.85, col)
		"pierce":
			draw_arc(at + Vector2(r * 0.15, 0.0), r * 0.45, 0.0, TAU, 20, col, w, true)
			draw_line(at + Vector2(-r, 0.0), at + Vector2(r * 0.75, 0.0), col, w, true)
			_head(at + Vector2(r, 0.0), Vector2.RIGHT, r * 0.45, col)
		"vigor":
			_heart(at, r * 0.95, col)
		"dash":
			for y in [-0.45, 0.0, 0.45]:
				draw_line(at + Vector2(-r, y * r), at + Vector2(-r * 0.1 - absf(y) * r * 0.6, y * r), col, w, true)
			_head(at + Vector2(r * 0.95, 0.0), Vector2.RIGHT, r * 1.3, col)
		"magnet":
			draw_arc(at + Vector2(0.0, -r * 0.05), r * 0.62, 0.0, PI, 16, col, w * 1.6, true)
			for side in [-1.0, 1.0]:
				draw_line(at + Vector2(side * r * 0.62, -r * 0.05), at + Vector2(side * r * 0.62, -r * 0.85), col, w * 1.6, true)
		"haste":
			_poly(at, r, [Vector2(-0.35, -0.9), Vector2(0.15, -0.9), Vector2(0.15, 0.2), Vector2(0.95, 0.45), Vector2(0.95, 0.85), Vector2(-0.35, 0.85)], col)
			for y in [-0.3, 0.2]:
				draw_line(at + Vector2(-r * 1.05, y * r), at + Vector2(-r * 0.55, y * r), col, w * 0.8, true)
		"ember":
			_flame(at, r, col)
		"frost":
			_flake(at, r, col, w)
		"arc":
			_bolt(at, r, col)
		"bird":
			_bird(at, r, col)
		"kunai":
			draw_arc(at, r * 0.7, 0.0, TAU, 24, col, w * 0.6, true)
			draw_circle(at, r * 0.18, col)
			for angle in [-0.6, 0.6 + PI]:
				_blade(at + Vector2.from_angle(angle) * r * 0.7, angle + PI * 0.5, r * 0.8, col)
		"thermal":
			for i in 8:
				var spike = Vector2.from_angle(i * TAU / 8.0)
				draw_line(at + spike * r * 0.35, at + spike * r * (1.0 if i % 2 == 0 else 0.7), col, w, true)
			draw_circle(at, r * 0.3, col)
		"wildfire":
			_flame(at + Vector2(-r * 0.4, r * 0.15), r * 0.7, col)
			_flame(at + Vector2(r * 0.45, -r * 0.1), r * 0.8, col)
		"ice_blades":
			_blade(at, 0.0, r * 1.05, col)
			_flake(at + Vector2(r * 0.65, r * 0.55), r * 0.38, col, w * 0.7)
		"stormwing":
			_bird(at + Vector2(0.0, -r * 0.25), r * 0.8, col)
			_bolt(at + Vector2(r * 0.15, r * 0.55), r * 0.45, col)
		"feather_guard":
			draw_arc(at, r * 0.95, 0.0, TAU, 24, col, w * 0.6, true)
			_poly(at, r, [Vector2(0.45, -0.65), Vector2(0.15, 0.25), Vector2(-0.45, 0.65), Vector2(-0.15, -0.25)], col)

func _poly(at: Vector2, r: float, points: Array, col: Color) -> void:
	var shape = PackedVector2Array()
	for point in points:
		shape.append(at + point * r)
	draw_colored_polygon(shape, col)

func _chevron(at: Vector2, r: float, col: Color, w: float) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-r * 0.5, -r), at + Vector2(r * 0.5, 0.0), at + Vector2(-r * 0.5, r)]), col, w, true)

func _head(tip: Vector2, dir: Vector2, length: float, col: Color) -> void:
	var back = tip - dir * length * 0.6
	var side = dir.orthogonal() * length * 0.4
	draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), col)

func _drop(at: Vector2, r: float, col: Color) -> void:
	draw_circle(at + Vector2(0.0, r * 0.3), r * 0.6, col)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -r), at + Vector2(r * 0.55, r * 0.1), at + Vector2(-r * 0.55, r * 0.1)]), col)

func _heart(at: Vector2, r: float, col: Color) -> void:
	for side in [-1.0, 1.0]:
		draw_circle(at + Vector2(side * r * 0.42, -r * 0.25), r * 0.45, col)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.84, -r * 0.1), at + Vector2(r * 0.84, -r * 0.1), at + Vector2(0.0, r * 0.85)]), col)

func _flame(at: Vector2, r: float, col: Color) -> void:
	_poly(at, r, [Vector2(0.0, -1.0), Vector2(0.3, -0.45), Vector2(0.6, -0.05), Vector2(0.65, 0.45), Vector2(0.35, 0.85),
		Vector2(0.0, 0.95), Vector2(-0.35, 0.85), Vector2(-0.65, 0.45), Vector2(-0.55, 0.0), Vector2(-0.3, 0.2), Vector2(-0.2, -0.4)], col)

func _flake(at: Vector2, r: float, col: Color, w: float) -> void:
	for i in 3:
		var arm = Vector2.from_angle(i * PI / 3.0 + PI * 0.5) * r
		draw_line(at - arm, at + arm, col, w, true)
		for end in [arm, -arm]:
			var twig = at + end * 0.6
			draw_line(twig, twig + end.rotated(0.8) * 0.3, col, w * 0.8, true)
			draw_line(twig, twig + end.rotated(-0.8) * 0.3, col, w * 0.8, true)

func _bolt(at: Vector2, r: float, col: Color) -> void:
	_poly(at, r, [Vector2(0.2, -1.0), Vector2(-0.55, 0.15), Vector2(-0.05, 0.15), Vector2(-0.25, 1.0), Vector2(0.55, -0.2), Vector2(0.05, -0.2)], col)

func _bird(at: Vector2, r: float, col: Color) -> void:
	_poly(at, r, [Vector2(-1.0, -0.35), Vector2(-0.45, -0.25), Vector2(0.0, 0.2), Vector2(0.45, -0.25), Vector2(1.0, -0.35),
		Vector2(0.55, 0.15), Vector2(0.0, 0.6), Vector2(-0.55, 0.15)], col)

func _blade(at: Vector2, angle: float, r: float, col: Color) -> void:
	var along = Vector2.from_angle(angle - PI * 0.5) * r
	var across = along.orthogonal() * 0.28
	draw_colored_polygon(PackedVector2Array([at - along, at + across, at + along, at - across]), col)
