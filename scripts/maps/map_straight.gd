extends "res://scripts/maps/map_base.gd"

func _ready() -> void:
	map_id = "map_straight"
	display_name = "直线加速场"
	add_to_group("test_map")
	_make_env(Color(0.45, 0.28, 0.16), 1.4, Vector3(-28, 40, 0), Color(0.55, 0.38, 0.28))
	var asphalt := MapMesh.solid(Color(0.18, 0.18, 0.2), 0.9)
	var dirt := MapMesh.solid(Color(0.28, 0.24, 0.16), 0.95)
	_static_box(Vector3(80, 0.2, 3600), Vector3(0, -0.1, -1750), dirt, "dirt")
	_static_box(Vector3(16, 0.22, 3500), Vector3(0, -0.08, -1750), asphalt, "runway")
	_static_box(Vector3(18, 2.2, 0.6), Vector3(0, 1.0, -3500), MapMesh.solid(Color(0.7, 0.2, 0.15)), "end_barrier")
	# quarter-mile mark
	_static_box(Vector3(16, 0.04, 0.4), Vector3(0, 0.04, -402.34), MapMesh.solid(Color(0.92, 0.9, 0.2)), "quarter")
	for i in range(0, 31):
		var z := -float(i) * 100.0
		_prop("res://assets/models/props/distance_board.glb", Vector3(9.2, 0, z), 0.0)
	spawn_xform = Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 2))


func get_surface_at(pos: Vector3) -> StringName:
	if absf(pos.x) <= 8.0 and pos.z <= 10.0 and pos.z >= -3500.0:
		return &"asphalt"
	return &"dirt"
