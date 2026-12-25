extends "res://scripts/maps/map_base.gd"

var zone1_on_gravel: bool = false
const RING_C := Vector3(0, 0, -520)


func _ready() -> void:
	map_id = "map_mixed"
	display_name = "混合路面场"
	add_to_group("test_map")
	_make_look("quarry")
	var dirt_m := MapMesh.solid(Color(0.42, 0.32, 0.18), 0.95)
	var asp := MapMesh.solid(Color(0.14, 0.14, 0.16), 0.88)
	var grav := MapMesh.solid(Color(0.52, 0.48, 0.40), 0.92)
	# One y=0 ground with a hole at the bump strip x∈[30,40], z∈[-120,0].
	_static_box(Vector3(10030, 0.2, 20000), Vector3(-4985, -0.1, 0), dirt_m, "dirt_w")
	_static_box(Vector3(9960, 0.2, 20000), Vector3(5020, -0.1, 0), dirt_m, "dirt_e")
	_static_box(Vector3(10, 0.2, 10000), Vector3(35, -0.1, 5000), dirt_m, "dirt_n")
	_static_box(Vector3(10, 0.2, 9880), Vector3(35, -0.1, -5060), dirt_m, "dirt_s")
	_visual_box(Vector3(10, 0.002, 410), Vector3(-7, 0.016, -195), asp, "asp_strip")
	_visual_box(Vector3(10, 0.002, 410), Vector3(7, 0.016, -195), grav, "grav_strip")
	var ring_a := MapMesh.make_visual(MapMesh.ring_strip(RING_C, 34.0, 46.0, 0.016, 64, true), asp)
	ring_a.name = "ring_asp"
	add_child(ring_a)
	var ring_g := MapMesh.make_visual(MapMesh.ring_strip(RING_C, 34.0, 46.0, 0.016, 64, false), grav)
	ring_g.name = "ring_grav"
	add_child(ring_g)
	var bump := MapMesh.grid_plane(30.0, 40.0, -120.0, 0.0, 0.25, func(x, z): return 0.04 * sin(TAU * z / 8.0), 0.0)
	var bump_body := MapMesh.make_body(bump, dirt_m)
	bump_body.name = "bumps"
	add_child(bump_body)
	_prop("res://assets/models/props/cone.glb", Vector3(-12, 0, 8))
	_prop("res://assets/models/props/cone.glb", Vector3(-2, 0, 8))
	_prop("res://assets/models/props/cone.glb", Vector3(2, 0, 8))
	_prop("res://assets/models/props/cone.glb", Vector3(12, 0, 8))
	_prop("res://assets/models/props/cone.glb", Vector3(-2, 0, -520))
	_prop("res://assets/models/props/cone.glb", Vector3(2, 0, -520))
	var bz := -8.0
	while bz > -120.0:
		_prop("res://assets/models/props/cone.glb", Vector3(28.5, 0, bz))
		_prop("res://assets/models/props/cone.glb", Vector3(41.5, 0, bz))
		bz -= 8.0
	var rock := MapMesh.solid(Color(0.38, 0.34, 0.30), 0.9)
	_visual_box(Vector3(18, 14, 80), Vector3(-95, 7.0, -200), rock, "wall_a")
	_visual_box(Vector3(22, 20, 90), Vector3(110, 10.0, -280), rock, "wall_b")
	_visual_box(Vector3(30, 16, 70), Vector3(-90, 8.0, -600), rock, "wall_c")
	_visual_box(Vector3(14, 6, 18), Vector3(55, 3.0, -80), rock, "pile_a")
	_visual_box(Vector3(16, 7, 20), Vector3(-50, 3.5, -80), rock, "pile_b")
	spawn_xform = Transform3D(Basis.IDENTITY, Vector3(-7, 0.33, 6))


func toggle_zone1() -> void:
	zone1_on_gravel = not zone1_on_gravel


func reset_zone1() -> void:
	zone1_on_gravel = false


func zone_spawn(id: int) -> Transform3D:
	match id:
		1:
			var x := 7.0 if zone1_on_gravel else -7.0
			return Transform3D(Basis.IDENTITY, Vector3(x, 0.33, 6))
		2:
			return Transform3D(Basis.IDENTITY, Vector3(-40, 0.33, -520))
		3:
			return Transform3D(Basis.IDENTITY, Vector3(35, 0.33, 90))
		_:
			return spawn_xform


func get_surface_at(pos: Vector3) -> StringName:
	if pos.x >= -12.0 and pos.x <= -2.0 and pos.z <= 10.0 and pos.z >= -400.0:
		return &"asphalt"
	if pos.x >= 2.0 and pos.x <= 12.0 and pos.z <= 10.0 and pos.z >= -400.0:
		return &"gravel"
	var d := Vector2(pos.x - RING_C.x, pos.z - RING_C.z).length()
	if d >= 34.0 and d <= 46.0:
		return &"asphalt" if pos.x < 0.0 else &"gravel"
	return &"dirt"
