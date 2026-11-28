class_name EnemyBadges
extends RefCounted
## Shared silhouette details added to the active dimension's character rig.

static func dress(rig: CharacterRig, id: String, shapes: DimensionBuilder) -> void:
	match id:
		"pouncer":
			for side in [-1, 1]:
				rig.add_part("fin_%s" % side, shapes.cone(0.18, 0.78), Vector3(side * 0.4, 1.35, 0.06), "pouncer", "character", Vector3(0.65, 0.0, -side * 0.75))
		"fusebug":
			rig.add_part("charge_pack", shapes.sphere(0.39), Vector3(0, 0.95, 0.36), "fusebug")
			rig.add_part("fuse", shapes.cone(0.12, 0.45), Vector3(0, 1.44, 0.36), "flash")
		"lobber":
			rig.add_part("mortar", shapes.cylinder(0.25, 0.75), Vector3(0, 1.76, 0.22), "lobber", "weapon", Vector3(0.63, 0, 0))
			rig.add_part("mortar_rim", shapes.cylinder(0.28, 0.14), Vector3(0, 2.04, 0.43), "ink", "weapon", Vector3(0.63, 0, 0))
		"bulwark":
			rig.add_part("shield_plate", shapes.box(Vector3(1.33, 1.13, 0.15)), Vector3(0, 0.91, -0.58), "bulwark")
			rig.add_part("shield_bar", shapes.box(Vector3(1.38, 0.16, 0.20)), Vector3(0, 1.32, -0.59), "flash")
		"needle_eye":
			rig.add_part("scope", shapes.box(Vector3(0.31, 0.29, 1.16)), Vector3(0.49, 1.3, -0.68), "needle_eye", "weapon")
			rig.add_part("sight", shapes.sphere(0.13), Vector3(0.49, 1.3, -1.25), "enemy_warning")
		"mender":
			rig.add_part("medical_pack", shapes.box(Vector3(0.75, 0.72, 0.40)), Vector3(0, 1.13, 0.38), "mender")
			rig.add_part("cross_vert", shapes.box(Vector3(0.17, 0.10, 0.54)), Vector3(0, 1.54, 0.38), "flash")
			rig.add_part("cross_horz", shapes.box(Vector3(0.54, 0.10, 0.17)), Vector3(0, 1.54, 0.38), "flash")
		"splitter":
			for side in [-1, 1]:
				rig.add_part("pod_%s" % side, shapes.capsule(0.22, 0.78), Vector3(side * 0.48, 1.24, 0.24), "splitter", "character", Vector3(0.48, 0.0, side * 0.22))
		"siphon":
			rig.add_part("vessel", shapes.cylinder(0.30, 0.61), Vector3(0, 1.15, 0.40), "siphon")
			rig.add_part("vessel_glow", shapes.sphere(0.21), Vector3(0, 1.55, 0.41), "pickup_soul", "pickup")
		"ricochet":
			for side in [-1, 1]:
				rig.add_part("mirror_%s" % side, shapes.box(Vector3(0.35, 0.52, 0.14)), Vector3(side * 0.53, 1.37, 0.0), "ricochet", "character", Vector3(0, side * 0.55, side * 0.45))
		"foldsmith":
			for side in [-1, 1]:
				rig.add_part("fold_%s" % side, shapes.box(Vector3(0.58, 0.17, 0.92)), Vector3(side * 0.58, 1.24, 0.04), "foldsmith", "character", Vector3(0.0, side * 0.37, side * 0.30))
			rig.add_part("crest", shapes.box(Vector3(0.27, 0.21, 0.58)), Vector3(0, 2.02, 0.03), "foldsmith", "character", Vector3(0.30, 0, 0))
