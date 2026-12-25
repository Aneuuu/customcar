extends "res://scripts/maps/map_base.gd"

func _ready() -> void:
	map_id = "map_straight"
	display_name = "直线加速场"
	add_to_group("test_map")
	_make_look("dusk")
	var asphalt := MapMesh.solid(Color(0.17, 0.17, 0.19), 0.9)
	var dirt := MapMesh.solid(Color(0.28, 0.22, 0.16), 0.95)
	var white := _emit_mat(Color(0.95, 0.95, 0.92), 0.35)
	var yellow := MapMesh.solid(Color(0.90, 0.78, 0.18), 0.5)
	_infinite_ground("ground")
	_collision_box(Vector3(12000, 0.2, 12000), Vector3(0, -0.1, 0), "ground_pad")
	_visual_box(Vector3(16, 0.002, 3540), Vector3(0, 0.001, -1730), asphalt, "runway")
	_visual_box(Vector3(2984, 0.002, 8000), Vector3(-1500, 0.001, 0), dirt, "dirt_l")
	_visual_box(Vector3(2984, 0.002, 8000), Vector3(1500, 0.001, 0), dirt, "dirt_r")
	_visual_box(Vector3(16, 0.002, 2230), Vector3(0, 0.001, 1155), dirt, "dirt_n")
	_visual_box(Vector3(16, 0.002, 2500), Vector3(0, 0.001, -4750), dirt, "dirt_s")
	_collision_box(Vector3(18, 2.2, 0.6), Vector3(0, 1.0, -3500), "end_wall")
	for i in range(7):
		var x := -7.2 + float(i) * 2.4
		_prop("res://assets/models/props/barrier.glb", Vector3(x, 0.0, -3500), 0.0)
	_visual_box(Vector3(16, 0.02, 0.4), Vector3(0, 0.012, -402.34), yellow, "quarter")
	_visual_box(Vector3(16, 0.02, 0.35), Vector3(0, 0.012, 0.0), white, "start_line")
	_visual_box(Vector3(0.32, 0.014, 3540), Vector3(-7.85, 0.014, -1730), white, "edge_l")
	_visual_box(Vector3(0.32, 0.014, 3540), Vector3(7.85, 0.014, -1730), white, "edge_r")
	var z := -4.5
	var di := 0
	while z > -3490.0:
		_visual_box(Vector3(0.14, 0.012, 9.0), Vector3(0.0, 0.012, z), white, "dash_%d" % di)
		di += 1
		z -= 18.0
	for i in range(1, 31):
		var bz := -float(i) * 100.0
		_prop("res://assets/models/props/distance_board.glb", Vector3(9.2, 0, bz), 0.0)
		_label3d("%d m" % (i * 100), Vector3(9.2, 1.25, bz), PI)
	_prop("res://assets/models/props/distance_board.glb", Vector3(9.2, 0, -402.34), 0.0)
	_prop("res://assets/models/props/distance_board.glb", Vector3(-9.2, 0, -402.34), 0.0)
	_label3d("402 m", Vector3(9.2, 1.25, -402.34), PI)
	_label3d("402 m", Vector3(-9.2, 1.25, -402.34), PI)
	var lamp_m := _emit_mat(Color(1.0, 0.82, 0.45), 1.8)
	var lz := 0.0
	var li := 0
	while lz > -3500.0:
		_visual_box(Vector3(0.18, 0.45, 0.18), Vector3(-9.5, 0.22, lz), lamp_m, "rwy_l_%d" % li)
		_visual_box(Vector3(0.18, 0.45, 0.18), Vector3(9.5, 0.22, lz), lamp_m, "rwy_r_%d" % li)
		li += 1
		lz -= 50.0
	var hangar := MapMesh.solid(Color(0.32, 0.30, 0.28), 0.85)
	_visual_box(Vector3(48, 10, 22), Vector3(-70, 5.0, -180), hangar, "hangar_a")
	_visual_box(Vector3(40, 8, 18), Vector3(75, 4.0, -620), hangar, "hangar_b")
	_visual_box(Vector3(52, 11, 24), Vector3(-80, 5.5, -1400), hangar, "hangar_c")
	spawn_xform = Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0))


func get_surface_at(pos: Vector3) -> StringName:
	if absf(pos.x) <= 8.0 and pos.z <= 40.0 and pos.z >= -3500.0:
		return &"asphalt"
	return &"dirt"
