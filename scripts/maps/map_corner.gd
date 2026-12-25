extends "res://scripts/maps/map_base.gd"

var center: TrackGeometry
var half_w: float = 6.0


func _ready() -> void:
	map_id = "map_corner"
	display_name = "弯道测试场"
	add_to_group("test_map")
	_make_env(Color(0.45, 0.62, 0.82), 1.6, Vector3(-50, 30, 0), Color(0.55, 0.65, 0.75))
	center = TrackGeometry.corner_centerline(1.5)
	var grass := MapMesh.solid(Color(0.28, 0.42, 0.22), 0.95)
	var asphalt := MapMesh.solid(Color(0.16, 0.16, 0.18), 0.88)
	# One flat collider; the ribbon is visual only so rays do not fight two heights.
	_static_box(Vector3(900, 0.2, 1100), Vector3(110, -0.1, -80), grass, "grass")
	var road := MapMesh.road_along(center, half_w, 0.02)
	var vis := MapMesh.make_visual(road, asphalt)
	vis.name = "asphalt_road"
	add_child(vis)
	var s0: Dictionary = TrackGeometry.sample_at(center, 8.0)
	var p: Vector3 = s0["pos"]
	p.y = 0.33
	spawn_xform = Transform3D(Basis.looking_at(s0["fwd"], Vector3.UP), p)
	for i in range(0, 12):
		var s: Dictionary = TrackGeometry.sample_at(center, float(i) * center.length / 12.0)
		var pos: Vector3 = s["pos"] + s["right"] * (half_w + 1.2)
		_prop("res://assets/models/props/cone.glb", pos)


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
