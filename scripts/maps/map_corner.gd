extends "res://scripts/maps/map_base.gd"

var center: TrackGeometry
var half_w: float = 6.0
var road_vis: MeshInstance3D


func _ready() -> void:
	map_id = "map_corner"
	display_name = "弯道测试场"
	add_to_group("test_map")
	_make_look("day")
	center = TrackGeometry.corner_centerline(1.5)
	var grass := MapMesh.solid(Color(0.18, 0.28, 0.16), 0.95)
	var asphalt := MapMesh.solid(Color(0.16, 0.16, 0.18), 0.88)
	var white := MapMesh.solid(Color(0.90, 0.90, 0.88), 0.5)
	_infinite_ground("grass_col")
	_collision_box(Vector3(8000, 0.2, 8000), Vector3(110, -0.1, -80), "grass_pad")
	_visual_box(Vector3(4000, 0.002, 4000), Vector3(110, 0.001, -80), grass, "grass")
	var road := MapMesh.road_along(center, half_w, 0.015)
	road_vis = MapMesh.make_visual(road, asphalt)
	road_vis.name = "asphalt_road"
	add_child(road_vis)
	var edge_l := MapMesh.make_visual(MapMesh.strip_along(center, half_w - 0.08, 0.15, 0.018), white)
	edge_l.name = "edge_l"
	add_child(edge_l)
	var edge_r := MapMesh.make_visual(MapMesh.strip_along(center, -(half_w - 0.08), 0.15, 0.018), white)
	edge_r.name = "edge_r"
	add_child(edge_r)
	_chequer(white)
	var s0: Dictionary = TrackGeometry.sample_at(center, 8.0)
	var p: Vector3 = s0["pos"]
	p.y = 0.33
	spawn_xform = Transform3D(Basis.looking_at(s0["fwd"], Vector3.UP), p)
	var s := 0.0
	var ci := 0
	while s < center.length:
		var smp: Dictionary = TrackGeometry.sample_at(center, s)
		var pos: Vector3 = smp["pos"]
		var rt: Vector3 = smp["right"]
		_prop("res://assets/models/props/cone.glb", pos + rt * (half_w + 1.2))
		_prop("res://assets/models/props/cone.glb", pos - rt * (half_w + 1.2))
		ci += 1
		s += center.length / 12.0
	_hairpin_refs()
	_hills(grass)


func _chequer(white: Material) -> void:
	var black := MapMesh.solid(Color(0.08, 0.08, 0.08), 0.6)
	var smp: Dictionary = TrackGeometry.sample_at(center, 0.0)
	var pos: Vector3 = smp["pos"]
	var rt: Vector3 = smp["right"]
	var fwd: Vector3 = smp["fwd"]
	for i in range(-6, 6):
		var m: Material = white if (i & 1) == 0 else black
		var c: Vector3 = pos + rt * (float(i) + 0.5) + fwd * 0.4
		c.y = 0.02
		_visual_box(Vector3(1.0, 0.01, 0.8), c, m, "sf_%d" % i)


func _hairpin_refs() -> void:
	var prev_r := 1.0e6
	var s := 4.0
	var skip_until := -1.0
	while s < center.length:
		var r := _radius_at(s)
		if r <= 40.0 and prev_r > 40.0 and s >= skip_until:
			for back in [50.0, 30.0, 10.0]:
				var smp: Dictionary = TrackGeometry.sample_at(center, s - back)
				var pos: Vector3 = smp["pos"] - smp["right"] * (half_w + 1.2)
				_prop("res://assets/models/props/cone.glb", pos)
			skip_until = s + 80.0
		prev_r = r
		s += 8.0


func _radius_at(s: float) -> float:
	var p0: Vector3 = TrackGeometry.sample_at(center, s - 3.0)["pos"]
	var p1: Vector3 = TrackGeometry.sample_at(center, s)["pos"]
	var p2: Vector3 = TrackGeometry.sample_at(center, s + 3.0)["pos"]
	var a := p0.distance_to(p1)
	var b := p1.distance_to(p2)
	var c := p0.distance_to(p2)
	var area := 0.5 * (p1 - p0).cross(p2 - p0).length()
	if area < 1e-4:
		return 1.0e6
	return a * b * c / (4.0 * area)


func _hills(mat: Material) -> void:
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		var r := 420.0 + float(i % 3) * 30.0
		var p := Vector3(110.0 + cos(a) * r, 8.0 + float(i % 4) * 3.0, -80.0 + sin(a) * r * 0.85)
		_visual_box(Vector3(70, 18, 50), p, mat, "hill_%d" % i)


func get_surface_at(pos: Vector3) -> StringName:
	if center == null:
		return &"dirt"
	var s := center.closest_s(pos)
	var on: Dictionary = TrackGeometry.sample_at(center, s)
	var p: Vector3 = on["pos"]
	if Vector2(pos.x - p.x, pos.z - p.z).length() <= half_w + 0.4:
		return &"asphalt"
	return &"dirt"


func progress_of(pos: Vector3, hint: float = -1.0) -> float:
	if center == null:
		return 0.0
	return center.closest_s(pos, hint, 28.0 if hint >= 0.0 else -1.0)
