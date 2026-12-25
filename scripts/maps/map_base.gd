extends Node3D

@export var map_id: String = ""
var display_name: String = ""
var spawn_xform: Transform3D = Transform3D.IDENTITY


func get_surface_at(_pos: Vector3) -> StringName:
	return &"asphalt"


func spawn_transform() -> Transform3D:
	return spawn_xform


func zone_spawn(_id: int) -> Transform3D:
	return spawn_xform


func env_look() -> String:
	return ""


func _make_env(energy: Color, sun_energy: float, sun_rot: Vector3, ambient: Color) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = energy
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.rotation_degrees = sun_rot
	add_child(sun)


func _collision_box(size: Vector3, pos: Vector3, name: String = "col") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = size
	col.shape = shp
	body.add_child(col)
	add_child(body)
	return body


func _visual_box(size: Vector3, pos: Vector3, mat: Material, name: String = "vis") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.position = pos
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	add_child(mi)
	return mi


func _static_box(size: Vector3, pos: Vector3, mat: Material, name: String = "box") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.position = pos
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = size
	col.shape = shp
	body.add_child(col)
	add_child(body)
	return body


func _prop(path: String, pos: Vector3, yaw: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	return n
