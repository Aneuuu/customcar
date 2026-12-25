extends Node

## Real input actions must turn the car the way the key says, and 60/120 Hz must really differ.


func _ready() -> void:
	InputSetup.ensure()
	var world := Node3D.new()
	add_child(world)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000, 0.2, 2000)
	col.shape = box
	col.position.y = -0.1
	body.add_child(col)
	world.add_child(body)
	var ok := true
	for action in ["steer_right", "steer_left"]:
		var spec := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build("pf_rwd_coupe"))
		var veh := VehicleController.new()
		veh.configure(spec)
		world.add_child(veh)
		veh.reset_at(Transform3D(Basis.IDENTITY, Vector3(0, spec.wheel_radius + 0.03, 0)))
		Input.action_press("throttle", 0.5)
		await _ticks(240)
		Input.action_press(action)
		await _ticks(180)
		var x := veh.global_position.x
		var good := x > 0.5 if action == "steer_right" else x < -0.5
		ok = ok and good
		print("PROBE_STEER %s x=%.2f ok=%s" % [action, x, good])
		Input.action_release(action)
		Input.action_release("throttle")
		veh.queue_free()
		await get_tree().physics_frame
	for hz in [60, 120]:
		Engine.physics_ticks_per_second = hz
		await _ticks(4)
		print("PROBE_DT hz=%d dt=%.5f" % [hz, get_physics_process_delta_time()])
	get_tree().quit(0 if ok else 1)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
