extends Node

## Short physics probe: rest loads and 0–60 mph on the stock RWD car.


func _ready() -> void:
	InputSetup.ensure()
	var world := Node3D.new()
	add_child(world)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 8000)
	col.shape = box
	col.position = Vector3(0, -0.5, -2000)
	ground.add_child(col)
	world.add_child(ground)
	for pid in ["pf_rwd_coupe", "pf_awd_hatch", "pf_fwd_hatch"]:
		await _probe_car(world, pid)
	get_tree().quit(0)


func _probe_car(world: Node3D, pid: String) -> void:
	var spec := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build(pid))
	print("PROBE %s mass=%.1f curb=%.1f r=%.3f vlim=%.1fkm/h inertia=%s" % [
		pid, spec.mass_kg, spec.curb_mass_kg, spec.wheel_radius, spec.speed_limit_ms * 3.6, spec.inertia
	])
	var veh := VehicleController.new()
	veh.configure(spec)
	veh.forced_surface = &"asphalt"
	world.add_child(veh)
	veh.reset_at(Transform3D(Basis.IDENTITY, Vector3(0, spec.wheel_radius + 0.03, 0)))
	var t := 0.0
	while t < 3.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	print("PROBE %s rest Fz=%.1f mg=%.1f v=%.4f" % [pid, veh.fz_sum(), spec.mass_kg * spec.gravity, veh.linear_velocity.length()])
	t = 0.0
	var got := -1.0
	var mph60 := 60.0 * 1609.344 / 3600.0
	while t < 15.0:
		var fwd := -veh.global_transform.basis.z
		var steer := clampf(-fwd.x * 2.4 - veh.angular_velocity.y * 0.65, -0.22, 0.22)
		veh.set_test_input(1.0, 0.0, steer)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if veh.speed_ms >= mph60:
			got = t
			break
	print("PROBE %s 0-60 t=%.3f v=%.2f yaw=%.2fdeg" % [pid, got, veh.speed_ms, rad_to_deg(veh.global_rotation.y)])
	veh.queue_free()
	await get_tree().physics_frame
