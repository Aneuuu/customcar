extends Node3D

signal request_garage
signal request_maps

var map_id: String = "map_straight"
var map_node: Node3D
var vehicle: VehicleController
var assembly: CarAssembly
var cam: DrivingCamera
var session: TestSession
var hud
var paused: bool = false
var result_ui
var spec: VehicleSpec
var using_a: bool = true
var mixed_zone: int = 1


func start(p_map: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure()
	map_id = p_map
	using_a = true
	_load_map()
	_spawn_vehicle(BuildState.current_spec())
	session = TestSession.new()
	add_child(session)
	session.setup(map_id, vehicle, map_node, BuildState.current, BuildState.compare)
	_make_hud()
	if BuildState.camera_mode == "driver":
		cam.set_mode(DrivingCamera.MODE_HOOD)


func _load_map() -> void:
	var packed := load("res://scenes/maps/%s.tscn" % map_id)
	map_node = packed.instantiate()
	add_child(map_node)


func _spawn_vehicle(p_spec: VehicleSpec) -> void:
	spec = p_spec
	if vehicle and is_instance_valid(vehicle):
		vehicle.queue_free()
	if cam and is_instance_valid(cam):
		cam.queue_free()
	vehicle = VehicleController.new()
	vehicle.name = "Vehicle"
	vehicle.configure(spec)
	vehicle.assists = BuildState.assists
	assembly = CarAssembly.new()
	vehicle.add_child(assembly)
	assembly.setup(spec)
	add_child(vehicle)
	var xf := Transform3D.IDENTITY
	if map_node and map_node.has_method("spawn_transform"):
		xf = map_node.spawn_transform()
		if map_id == "map_mixed":
			xf = map_node.zone_spawn(mixed_zone)
	xf.origin.y = spec.wheel_radius + 0.02
	vehicle.reset_at(xf)
	cam = DrivingCamera.new()
	cam.vehicle = vehicle
	cam.assembly = assembly
	add_child(cam)
	cam.snap()


func _make_hud() -> void:
	hud = load("res://scripts/ui/hud.gd").new()
	add_child(hud)
	hud.bind(session, vehicle, spec, str(map_node.display_name) if map_node else map_id)
	result_ui = load("res://scripts/ui/result_panel.gd").new()
	result_ui.visible = false
	add_child(result_ui)
	result_ui.cont.connect(_unpause)
	result_ui.to_garage.connect(func(): request_garage.emit())
	result_ui.to_maps.connect(func(): request_maps.emit())


func _process(dt: float) -> void:
	if vehicle and assembly:
		assembly.sync_from_vehicle(vehicle, dt)
	if Input.is_action_just_pressed("toggle_telemetry") and hud:
		hud.telemetry_on = not hud.telemetry_on
	if Input.is_action_just_pressed("toggle_camera") and cam:
		cam.toggle()
	if Input.is_action_just_pressed("toggle_assists") and vehicle:
		vehicle.assists = not vehicle.assists
		BuildState.assists = vehicle.assists
	if Input.is_action_just_pressed("pause"):
		if paused:
			_unpause()
		else:
			_pause()
	if Input.is_action_just_pressed("reset_car"):
		_reset_car()
	if Input.is_action_just_pressed("swap_build"):
		_swap()
	if map_id == "map_mixed":
		if Input.is_action_just_pressed("zone_1"):
			if mixed_zone == 1 and map_node.has_method("toggle_zone1"):
				map_node.toggle_zone1()
			elif map_node.has_method("reset_zone1"):
				map_node.reset_zone1()
			mixed_zone = 1
			_reset_car()
		elif Input.is_action_just_pressed("zone_2"):
			mixed_zone = 2
			_reset_car()
		elif Input.is_action_just_pressed("zone_3"):
			mixed_zone = 3
			_reset_car()
	if session and session.flip_timer > 3.0:
		pass # hint via HUD invalid


func _reset_car() -> void:
	if vehicle == null or map_node == null:
		return
	var xf: Transform3D = map_node.spawn_transform()
	if map_id == "map_mixed":
		xf = map_node.zone_spawn(mixed_zone)
	xf.origin.y = spec.wheel_radius + 0.02
	vehicle.reset_at(xf)
	cam.snap()
	session.reset_run()
	vehicle.reset_physics_interpolation()


func _swap() -> void:
	using_a = not using_a
	var b: Dictionary = BuildState.compare if using_a == false else BuildState.current
	# session.using_a tracks which metrics bucket
	var sp := VehicleSpec.from_build(PartDatabase, b)
	_spawn_vehicle(sp)
	session.vehicle = vehicle
	session.using_a = using_a
	session.reset_run()
	hud.bind(session, vehicle, spec, str(map_node.display_name))
	cam.snap()


func _pause() -> void:
	paused = true
	get_tree().paused = true
	result_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	result_ui.visible = true
	result_ui.show_results(session)
	if session:
		BuildState.record_result(map_id, BuildState.current if using_a else BuildState.compare, session.current_metrics)


func _unpause() -> void:
	paused = false
	get_tree().paused = false
	result_ui.visible = false
