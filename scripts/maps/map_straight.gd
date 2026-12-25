extends "res://scripts/maps/map_base.gd"

func _ready() -> void:
	map_id = "map_straight"
	display_name = "直线加速场"
	add_to_group("test_map")
	_make_env(Color(0.45, 0.28, 0.16), 1.4, Vector3(-28, 40, 0), Color(0.55, 0.38, 0.28))
	var asphalt := MapMesh.solid(Color(0.18, 0.18, 0.2), 0.9)
	var dirt := MapMesh.solid(Color(0.28, 0.24, 0.16), 0.95)
	# One collision slab, top at y = 0. Visuals join in XZ without overlapping.
	_collision_box(Vector3(100, 0.2, 3640), Vector3(0, -0.1, -1740), "ground")
	_visual_box(Vector3(16, 0.002, 3540), Vector3(0, 0.001, -1730), asphalt, "runway")
	_visual_box(Vector3(32, 0.002, 3540), Vector3(-24, 0.001, -1730), dirt, "dirt_l")
	_visual_box(Vector3(32, 0.002, 3540), Vector3(24, 0.001, -1730), dirt, "dirt_r")
	_visual_box(Vector3(80, 0.002, 40), Vector3(0, 0.001, 60), dirt, "dirt_n")
	_visual_box(Vector3(80, 0.002, 60), Vector3(0, 0.001, -3530), dirt, "dirt_s")
	_collision_box(Vector3(18, 2.2, 0.6), Vector3(0, 1.0, -3500), "end_wall")
	for i in range(7):
		var x := -7.2 + float(i) * 2.4
		_prop("res://assets/models/props/barrier.glb", Vector3(x, 0.0, -3500), 0.0)
	_visual_box(Vector3(16, 0.02, 0.4), Vector3(0, 0.011, -402.34), MapMesh.solid(Color(0.92, 0.9, 0.2)), "quarter")
	for i in range(1, 31):
		var z := -float(i) * 100.0
		_prop("res://assets/models/props/distance_board.glb", Vector3(9.2, 0, z), 0.0)
	spawn_xform = Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0))


func get_surface_at(pos: Vector3) -> StringName:
	if absf(pos.x) <= 8.0 and pos.z <= 40.0 and pos.z >= -3500.0:
		return &"asphalt"
	return &"dirt"
