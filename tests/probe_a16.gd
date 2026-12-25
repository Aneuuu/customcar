extends Node

func _ready() -> void:
	InputSetup.ensure()
	var world := Node3D.new()
	add_child(world)
	var corner: Node = preload("res://scenes/maps/map_corner.tscn").instantiate()
	world.add_child(corner)
	await get_tree().process_frame
	var stock := await _lap(PartDatabase.stock_build("pf_rwd_coupe"), corner, world)
	var full_b := {
		"platform": "pf_rwd_coupe",
		"engine": "en_t16",
		"tires": "ti_semislick",
		"suspension": "su_track",
		"body": "bo_aero",
	}
	var full := await _lap(full_b, corner, world)
	print("PROBE_A16 stock=%.2f full=%.2f ok=%s" % [stock, full, str(stock > 0.0 and full > 0.0 and full <= stock * 0.95)])
	get_tree().quit(0 if stock > 0.0 and full > 0.0 and full <= stock * 0.95 else 1)


func _lap(build: Dictionary, corner: Node, world: Node) -> float:
	var spec := VehicleSpec.from_build(PartDatabase, build)
	var veh := VehicleController.new()
	veh.configure(spec)
	veh.assists = true
	world.add_child(veh)
	var s0: Dictionary = TrackGeometry.sample_at(corner.center, 25.0)
	var p: Vector3 = s0["pos"]
	p.y = spec.wheel_radius + 0.03
	var xf := Transform3D(Basis.looking_at(s0["fwd"], Vector3.UP), p)
	veh.reset_at(xf)
	var ap := Autopilot.new()
	ap.enabled = true
	ap.center = corner.center
	ap.reset_at(veh.global_position)
	var sess := TestSession.new()
	add_child(sess)
	sess.setup("map_corner", veh, corner, build, build)
	sess.lap_state = 1
	sess.lap_t0 = 0.0
	sess.run_valid = true
	var t := 0.0
	var next_log := 10.0
	var best := -1.0
	while t < 130.0:
		ap.drive(veh, spec)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t >= next_log:
			print("A16 t=%.0f v=%.1f pos=%s s=%.0f cte=%.2f hd=%.2f vmax=%.1f lap=%s best=%.1f y=%.2f" % [
				t, veh.speed_kmh(), veh.global_position, ap.s, ap.last_cte, ap.last_heading, ap.last_v_max,
				sess.lap_state, sess.best_lap, veh.global_position.y
			])
			next_log += 10.0
		if sess.best_lap > 0.0:
			best = sess.best_lap
			break
	veh.queue_free()
	sess.queue_free()
	await get_tree().physics_frame
	return best
