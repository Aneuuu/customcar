extends Node

var failed: int = 0
var passed: int = 0
var world: Node3D
var ground: StaticBody3D
var log_lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	InputSetup.ensure()
	BuildState.save_path = "user://accept_save.json"
	BuildState.reset_default()
	world = Node3D.new()
	add_child(world)
	_make_ground(&"asphalt")
	await get_tree().process_frame
	await _run_all()
	print("ACCEPTANCE passed=%d failed=%d" % [passed, failed])
	for line in log_lines:
		print(line)
	await get_tree().process_frame
	get_tree().quit(1 if failed > 0 else 0)


func _run_all() -> void:
	# `-- --only A16,A18` runs a subset; default is everything.
	var only := PackedStringArray()
	var args := OS.get_cmdline_user_args()
	var at := args.find("--only")
	if at >= 0 and at + 1 < args.size():
		only = args[at + 1].to_upper().split(",")
	for i in range(1, 21):
		if only.is_empty() or only.has("A%d" % i):
			await call("_a%d" % i)
	if only.is_empty() or only.has("STEER"):
		await _steer_keys()
	if only.is_empty() or only.has("MAP"):
		await _map_checks()


func _ok(id: String, ok: bool, detail: String) -> void:
	var tag := "PASS" if ok else "FAIL"
	if ok:
		passed += 1
	else:
		failed += 1
	log_lines.append("%s %s  %s" % [tag, id, detail])
	print("%s %s  %s" % [tag, id, detail])


func _a1() -> void:
	_ok("A1a", PartDatabase.valid, "errors=%s" % ",".join(PartDatabase.errors))
	var eng: Dictionary = PartDatabase.get_part("en_na24").duplicate(true)
	eng["spec"] = eng["spec"].duplicate(true)
	eng["spec"]["peak_power_kw"] = {"v": 170.0, "q": "official", "src": null}
	var errs: PackedStringArray = PartDatabase.validate_mutated("res://data/parts/engine/en_na24.json", eng)
	var hit := false
	for e in errs:
		if "peak_power_kw" in e and ("src" in e or "official" in e):
			hit = true
	_ok("A1b", hit, ",".join(errs))


func _a2() -> void:
	for pid in ["pf_fwd_hatch", "pf_rwd_coupe", "pf_awd_hatch"]:
		var b: Dictionary = PartDatabase.stock_build(pid)
		var s := VehicleSpec.from_build(PartDatabase, b)
		var want := JsonUtil.v(PartDatabase.get_part(pid).get("spec", {}), "mass_curb_kg")
		var share := JsonUtil.v(PartDatabase.get_part(pid).get("spec", {}), "front_axle_share")
		_ok("A2-%s-mass" % pid, absf(s.curb_mass_kg - want) <= 0.5, "curb=%.3f want=%.3f" % [s.curb_mass_kg, want])
		_ok("A2-%s-share" % pid, absf(s.curb_front_share - share) <= 0.005, "share=%.4f want=%.4f" % [s.curb_front_share, share])


func _a3() -> void:
	for pid in ["pf_fwd_hatch", "pf_rwd_coupe", "pf_awd_hatch"]:
		var veh := await _spawn_stock(pid)
		await _wait(3.0)
		var w := veh.fz_sum()
		var mg := veh.spec.mass_kg * veh.spec.gravity
		var spd := veh.linear_velocity.length()
		_ok("A3-%s" % pid, absf(w - mg) / mg <= 0.01 and spd < 0.01, "Fz=%.1f mg=%.1f v=%.4f" % [w, mg, spd])
		veh.queue_free()
		await get_tree().physics_frame


func _a4() -> void:
	var expect := {
		"pf_rwd_coupe": 6.17,
		"pf_awd_hatch": 4.89,
		"pf_fwd_hatch": 8.78,
	}
	var mph60 := 60.0 * 1609.344 / 3600.0
	for pid in expect:
		var t := await _time_to_speed(PartDatabase.stock_build(pid), mph60, 20.0, true)
		var want := float(expect[pid])
		_ok("A4-%s" % pid, t > 0.0 and absf(t - want) / want <= 0.05, "t=%.3f want=%.3f" % [t, want])


func _a5() -> void:
	var stock := PartDatabase.stock_build("pf_fwd_hatch")
	var turbo := stock.duplicate(true)
	turbo["engine"] = "en_t16"
	var t0 := await _time_to_speed(stock, 100.0 / 3.6, 25.0, true)
	var t1 := await _time_to_speed(turbo, 100.0 / 3.6, 25.0, true)
	var ok := t0 > 0.0 and t1 > 0.0 and t1 <= t0 * 0.80
	_ok("A5", ok, "stock=%.3f turbo=%.3f" % [t0, t1])


func _a6() -> void:
	var d_as := await _brake_100( _build("pf_rwd_coupe", "en_na24", "ti_allseason", "su_stock", "bo_stock"))
	var d_su := await _brake_100( _build("pf_rwd_coupe", "en_na24", "ti_summer", "su_stock", "bo_stock"))
	var d_ss := await _brake_100( _build("pf_rwd_coupe", "en_na24", "ti_semislick", "su_stock", "bo_stock"))
	var ok := d_as > d_su and d_su > d_ss and (d_as - d_ss) / d_as >= 0.15
	_ok("A6", ok, "as=%.1f su=%.1f ss=%.1f" % [d_as, d_su, d_ss])


func _a7() -> void:
	var r_stock := await _roll_at_lat(_build("pf_rwd_coupe", "en_na24", "ti_summer", "su_stock", "bo_stock"), 0.4)
	var r_track := await _roll_at_lat(_build("pf_rwd_coupe", "en_na24", "ti_summer", "su_track", "bo_stock"), 0.4)
	var ok := r_stock > 0.0 and r_track <= r_stock * 0.60
	_ok("A7", ok, "stock=%.2fdeg track=%.2fdeg" % [r_stock, r_track])


func _a8() -> void:
	var stock := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build("pf_rwd_coupe"))
	var light_b := PartDatabase.stock_build("pf_rwd_coupe")
	light_b["body"] = "bo_light"
	var light := VehicleSpec.from_build(PartDatabase, light_b)
	_ok("A8-mass", absf(stock.curb_mass_kg - light.curb_mass_kg - 36.0) < 0.6, "d=%.2f" % (stock.curb_mass_kg - light.curb_mass_kg))
	var aero_b := PartDatabase.stock_build("pf_rwd_coupe")
	aero_b["body"] = "bo_aero"
	var aero := VehicleSpec.from_build(PartDatabase, aero_b)
	var v := 160.0 / 3.6
	var fd := aero.downforce_n_at(v)
	_ok("A8-aero", absf(fd - 992.0) / 992.0 <= 0.05, "F=%.1f" % fd)


func _a9() -> void:
	for pid in ["pf_fwd_hatch", "pf_rwd_coupe", "pf_awd_hatch"]:
		var b: Dictionary = PartDatabase.stock_build(pid)
		var asp := await _brake_100(b, &"asphalt")
		var grav := await _brake_100(b, &"gravel")
		_ok("A9-%s" % pid, grav >= asp * 1.40, "asp=%.1f grav=%.1f" % [asp, grav])


func _a10() -> void:
	var alls := await _brake_100(_build("pf_rwd_coupe", "en_na24", "ti_allseason", "su_stock", "bo_stock"), &"gravel")
	var ss := await _brake_100(_build("pf_rwd_coupe", "en_na24", "ti_semislick", "su_stock", "bo_stock"), &"gravel")
	_ok("A10", ss > alls, "allseason=%.1f semislick=%.1f" % [alls, ss])


func _a11() -> void:
	var vr := await _vmax(PartDatabase.stock_build("pf_rwd_coupe"), 55.0)
	var va := await _vmax(PartDatabase.stock_build("pf_awd_hatch"), 55.0)
	_ok("A11-rwd", absf(vr - 225.0) <= 2.0, "vmax=%.1f" % vr)
	_ok("A11-awd", absf(va - 230.0) <= 2.0, "vmax=%.1f" % va)


func _a12() -> void:
	var b: Dictionary = PartDatabase.stock_build("pf_rwd_coupe")
	var d_on := await _brake_100(b, &"asphalt", true)
	var pack := await _brake_100_detail(b, &"asphalt", false)
	var d_off: float = pack[0]
	var locked: bool = pack[1]
	_ok("A12", d_on > 0.0 and d_off > d_on and locked, "on=%.1f off=%.1f locked=%s" % [d_on, d_off, locked])


func _a13() -> void:
	var veh := await _spawn_stock("pf_rwd_coupe")
	await _wait(1.2)
	veh.set_test_input(0.6, 0.0, 0.0, false, true)
	await _wait(2.0)
	var back := veh.linear_velocity.dot(-veh.global_transform.basis.z)
	var reversed := back < -0.8
	veh.set_test_input(0.0, 0.0, 0.0, true, false)
	veh.test_handbrake = true
	veh.set_test_input(0.0, 0.0, 0.0, true, false)
	await _wait(0.4)
	var rear_lock := veh.omega[2] * veh.omega[3] >= 0.0 and absf(veh.omega[2]) < absf(veh.omega[0]) + 20.0
	# handbrake only rear: front omega should be higher in magnitude when rolling? at rest all ~0.
	# Give it a push then handbrake
	veh.queue_free()
	veh = await _spawn_stock("pf_rwd_coupe")
	await _wait(0.8)
	veh.set_test_input(1.0, 0.0, 0.0)
	await _wait(1.5)
	veh.set_test_input(0.0, 0.0, 0.0, true)
	await _wait(0.35)
	var rear_slower := absf(veh.omega[2]) + absf(veh.omega[3]) < absf(veh.omega[0]) + absf(veh.omega[1])
	_ok("A13", reversed and rear_slower, "back_speed=%.2f rear_slower=%s" % [back, rear_slower])
	veh.queue_free()
	await get_tree().physics_frame


func _a14() -> void:
	var nan_ok := true
	for pid in ["pf_fwd_hatch", "pf_rwd_coupe", "pf_awd_hatch"]:
		for surf in [&"asphalt", &"gravel", &"dirt"]:
			var t := await _time_to_speed(PartDatabase.stock_build(pid), 20.0, 8.0, true, surf)
			if is_nan(t):
				nan_ok = false
	Engine.physics_ticks_per_second = 60
	var t60 := await _time_to_speed(PartDatabase.stock_build("pf_rwd_coupe"), 100.0 / 3.6, 20.0, true)
	Engine.physics_ticks_per_second = 120
	var t120 := await _time_to_speed(PartDatabase.stock_build("pf_rwd_coupe"), 100.0 / 3.6, 20.0, true)
	var diff := absf(t60 - t120) / maxf(t120, 0.01)
	_ok("A14", nan_ok and diff <= 0.03, "nan_ok=%s dt60=%.3f dt120=%.3f rel=%.3f" % [nan_ok, t60, t120, diff])


func _a15() -> void:
	var g := TrackGeometry.corner_centerline(1.0)
	_ok("A15", g.closed_error < 0.1 and absf(g.length - 1508.0) <= 2.0, "err=%.4f L=%.3f" % [g.closed_error, g.length])


func _a16() -> void:
	var corner := preload("res://scenes/maps/map_corner.tscn").instantiate()
	world.add_child(corner)
	await get_tree().process_frame
	var stock_t := await _lap_time(PartDatabase.stock_build("pf_rwd_coupe"), corner, 130.0)
	var full_b := _build("pf_rwd_coupe", "en_t16", "ti_semislick", "su_track", "bo_aero")
	var full_t := await _lap_time(full_b, corner, 130.0)
	var ok := stock_t > 0.0 and full_t > 0.0 and full_t <= stock_t * 0.95
	_ok("A16", ok, "stock=%.2f full=%.2f" % [stock_t, full_t])
	corner.queue_free()
	await get_tree().physics_frame


func _a17() -> void:
	var r40s := await _bump_rms(_build("pf_rwd_coupe", "en_na24", "ti_summer", "su_stock", "bo_stock"), 40.0)
	var r40t := await _bump_rms(_build("pf_rwd_coupe", "en_na24", "ti_summer", "su_track", "bo_stock"), 40.0)
	var r74s := await _bump_rms(_build("pf_rwd_coupe", "en_na24", "ti_summer", "su_stock", "bo_stock"), 74.0)
	var r74t := await _bump_rms(_build("pf_rwd_coupe", "en_na24", "ti_summer", "su_track", "bo_stock"), 74.0)
	var ok40 := r40t <= r40s * 0.75
	var ok74 := r74t >= r74s * 1.50
	_ok("A17", ok40 and ok74, "40 stock=%.2f track=%.2f | 74 stock=%.2f track=%.2f" % [r40s, r40t, r74s, r74t])


func _a18() -> void:
	var n := 0
	var miss := []
	var paths := [
		"res://assets/models/platform/pf_fwd_hatch.glb",
		"res://assets/models/platform/pf_rwd_coupe.glb",
		"res://assets/models/platform/pf_awd_hatch.glb",
		"res://assets/models/shell/sh_fwd_hatch.glb",
		"res://assets/models/shell/sh_rwd_coupe.glb",
		"res://assets/models/shell/sh_awd_hatch.glb",
		"res://assets/models/engine/en_na20.glb",
		"res://assets/models/engine/en_na24.glb",
		"res://assets/models/engine/en_t16.glb",
		"res://assets/models/tires/ti_allseason_w235.glb",
		"res://assets/models/tires/ti_allseason_w215.glb",
		"res://assets/models/tires/ti_summer_w235.glb",
		"res://assets/models/tires/ti_summer_w215.glb",
		"res://assets/models/tires/ti_semislick_w235.glb",
		"res://assets/models/rims/rim_18.glb",
		"res://assets/models/suspension/su_stock.glb",
		"res://assets/models/suspension/su_street.glb",
		"res://assets/models/suspension/su_track.glb",
		"res://assets/models/body/bo_light_panel.glb",
		"res://assets/models/aero/aero_splitter.glb",
		"res://assets/models/aero/aero_wing.glb",
		"res://assets/models/steering/steering_plain.glb",
		"res://assets/models/props/garage_room.glb",
		"res://assets/models/props/cone.glb",
		"res://assets/models/props/barrier.glb",
		"res://assets/models/props/distance_board.glb",
	]
	var wheels := 0
	for p in paths:
		if ResourceLoader.exists(p):
			n += 1
			var sc: PackedScene = load(p)
			if sc:
				var inst := sc.instantiate()
				if inst:
					wheels += _count_type(inst, "VehicleWheel3D")
					inst.queue_free()
		else:
			miss.append(p)
	_ok("A18-count", n == 26, "n=%d miss=%s" % [n, ",".join(miss)])
	_ok("A18-nowheel", wheels == 0, "VehicleWheel3D=%d" % wheels)
	for pid in ["pf_fwd_hatch", "pf_rwd_coupe", "pf_awd_hatch"]:
		_a18_platform(pid)
	var over := []
	for p in paths:
		var cap := 3000
		if "/shell/" in p:
			cap = 8000
		elif "/engine/" in p:
			cap = 5000
		elif "/tires/" in p:
			cap = 2500
		var tris := _tri_count(p)
		if tris <= 0 or tris > cap:
			over.append("%s=%d" % [p.get_file(), tris])
	_ok("A18-tris", over.is_empty(), "over=%s" % ",".join(over))


func _a18_platform(pid: String) -> void:
	var spec := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build(pid))
	_ok("A18-mounts-%s" % pid, _mount_err(spec.platform_model, pid), "hub XZ <= 5 mm")
	var shell: Node3D = (load(spec.shell_model) as PackedScene).instantiate()
	world.add_child(shell)
	var box := AABB()
	var first := true
	for m in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var bb := mi.global_transform * mi.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	shell.queue_free()
	# Shell origin is hub height, so overall height adds the wheel radius.
	var w := box.size.x / spec.width_m - 1.0
	var h := (box.end.y + spec.wheel_radius) / spec.height_m - 1.0
	var l := box.size.z / spec.length_m - 1.0
	var ok := maxf(absf(w), maxf(absf(h), absf(l))) <= 0.02
	_ok("A18-size-%s" % pid, ok, "W=%+.1f%% H=%+.1f%% L=%+.1f%%" % [w * 100.0, h * 100.0, l * 100.0])


func _tri_count(path: String) -> int:
	var inst: Node = (load(path) as PackedScene).instantiate()
	var total := 0
	var nodes := inst.find_children("*", "MeshInstance3D", true, false)
	for m in nodes:
		total += (m as MeshInstance3D).mesh.get_faces().size() / 3
	inst.free()
	return total


## Real input actions: right key must move the car to its right (+X when facing -Z).
func _steer_keys() -> void:
	for action in ["steer_right", "steer_left"]:
		var veh := _spawn(PartDatabase.stock_build("pf_rwd_coupe"), &"asphalt")
		veh.test_mode = false
		var x0 := veh.global_position.x
		Input.action_press("throttle", 0.5)
		await _wait(2.0)
		Input.action_press(action)
		await _wait(1.5)
		var dx := veh.global_position.x - x0
		Input.action_release(action)
		Input.action_release("throttle")
		_ok("STEER-%s" % action, dx > 0.5 if action == "steer_right" else dx < -0.5, "dx=%.2f" % dx)
		veh.queue_free()
		await get_tree().physics_frame


func _a19() -> void:
	BuildState.current = _build("pf_awd_hatch", "en_t16", "ti_semislick", "su_street", "bo_light")
	BuildState.compare = PartDatabase.stock_build("pf_awd_hatch")
	BuildState.save()
	var path := BuildState.save_path
	BuildState.current = {}
	BuildState.load_save()
	var ok := str(BuildState.current.get("engine", "")) == "en_t16" and str(BuildState.compare.get("platform", "")) == "pf_awd_hatch"
	_ok("A19-roundtrip", ok, str(BuildState.current))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	BuildState.load_save()
	_ok("A19-repair", str(BuildState.current.get("platform", "")) == "pf_rwd_coupe", str(BuildState.current))


func _a20() -> void:
	var args := OS.get_cmdline_user_args()
	var denylist := ""
	for i in args.size():
		if args[i] == "--denylist" and i + 1 < args.size():
			denylist = args[i + 1]
	if denylist.is_empty():
		log_lines.append("SKIP A20  no --denylist, not verified")
		print("SKIP A20  no --denylist, not verified")
		return
	var out := []
	var script := ProjectSettings.globalize_path("res://art_src/blender/scripts/scan_glb.py")
	var code := OS.execute("python3", [script, "--denylist", denylist], out, true)
	_ok("A20", code == 0, str(out[0]).strip_edges().right(200) if out.size() > 0 else "scan did not run")


func _mount_err(path: String, pid: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var inst: Node = (load(path) as PackedScene).instantiate()
	world.add_child(inst)
	var spec := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build(pid))
	var names := ["mount_hub_fl", "mount_hub_fr", "mount_hub_rl", "mount_hub_rr"]
	var ok := true
	for i in 4:
		var n := inst.find_child(names[i], true, false)
		if n == null:
			ok = false
			break
		var p: Vector3 = (n as Node3D).global_position
		# imported platform at origin; compare XZ to hub_local (Godot)
		var want: Vector3 = spec.hub_local[i]
		if Vector2(p.x - want.x, p.z - want.z).length() > 0.005:
			ok = false
	inst.queue_free()
	return ok


func _count_type(n: Node, type_name: String) -> int:
	var c := 1 if n.get_class() == type_name else 0
	for ch in n.get_children():
		c += _count_type(ch, type_name)
	return c


func _build(p: String, e: String, t: String, s: String, b: String) -> Dictionary:
	return {"platform": p, "engine": e, "tires": t, "suspension": s, "body": b}


func _make_ground(surf: StringName) -> void:
	if ground and is_instance_valid(ground):
		ground.queue_free()
	ground = StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 1, 20000)
	col.shape = box
	col.position = Vector3(0, -0.5, -5000)
	ground.add_child(col)
	world.add_child(ground)
	_set_forced_surface(surf)


func _set_forced_surface(surf: StringName) -> void:
	for c in world.get_children():
		if c is VehicleController:
			c.forced_surface = surf


func _spawn(build: Dictionary, surf: StringName = &"asphalt") -> VehicleController:
	var spec := VehicleSpec.from_build(PartDatabase, build)
	var veh := VehicleController.new()
	veh.configure(spec)
	veh.forced_surface = surf
	veh.assists = true
	world.add_child(veh)
	var xf := Transform3D(Basis.IDENTITY, Vector3(0, spec.wheel_radius + 0.03, 0))
	veh.reset_at(xf)
	return veh


func _spawn_stock(pid: String) -> VehicleController:
	return _spawn(PartDatabase.stock_build(pid))


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t == 0.0:
			t += 1.0 / 120.0


func _hold_straight(veh: VehicleController, throttle: float, brake: float) -> void:
	var fwd := -veh.global_transform.basis.z
	var err := fwd.x
	var cap := clampf(0.07 + 0.004 * veh.linear_velocity.length(), 0.07, 0.20)
	var steer := clampf(-err * 2.2 + veh.angular_velocity.y * 0.7, -cap, cap)
	veh.set_test_input(throttle, brake, steer)


func _time_to_speed(build: Dictionary, target: float, timeout: float, keep: bool = true, surf: StringName = &"asphalt") -> float:
	var veh := _spawn(build, surf)
	await _wait(1.5)
	var t := 0.0
	var got := -1.0
	while t < timeout:
		_hold_straight(veh, 1.0, 0.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if veh.speed_ms >= target:
			got = t
			break
		if is_nan(veh.linear_velocity.x):
			got = NAN
			break
	veh.queue_free()
	await get_tree().physics_frame
	return got


func _brake_100(build: Dictionary, surf: StringName = &"asphalt", assists: bool = true) -> float:
	var pack := await _brake_100_detail(build, surf, assists)
	return pack[0]


func _brake_100_detail(build: Dictionary, surf: StringName, assists: bool) -> Array:
	var veh := _spawn(build, surf)
	veh.assists = assists
	await _wait(1.2)
	var t := 0.0
	while veh.speed_kmh() < 110.0 and t < 40.0:
		_hold_straight(veh, 1.0, 0.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	# coast slightly above 100 then brake
	var started := false
	var p0 := Vector3.ZERO
	var dist := -1.0
	var locked := false
	t = 0.0
	while t < 20.0:
		_hold_straight(veh, 0.0, 1.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if not started and veh.speed_kmh() <= 100.0 and veh.speed_kmh() > 80.0:
			started = true
			p0 = veh.global_position
		if started:
			if veh.wheel_locked[0] or veh.wheel_locked[1] or veh.wheel_locked[2] or veh.wheel_locked[3]:
				locked = true
			if veh.speed_kmh() <= 1.0:
				dist = veh.global_position.distance_to(p0)
				break
	veh.queue_free()
	await get_tree().physics_frame
	return [dist, locked]


func _vmax(build: Dictionary, timeout: float) -> float:
	var veh := _spawn(build)
	await _wait(1.0)
	var t := 0.0
	var last := 0.0
	var last_check := 0.0
	var peak := 0.0
	var settled := 0
	while t < timeout:
		_hold_straight(veh, 1.0, 0.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if veh.global_position.y < -1.0:
			break
		var v := veh.speed_kmh()
		if veh.on_ground[0] or veh.on_ground[1] or veh.on_ground[2] or veh.on_ground[3]:
			peak = maxf(peak, v)
		if t - last_check >= 1.0:
			if v > 218.0 and absf(v - last) < 0.12:
				settled += 1
				if settled >= 2:
					break
			else:
				settled = 0
			last = v
			last_check = t
	var out := peak
	veh.queue_free()
	await get_tree().physics_frame
	return out


func _roll_at_lat(build: Dictionary, lat_g: float) -> float:
	var veh := _spawn(build)
	await _wait(1.2)
	var spec: VehicleSpec = veh.spec
	var R := 50.0
	var v := sqrt(lat_g * spec.gravity * R)
	var delta := atan(spec.wheelbase_m / R) / spec.steer_max
	var t := 0.0
	var samples := 0.0
	var acc := 0.0
	while t < 8.0:
		var spd := veh.linear_velocity.length()
		var th := 0.4
		var br := 0.0
		if spd < v - 1.0:
			th = 0.8
		elif spd > v + 1.0:
			th = 0.1
			br = 0.2
		veh.set_test_input(th, br, clampf(delta, -1, 1))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t > 4.0:
			acc += absf(rad_to_deg(veh.roll_rad))
			samples += 1.0
	var roll := acc / maxf(samples, 1.0)
	veh.queue_free()
	await get_tree().physics_frame
	return roll


func _lap_time(build: Dictionary, corner: Node, timeout: float) -> float:
	var ground_layer := 1
	if ground:
		ground_layer = ground.collision_layer
		ground.collision_layer = 0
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
	var best := -1.0
	var next_log := 10.0
	while t < timeout:
		ap.drive(veh, spec)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t >= next_log:
			var prog := 0.0
			if corner.has_method("progress_of"):
				prog = corner.progress_of(veh.global_position)
			print("A16 t=%.0f v=%.1f pos=%s prog=%.0f ap_s=%.0f lap=%s best=%.1f y=%.2f" % [
				t, veh.speed_kmh(), veh.global_position, prog, ap.s, sess.lap_state, sess.best_lap, veh.global_position.y
			])
			next_log += 10.0
		if sess.best_lap > 0.0:
			best = sess.best_lap
			if t > sess.lap_t0 - sess.best_lap + 2.0 and sess.last_lap > 0:
				break
	veh.queue_free()
	sess.queue_free()
	if ground:
		ground.collision_layer = ground_layer
	await get_tree().physics_frame
	return best


func _bump_rms(build: Dictionary, kmh: float) -> float:
	var ground_layer := 1
	if ground:
		ground_layer = ground.collision_layer
		ground.collision_layer = 0
	var catch := StaticBody3D.new()
	catch.collision_layer = 1
	var catch_col := CollisionShape3D.new()
	var catch_box := BoxShape3D.new()
	catch_box.size = Vector3(24, 0.2, 180)
	catch_col.shape = catch_box
	catch_col.position = Vector3(35, -0.55, -50)
	catch.add_child(catch_col)
	world.add_child(catch)
	var pad := StaticBody3D.new()
	pad.collision_layer = 1
	var pad_col := CollisionShape3D.new()
	var pad_box := BoxShape3D.new()
	pad_box.size = Vector3(10, 0.2, 28)
	pad_col.shape = pad_box
	pad.position = Vector3(35, -0.1, 14)
	pad.add_child(pad_col)
	world.add_child(pad)
	var bump := MapMesh.grid_plane(30.0, 40.0, -120.0, 0.0, 0.25, func(x, z): return 0.04 * sin(TAU * z / 8.0), 0.0)
	var body := MapMesh.make_body(bump, MapMesh.solid(Color(0.3, 0.25, 0.2)))
	world.add_child(body)
	var spec := VehicleSpec.from_build(PartDatabase, build)
	var veh := VehicleController.new()
	veh.configure(spec)
	veh.forced_surface = &"dirt"
	veh.assists = true
	world.add_child(veh)
	var v := kmh / 3.6
	var xf := Transform3D(Basis.IDENTITY, Vector3(35, spec.wheel_radius + 0.06, 18))
	veh.reset_at(xf)
	veh.linear_velocity = Vector3(0, 0, -v)
	var w := v / maxf(spec.wheel_radius, 0.2)
	for i in 4:
		veh.omega[i] = w
	await _wait(0.25)
	var t := 0.0
	var acc := 0.0
	var n := 0.0
	while t < 16.0:
		var spd := veh.linear_velocity.length()
		var th := clampf(0.32 + 0.28 * (v - spd), 0.0, 1.0)
		var br := 0.0
		if spd > v + 1.0:
			th = 0.0
			br = clampf((spd - v) / 6.0, 0.05, 0.35)
		var steer := clampf((35.0 - veh.global_position.x) * 0.18 - veh.linear_velocity.x * 0.04, -0.25, 0.25)
		veh.set_test_input(th, br, steer)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var z := veh.global_position.z
		if z < -4.0 and z > -112.0 and absf(veh.speed_kmh() - kmh) <= 8.0:
			acc += veh.accel_vert * veh.accel_vert
			n += 1.0
		if z < -116.0:
			break
	print("A17 %dkm/h n=%.0f rms_ready spd=%.1f z=%.1f" % [int(kmh), n, veh.speed_kmh(), veh.global_position.z])
	var rms := sqrt(acc / maxf(n, 1.0))
	veh.queue_free()
	body.queue_free()
	pad.queue_free()
	catch.queue_free()
	if ground:
		ground.collision_layer = ground_layer
	await get_tree().physics_frame
	return rms


func _map_checks() -> void:
	var layer := 1
	if ground:
		layer = ground.collision_layer
		ground.collision_layer = 0
	var worst := 0.0
	var miss := 0
	var n := 0
	var spawn_ok := true
	var spawn_detail := PackedStringArray()

	var corner: Node = preload("res://scenes/maps/map_corner.tscn").instantiate()
	world.add_child(corner)
	await get_tree().physics_frame
	_map_road(corner)
	var f: Dictionary = _map_flat_corner(corner)
	worst = maxf(worst, f["worst"])
	miss += int(f["miss"])
	n += int(f["n"])
	var sp: Dictionary = await _map_spawn_one(corner.spawn_xform, &"asphalt")
	spawn_ok = spawn_ok and bool(sp["ok"])
	spawn_detail.append("corner %s" % sp["d"])
	corner.queue_free()
	await get_tree().physics_frame

	var straight: Node = preload("res://scenes/maps/map_straight.tscn").instantiate()
	world.add_child(straight)
	await get_tree().physics_frame
	f = _map_flat_straight()
	worst = maxf(worst, f["worst"])
	miss += int(f["miss"])
	n += int(f["n"])
	sp = await _map_spawn_one(straight.spawn_xform, &"asphalt")
	spawn_ok = spawn_ok and bool(sp["ok"])
	spawn_detail.append("straight %s" % sp["d"])
	straight.queue_free()
	await get_tree().physics_frame

	var mixed: Node = preload("res://scenes/maps/map_mixed.tscn").instantiate()
	world.add_child(mixed)
	await get_tree().physics_frame
	f = _map_flat_mixed()
	worst = maxf(worst, f["worst"])
	miss += int(f["miss"])
	n += int(f["n"])
	_ok("MAP-flat", miss == 0 and worst <= 0.005, "n=%d miss=%d worst=%.4f" % [n, miss, worst])
	_map_ring(mixed)
	_map_bump(mixed)
	sp = await _map_spawn_one(mixed.zone_spawn(1), &"asphalt")
	spawn_ok = spawn_ok and bool(sp["ok"])
	spawn_detail.append("mixed1a %s" % sp["d"])
	sp = await _map_spawn_one(Transform3D(Basis.IDENTITY, Vector3(7, 0.33, 6)), &"gravel")
	spawn_ok = spawn_ok and bool(sp["ok"])
	spawn_detail.append("mixed1b %s" % sp["d"])
	sp = await _map_spawn_one(mixed.zone_spawn(2), &"asphalt")
	spawn_ok = spawn_ok and bool(sp["ok"])
	spawn_detail.append("mixed2 %s" % sp["d"])
	sp = await _map_spawn_one(mixed.zone_spawn(3), &"dirt")
	spawn_ok = spawn_ok and bool(sp["ok"])
	spawn_detail.append("mixed3 %s" % sp["d"])
	_ok("MAP-spawn", spawn_ok, " ".join(spawn_detail))
	mixed.queue_free()
	if ground:
		ground.collision_layer = layer
	await get_tree().physics_frame


func _map_road(corner: Node) -> void:
	var vis: MeshInstance3D = corner.get_node_or_null("asphalt_road")
	if vis == null or vis.mesh == null:
		_ok("MAP-road", false, "missing asphalt_road")
		return
	var mesh := vis.mesh as ArrayMesh
	var faces := mesh.get_faces()
	var wind_ok := true
	var n_tri := 0
	var i := 0
	while i + 2 < faces.size():
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		var cr := (b - a).cross(c - a)
		if cr.y >= 0.0:
			wind_ok = false
		n_tri += 1
		i += 3
	var nrm_ok := true
	var arrays := mesh.surface_get_arrays(0)
	var nrms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for n: Vector3 in nrms:
		if n.y < 0.9:
			nrm_ok = false
			break
	_ok("MAP-road", wind_ok and nrm_ok and n_tri > 100, "tris=%d wind=%s nrm=%s" % [n_tri, wind_ok, nrm_ok])


func _ray_y(from: Vector3) -> float:
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -8, 0))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 1.0e9
	var p: Vector3 = hit["position"]
	return p.y


func _map_flat_straight() -> Dictionary:
	var worst := 0.0
	var miss := 0
	var n := 0
	var z := 40.0
	while z >= -3500.0:
		for x: float in [-6.0, 0.0, 6.0]:
			var y := _ray_y(Vector3(x, 2.0, z))
			if y > 100.0:
				miss += 1
			else:
				worst = maxf(worst, absf(y))
			n += 1
		z -= 40.0
	return {"worst": worst, "miss": miss, "n": n}


func _map_flat_corner(corner: Node) -> Dictionary:
	var worst := 0.0
	var miss := 0
	var n := 0
	var g: TrackGeometry = corner.center
	var s := 0.0
	while s < g.length:
		var smp: Dictionary = TrackGeometry.sample_at(g, s)
		var pos: Vector3 = smp["pos"]
		var rt: Vector3 = smp["right"]
		for k: float in [-4.0, 0.0, 4.0]:
			var p: Vector3 = pos + rt * k
			var y := _ray_y(Vector3(p.x, 2.0, p.z))
			if y > 100.0:
				miss += 1
			else:
				worst = maxf(worst, absf(y))
			n += 1
		s += 25.0
	return {"worst": worst, "miss": miss, "n": n}


func _map_flat_mixed() -> Dictionary:
	var worst := 0.0
	var miss := 0
	var n := 0
	var mz := 10.0
	while mz >= -400.0:
		for x: float in [-7.0, 7.0]:
			var y := _ray_y(Vector3(x, 2.0, mz))
			if y > 100.0:
				miss += 1
			else:
				worst = maxf(worst, absf(y))
			n += 1
		mz -= 25.0
	return {"worst": worst, "miss": miss, "n": n}


func _map_ring(mixed: Node) -> void:
	var miss := 0
	var bad_surf := 0
	for r: float in [35.0, 40.0, 45.0]:
		var deg := 0.0
		while deg < 360.0:
			var rad := deg_to_rad(deg)
			var x: float = cos(rad) * r
			var z: float = -520.0 + sin(rad) * r
			var y := _ray_y(Vector3(x, 2.0, z))
			if y > 100.0 or absf(y) > 0.02:
				miss += 1
			var surf: StringName = mixed.get_surface_at(Vector3(x, 0.0, z))
			var want: StringName = &"asphalt" if x < 0.0 else &"gravel"
			if surf != want:
				bad_surf += 1
			deg += 15.0
	_ok("MAP-ring", miss == 0 and bad_surf == 0, "miss=%d bad_surf=%d" % [miss, bad_surf])


func _map_bump(_mixed: Node) -> void:
	var lo := 1.0e9
	var hi := -1.0e9
	var z := -2.0
	while z > -118.0:
		var y := _ray_y(Vector3(35.0, 2.0, z))
		if y < 100.0:
			lo = minf(lo, y)
			hi = maxf(hi, y)
		z -= 0.5
	_ok("MAP-bump", lo <= -0.035 and hi >= 0.035, "lo=%.4f hi=%.4f" % [lo, hi])


func _map_spawn_one(xf: Transform3D, want: StringName) -> Dictionary:
	var spec := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build("pf_rwd_coupe"))
	var veh := VehicleController.new()
	veh.configure(spec)
	veh.assists = true
	world.add_child(veh)
	xf.origin.y = spec.wheel_radius + 0.03
	veh.reset_at(xf)
	await _wait(2.0)
	var spd := veh.linear_velocity.length()
	var wheels := 0
	for i in 4:
		if veh.surface_at[i] == want:
			wheels += 1
	var one := spd < 0.05 and wheels == 4
	var d := "%s w=%d v=%.3f" % [want, wheels, spd]
	veh.queue_free()
	await get_tree().physics_frame
	return {"ok": one, "d": d}

