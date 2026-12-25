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


func _make_look(kind: String) -> void:
	var sky_top := Color(0.22, 0.43, 0.75)
	var sky_h := Color(0.72, 0.82, 0.90)
	var gnd_h := Color(0.60, 0.68, 0.66)
	var gnd_b := Color(0.25, 0.30, 0.22)
	var sun_c := Color(1.0, 0.97, 0.90)
	var sun_e := 0.75
	var sun_rot := Vector3(-48.0, 35.0, 0.0)
	var amb_c := Color(0.78, 0.84, 0.92)
	var amb_e := 0.38
	var fog_c := Color(0.72, 0.81, 0.88)
	var fog_d := 0.0005
	match kind:
		"dusk":
			sky_top = Color(0.16, 0.22, 0.42)
			sky_h = Color(0.93, 0.56, 0.33)
			gnd_h = Color(0.55, 0.40, 0.32)
			gnd_b = Color(0.20, 0.17, 0.15)
			sun_c = Color(1.0, 0.72, 0.48)
			sun_e = 1.1
			sun_rot = Vector3(-14.0, -55.0, 0.0)
			amb_c = Color(0.74, 0.68, 0.72)
			amb_e = 0.60
			fog_c = Color(0.80, 0.54, 0.40)
			fog_d = 0.00035
		"day":
			pass
		"quarry":
			sky_top = Color(0.42, 0.33, 0.18)
			sky_h = Color(0.94, 0.90, 0.82)
			gnd_h = Color(0.62, 0.58, 0.52)
			gnd_b = Color(0.30, 0.27, 0.23)
			sun_c = Color(1.0, 0.96, 0.90)
			sun_e = 0.45
			sun_rot = Vector3(-62.0, -20.0, 0.0)
			amb_c = Color(0.82, 0.83, 0.86)
			amb_e = 0.55
			fog_c = Color(0.76, 0.74, 0.70)
			fog_d = 0.0012
		_:
			var _never: String = kind
			push_warning("unknown look")
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_h
	sky_mat.ground_horizon_color = gnd_h
	sky_mat.ground_bottom_color = gnd_b
	sky_mat.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = amb_c
	e.ambient_light_energy = amb_e
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true
	e.fog_light_color = fog_c
	e.fog_density = fog_d
	e.fog_sky_affect = 0.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = sun_c
	sun.light_energy = sun_e
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 2.5
	sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = sun_rot
	add_child(sun)


func _label3d(text: String, pos: Vector3, yaw: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.modulate = Color(0.95, 0.95, 0.92)
	l.outline_modulate = Color(0.05, 0.05, 0.05)
	l.outline_size = 4
	l.position = pos
	l.rotation.y = yaw
	l.pixel_size = 0.012
	add_child(l)
	return l


func _emit_mat(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := MapMesh.solid(color, 0.4)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _infinite_ground(name: String = "ground") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shp := WorldBoundaryShape3D.new()
	shp.plane = Plane(Vector3.UP, 0.0)
	col.shape = shp
	body.add_child(col)
	add_child(body)
	return body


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
