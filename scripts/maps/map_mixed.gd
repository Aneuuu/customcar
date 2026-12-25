extends "res://scripts/maps/map_base.gd"

func _ready() -> void:
	map_id = "map_mixed"
	display_name = "混合路面场"
	add_to_group("test_map")
	_make_env(Color(0.42, 0.4, 0.36), 1.1, Vector3(-40, 20, 10), Color(0.5, 0.48, 0.42))
	var dirt_m := MapMesh.solid(Color(0.36, 0.28, 0.18), 0.95)
	var asp := MapMesh.solid(Color(0.17, 0.17, 0.19), 0.88)
	var grav := MapMesh.solid(Color(0.45, 0.42, 0.36), 0.92)
	_static_box(Vector3(120, 0.18, 700), Vector3(10, -0.12, -280), dirt_m, "dirt_base")
	_static_box(Vector3(10, 0.22, 400), Vector3(-7, -0.08, -200), asp, "asp_strip")
	_static_box(Vector3(10, 0.22, 400), Vector3(7, -0.08, -200), grav, "grav_strip")
	# circle ring around (0, -520), r=40, width 12 -> r 34 to 46
	_build_ring(Vector3(0, 0, -520), 40.0, 6.0, 48)
	var bump := MapMesh.grid_plane(30.0, 40.0, -120.0, 0.0, 0.25, func(x, z): return 0.04 * sin(TAU * z / 8.0), 0.0)
	var bump_body := MapMesh.make_body(bump, dirt_m)
	bump_body.name = "bumps"
	add_child(bump_body)
	spawn_xform = Transform3D(Basis.IDENTITY, Vector3(-7, 0.33, 6))


func zone_spawn(id: int) -> Transform3D:
	match id:
		1:
			return Transform3D(Basis.IDENTITY, Vector3(-7, 0.33, 6))
		2:
			return Transform3D(Basis.IDENTITY, Vector3(0, 0.33, -468))
		3:
			return Transform3D(Basis.IDENTITY, Vector3(35, 0.33, 6))
		_:
			return spawn_xform


func get_surface_at(pos: Vector3) -> StringName:
	# asphalt strip x in [-12,-2], z 0..-400
	if pos.x >= -12.0 and pos.x <= -2.0 and pos.z <= 8.0 and pos.z >= -400.0:
		return &"asphalt"
	if pos.x >= 2.0 and pos.x <= 12.0 and pos.z <= 8.0 and pos.z >= -400.0:
		return &"gravel"
	var d := Vector2(pos.x, pos.z + 520.0).length()
	if d >= 34.0 and d <= 46.0:
		return &"asphalt" if pos.x < 0.0 else &"gravel"
	return &"dirt"


func _build_ring(center: Vector3, radius: float, half_w: float, segs: int) -> void:
	var asp := MapMesh.solid(Color(0.17, 0.17, 0.19), 0.88)
	var grav := MapMesh.solid(Color(0.45, 0.42, 0.36), 0.92)
	for i in segs:
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var mid := (a0 + a1) * 0.5
		var p := Vector3(center.x + cos(mid) * radius, 0.02, center.z + sin(mid) * radius)
		var chord := (a1 - a0) * radius
		var body := _static_box(Vector3(half_w * 2.0, 0.16, chord + 0.4), p, asp if p.x < 0.0 else grav, "ring_%d" % i)
		body.look_at(Vector3(center.x, 0.02, center.z), Vector3.UP)
