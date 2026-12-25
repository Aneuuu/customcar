extends "res://scripts/maps/map_base.gd"

var zone1_on_gravel: bool = false
const RING_C := Vector3(0, 0, -520)


func _ready() -> void:
	map_id = "map_mixed"
	display_name = "混合路面场"
	add_to_group("test_map")
	_make_env(Color(0.42, 0.4, 0.36), 1.1, Vector3(-40, 20, 10), Color(0.5, 0.48, 0.42))
	var dirt_m := MapMesh.solid(Color(0.36, 0.28, 0.18), 0.95)
	var asp := MapMesh.solid(Color(0.17, 0.17, 0.19), 0.88)
	var grav := MapMesh.solid(Color(0.45, 0.42, 0.36), 0.92)
	# Four collision slabs, top y = 0, with a hole at the bump strip.
	_static_box(Vector3(110, 0.2, 740), Vector3(-25, -0.1, -250), dirt_m, "dirt_w")
	_static_box(Vector3(50, 0.2, 740), Vector3(65, -0.1, -250), dirt_m, "dirt_e")
	_static_box(Vector3(10, 0.2, 120), Vector3(35, -0.1, 60), dirt_m, "dirt_n")
	_static_box(Vector3(10, 0.2, 500), Vector3(35, -0.1, -370), dirt_m, "dirt_s")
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
