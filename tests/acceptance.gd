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
	if only.is_empty() or only.has("CAM"):
		await _cam_checks()
	if only.is_empty() or only.has("LOOK"):
		await _look_checks()
	if only.is_empty() or only.has("FLOW"):
		await _flow_checks()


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
	_ok("A8-formula", absf(fd - 992.0) / 992.0 <= 0.05, "F=%.1f" % fd)
	var zero := VehicleSpec.from_build(PartDatabase, aero_b)
	zero.cl_a = 0.0
	var pack_a: Dictionary = await _a8_load_run(aero)
	var pack_z: Dictionary = await _a8_load_run(zero)
	var va: float = float(pack_a["kmh"])
	var vz: float = float(pack_z["kmh"])
	var scale_a := (160.0 / maxf(va, 1.0)) * (160.0 / maxf(va, 1.0))
	var scale_z := (160.0 / maxf(vz, 1.0)) * (160.0 / maxf(vz, 1.0))
	var d_sum: float = float(pack_a["fz"]) * scale_a - float(pack_z["fz"]) * scale_z
	var d_front: float = float(pack_a["fz_front"]) * scale_a - float(pack_z["fz_front"]) * scale_z
	var share := d_front / maxf(absf(d_sum), 1.0)
	var spd_ok := absf(va - 160.0) <= 3.0 and absf(vz - 160.0) <= 3.0
	var load_ok := spd_ok and absf(d_sum - 992.0) / 992.0 <= 0.05 and absf(share - 0.42) <= 0.02
	_ok("A8-load", load_ok, "dF=%.1f share=%.3f va=%.2f vz=%.2f" % [d_sum, share, va, vz])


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
	var mounts: Dictionary = PartDatabase.get_part(pid).get("spec", {}).get("visual_mounts", {})
	var inst: Node = (load(spec.platform_model) as PackedScene).instantiate()
	world.add_child(inst)
	inst.global_transform = Transform3D.IDENTITY
	var scan: Dictionary = _a18_mount_scan(inst, mounts)
	var miss: PackedStringArray = scan["missing"]
	var max_err: float = float(scan["max_err"])
	var worst: String = str(scan["worst"])
	_ok("A18-mounts-%s" % pid, miss.is_empty() and max_err <= 0.005, "max=%.2fmm @%s miss=%s" % [max_err * 1000.0, worst, ",".join(miss)])
	var st := inst.find_child("mount_steering", true, false) as Node3D
	var pitch := 0.0
	if st:
		pitch = rad_to_deg(st.global_transform.basis.get_euler().x)
	_ok("A18-steer-tilt-%s" % pid, st != null and absf(pitch + 22.0) <= 0.5, "pitch=%.2f" % pitch)
	if pid == "pf_rwd_coupe":
		var ctrl: Dictionary = _a18_mount_scan(inst, mounts, "cam_driver", Vector3(0.0, 0.010, 0.0))
		_ok("A18-mounts-control", float(ctrl["max_err"]) > 0.005, "offset10mm max=%.2fmm @%s" % [float(ctrl["max_err"]) * 1000.0, str(ctrl["worst"])])
	inst.queue_free()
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
		denylist = OS.get_environment("CUSTOMCAR_DENYLIST")
	if denylist.is_empty():
		# Skip is not a pass. S8 must run with an external list or leave A20 unverified.
		log_lines.append("SKIP A20  no --denylist, not verified")
		print("SKIP A20  no --denylist, not verified")
		return
	var out: Array = []
	var script := ProjectSettings.globalize_path("res://art_src/blender/scripts/scan_glb.py")
	var code := OS.execute("python3", [script, "--denylist", denylist, "--base", "main"], out, true)
	var text := "\n".join(out) if out.size() > 0 else "scan did not run"
	if code == 2:
		_ok("A20", false, "scanner error  " + text.strip_edges().right(180))
		return
	_ok("A20", code == 0, text.strip_edges().right(180))


const A18_MOUNT_NAMES: PackedStringArray = [
	"mount_hub_fl", "mount_hub_fr", "mount_hub_rl", "mount_hub_rr",
	"mount_strut_fl", "mount_strut_fr", "mount_strut_rl", "mount_strut_rr",
	"mount_engine", "mount_shell", "mount_aero_front", "mount_aero_rear",
	"mount_steering", "cam_driver",
]


func _a18_mount_scan(inst: Node, mounts: Dictionary, offset_name: String = "", offset: Vector3 = Vector3.ZERO) -> Dictionary:
	var missing := PackedStringArray()
	var max_err := 0.0
	var worst := ""
	var root_inv: Transform3D = (inst as Node3D).global_transform.affine_inverse()
	for name in A18_MOUNT_NAMES:
		var n := inst.find_child(name, true, false)
		if n == null or not (n is Node3D):
			missing.append(name)
			continue
		var got: Vector3 = root_inv * (n as Node3D).global_position
		var md: Dictionary = mounts.get(name, {})
		var want := Vector3(float(md.get("x", 0.0)), float(md.get("y", 0.0)), float(md.get("z", 0.0)))
		if name == offset_name:
			want += offset
		var e := got.distance_to(want)
		if e >= max_err:
			max_err = e
			worst = name
	return {"max_err": max_err, "worst": worst, "missing": missing}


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
	return _spawn_spec(VehicleSpec.from_build(PartDatabase, build), surf)


func _spawn_spec(spec: VehicleSpec, surf: StringName = &"asphalt") -> VehicleController:
	var veh := VehicleController.new()
	veh.configure(spec)
	veh.forced_surface = surf
	veh.assists = true
	world.add_child(veh)
	var xf := Transform3D(Basis.IDENTITY, Vector3(0, spec.wheel_radius + 0.03, 0))
	veh.reset_at(xf)
	return veh


func _a8_load_run(spec: VehicleSpec) -> Dictionary:
	var veh := _spawn_spec(spec, &"asphalt")
	await _wait(1.0)
	var v := 160.0 / 3.6
	veh.linear_velocity = Vector3(0.0, 0.0, -v)
	veh.angular_velocity = Vector3.ZERO
	var w := v / maxf(spec.wheel_radius, 0.2)
	for i in 4:
		veh.omega[i] = w
	var t := 0.0
	while t < 3.0:
		_a8_hold_speed(veh, v)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var acc_fz := 0.0
	var acc_front := 0.0
	var acc_kmh := 0.0
	var n := 0.0
	t = 0.0
	while t < 1.0:
		_a8_hold_speed(veh, v)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		acc_fz += veh.fz_sum()
		acc_front += veh.fz[0] + veh.fz[1]
		acc_kmh += veh.speed_kmh()
		n += 1.0
	var den := maxf(n, 1.0)
	var out := {"fz": acc_fz / den, "fz_front": acc_front / den, "kmh": acc_kmh / den}
	veh.queue_free()
	await get_tree().physics_frame
	return out


func _a8_hold_speed(veh: VehicleController, want_ms: float) -> void:
	var err := want_ms - veh.speed_ms
	var th := clampf(0.35 + err * 1.2, 0.0, 1.0)
	var br := 0.0
	if err < -0.4:
		th = 0.0
		br = clampf(-err * 0.2, 0.0, 0.4)
	_hold_straight(veh, th, br)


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


func _cam_checks() -> void:
	for pid in ["pf_rwd_coupe", "pf_fwd_hatch", "pf_awd_hatch"]:
		await _cam_pos_roll(pid)
		await _view_one(pid)
	await _cam_keep()
	await _steer_visual()
	await _view_hood()


func _attach_asm(veh: VehicleController) -> CarAssembly:
	var a := CarAssembly.new()
	veh.add_child(a)
	a.setup(veh.spec)
	return a


func _cam_pos_roll(pid: String) -> void:
	var veh := await _spawn_stock(pid)
	var asm := _attach_asm(veh)
	var cam := DrivingCamera.new()
	cam.vehicle = veh
	cam.assembly = asm
	world.add_child(cam)
	cam.set_mode(DrivingCamera.MODE_DRIVER)
	veh.reset_physics_interpolation()
	await get_tree().process_frame
	cam._process(0.016)
	var node := asm.driver_camera_node()
	var pos_ok := false
	var pos_d := 1.0
	if node and cam.hood:
		pos_d = cam.hood.global_position.distance_to(node.global_position)
		pos_ok = pos_d <= 0.005
	_ok("CAM-pos-%s" % pid, pos_ok, "d=%.4f" % pos_d)
	veh.rotation_degrees = Vector3(3.0, 0.0, 5.0)
	veh.reset_physics_interpolation()
	await get_tree().process_frame
	cam._process(0.016)
	var want := cam.driver_xform()
	var ang := 999.0
	if cam.hood:
		var q1 := cam.hood.global_transform.basis.get_rotation_quaternion()
		var q2 := want.basis.get_rotation_quaternion()
		ang = rad_to_deg(q1.angle_to(q2))
	_ok("CAM-roll-%s" % pid, ang <= 0.1, "err=%.4fdeg" % ang)
	cam.queue_free()
	veh.queue_free()
	await get_tree().physics_frame


func _drive_cam(d: Node) -> DrivingCamera:
	return d.get("cam") as DrivingCamera


func _cam_keep() -> void:
	BuildState.camera_mode = "driver"
	BuildState.compare = PartDatabase.stock_build("pf_fwd_hatch")
	var d: Node = preload("res://scenes/maps/drive_world.tscn").instantiate()
	world.add_child(d)
	d.call("start", "map_corner")
	await get_tree().process_frame
	var c := _drive_cam(d)
	var ok: bool = c != null and c.mode == DrivingCamera.MODE_DRIVER
	d.call("_swap")
	await get_tree().process_frame
	c = _drive_cam(d)
	ok = ok and c != null and c.mode == DrivingCamera.MODE_DRIVER
	d.call("_reset_car")
	await get_tree().process_frame
	c = _drive_cam(d)
	ok = ok and c != null and c.mode == DrivingCamera.MODE_DRIVER
	d.set("map_id", "map_straight")
	var old_map: Node = d.get("map_node") as Node
	if old_map:
		old_map.queue_free()
	d.call("_load_map")
	d.call("_spawn_vehicle", d.get("spec"))
	await get_tree().process_frame
	c = _drive_cam(d)
	ok = ok and c != null and c.mode == DrivingCamera.MODE_DRIVER
	_ok("CAM-keep", ok, "mode=%s" % (str(c.mode) if c else "none"))
	d.queue_free()
	await get_tree().physics_frame


func _steer_visual() -> void:
	var veh := await _spawn_stock("pf_rwd_coupe")
	var asm := _attach_asm(veh)
	await get_tree().process_frame
	var mark: Node3D = asm.find_child("vis_steer_mark", true, false)
	if mark == null:
		_ok("STEER-visual", false, "missing vis_steer_mark")
		veh.queue_free()
		return
	var x0 := mark.global_position.x
	Input.action_press("steer_right")
	await _wait(0.8)
	asm.sync_from_vehicle(veh, 0.016)
	var xr := mark.global_position.x
	Input.action_release("steer_right")
	Input.action_press("steer_left")
	await _wait(1.2)
	asm.sync_from_vehicle(veh, 0.016)
	var xl := mark.global_position.x
	Input.action_release("steer_left")
	var ok := xr > x0 + 0.02 and xl < x0 - 0.02
	_ok("STEER-visual", ok, "x0=%.3f xr=%.3f xl=%.3f" % [x0, xr, xl])
	veh.queue_free()
	await get_tree().physics_frame


func _view_one(pid: String) -> void:
	var veh := await _spawn_stock(pid)
	var asm := _attach_asm(veh)
	await get_tree().process_frame
	var node := asm.driver_camera_node()
	if node == null:
		_ok("VIEW-road-%s" % pid, false, "no cam_driver")
		_ok("VIEW-clear-%s" % pid, false, "no cam_driver")
		veh.queue_free()
		return
	var eye: Vector3 = node.global_position
	var far_ok := true
	var worst := 0.0
	var yaw := -10.0
	while yaw <= 20.0001:
		var pitch := _first_block_pitch(eye, deg_to_rad(yaw), asm)
		var dist := 1.0e9
		if pitch > 0.001:
			dist = eye.y / tan(pitch)
		if dist > 8.0:
			far_ok = false
		worst = maxf(worst, dist)
		yaw += 5.0
	# +40° is toward the passenger / hood; −10° toward the near A-pillar.
	yaw = -10.0
	var far40 := true
	var w40 := 0.0
	while yaw <= 40.0001:
		var pitch40 := _first_block_pitch(eye, deg_to_rad(yaw), asm)
		var dist40 := 1.0e9
		if pitch40 > 0.001:
			dist40 = eye.y / tan(pitch40)
		if dist40 > 9.0:
			far40 = false
		w40 = maxf(w40, dist40)
		yaw += 10.0
	_ok("VIEW-road-%s" % pid, far_ok and far40, "d20=%.2f d40=%.2f" % [worst, w40])
	var up_hit := false
	var py := 0.0
	while py <= 20.0001:
		var dir := Vector3(0.0, sin(deg_to_rad(py)), -cos(deg_to_rad(py)))
		var hit := _mesh_ray(eye, dir, asm, true)
		if hit < 40.0:
			up_hit = true
			break
		py += 4.0
	var near_v := _nearest_vertex(eye, asm)
	_ok("VIEW-clear-%s" % pid, (not up_hit) and near_v >= 0.25, "up_hit=%s near=%.3f" % [up_hit, near_v])
	veh.queue_free()
	await get_tree().physics_frame


func _view_hood() -> void:
	var ok := true
	var detail := PackedStringArray()
	for pid in ["pf_rwd_coupe", "pf_fwd_hatch", "pf_awd_hatch"]:
		for eid in ["en_na20", "en_na24", "en_t16"]:
			var b: Dictionary = PartDatabase.stock_build(pid)
			b["engine"] = eid
			var spec := VehicleSpec.from_build(PartDatabase, b)
			var veh := VehicleController.new()
			veh.configure(spec)
			world.add_child(veh)
			var asm := _attach_asm(veh)
			await get_tree().process_frame
			var eng: Node3D = asm.find_child("mount_engine", true, false)
			var top := -1.0e9
			var xz := Vector3.ZERO
			if eng:
				xz = Vector3(eng.global_position.x, 0.0, eng.global_position.z)
				top = _aabb_max_y(eng)
			var hood_y := _mesh_ray(Vector3(xz.x, 3.0, xz.z), Vector3(0, -1, 0), asm, true)
			var hy := 3.0 - hood_y if hood_y < 40.0 else -1.0
			var gap := hy - top
			var one := gap >= 0.01
			ok = ok and one
			detail.append("%s/%s gap=%.3f" % [pid, eid, gap])
			veh.queue_free()
			await get_tree().physics_frame
	_ok("VIEW-hood", ok, " ".join(detail))


func _first_block_pitch(eye: Vector3, yaw: float, root: Node) -> float:
	var lo := 0.0
	var hi := deg_to_rad(70.0)
	for _i in 16:
		var mid := (lo + hi) * 0.5
		var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
		var dir := (fwd * cos(mid) + Vector3.DOWN * sin(mid)).normalized()
		var dist := _mesh_ray(eye, dir, root, true)
		if dist < 40.0:
			hi = mid
		else:
			lo = mid
	return hi


func _mesh_ray(from: Vector3, dir: Vector3, root: Node, skip_glass: bool) -> float:
	var best := 1.0e9
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if skip_glass and str(mi.name).begins_with("vis_glass"):
			continue
		if mi.mesh == null:
			continue
		var xf := mi.global_transform
		var faces := mi.mesh.get_faces()
		var i := 0
		while i + 2 < faces.size():
			var a: Vector3 = xf * faces[i]
			var b: Vector3 = xf * faces[i + 1]
			var c: Vector3 = xf * faces[i + 2]
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
			if hit is Vector3:
				var d := from.distance_to(hit)
				if d < best:
					best = d
			i += 3
	return best


func _nearest_vertex(eye: Vector3, root: Node) -> float:
	var best := 1.0e9
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := mi.global_transform
		var arr := mi.mesh.surface_get_arrays(0)
		if arr.is_empty():
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			best = minf(best, eye.distance_to(xf * v))
	return best


func _aabb_max_y(n: Node) -> float:
	var top := -1.0e9
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb := mi.global_transform * mi.get_aabb()
		top = maxf(top, bb.end.y)
	if n is MeshInstance3D:
		var self_mi := n as MeshInstance3D
		if self_mi.mesh:
			var sbb := self_mi.global_transform * self_mi.get_aabb()
			top = maxf(top, sbb.end.y)
	return top


func _look_checks() -> void:
	print("LOOK start")
	BuildState.reset_default()
	var sky_pts: Array[Vector3i] = []
	var maps := ["map_straight", "map_corner", "map_mixed"]
	var got_img := false
	for mid in maps:
		var chase := await _capture_drive(mid, DrivingCamera.MODE_CHASE, "pf_rwd_coupe")
		if chase == null:
			print("SKIP LOOK  no framebuffer (headless)")
			return
		got_img = true
		var a := _px255(chase, 0.6, 0.14)
		var b := _px255(chase, 0.6, 0.445)
		sky_pts.append(a)
		var grad := maxi(absi(a.x - b.x), maxi(absi(a.y - b.y), absi(a.z - b.z)))
		_ok("LOOK-sky-%s" % mid, grad >= 40, "grad=%d a=%s b=%s" % [grad, str(a), str(b)])
		var paint := _px255(chase, 0.5, 0.70)
		var pmax := maxi(paint.x, maxi(paint.y, paint.z))
		_ok("LOOK-paint-%s" % mid, pmax <= 225, "max=%d %s" % [pmax, str(paint)])
		var road := _near_road(chase, 0.5, 0.52)
		var rok := road.x >= 40 and road.x <= 130 and road.y >= 40 and road.y <= 130 and road.z >= 40 and road.z <= 130
		_ok("LOOK-road-%s" % mid, rok, "%s" % str(road))
		if mid == "map_corner":
			var g := _px255(chase, 0.1, 0.56)
			_ok("LOOK-grass", g.y <= 190, "G=%d %s" % [g.y, str(g)])
		if mid == "map_straight":
			var lc := _line_contrast(chase)
			_ok("LOOK-line", lc >= 60, "contrast=%d" % lc)
	if not got_img:
		return
	for pid in ["pf_rwd_coupe", "pf_fwd_hatch", "pf_awd_hatch"]:
		var driver := await _capture_drive("map_corner", DrivingCamera.MODE_DRIVER, pid)
		if driver == null:
			_ok("LOOK-hood-%s" % pid, false, "no image")
			continue
		var hood := _max_region(driver, 0.30, 0.54, 0.70, 0.70)
		_ok("LOOK-hood-%s" % pid, hood <= 235, "max=%d" % hood)
	if sky_pts.size() == 3:
		var d01 := _rgb_dist(sky_pts[0], sky_pts[1])
		var d02 := _rgb_dist(sky_pts[0], sky_pts[2])
		var d12 := _rgb_dist(sky_pts[1], sky_pts[2])
		_ok("LOOK-sky-diff", d01 >= 60 and d02 >= 60 and d12 >= 60, "d=%d,%d,%d" % [d01, d02, d12])


func _line_contrast(img: Image) -> int:
	var best := 0
	for vv: float in [0.48, 0.52, 0.56, 0.60, 0.64]:
		var u := 0.02
		while u <= 0.48:
			var line := _px255(img, u, vv)
			var adj := _px255(img, u + 0.025, vv)
			var lum_l := (line.x + line.y + line.z) / 3
			var lum_a := (adj.x + adj.y + adj.z) / 3
			best = maxi(best, absi(lum_l - lum_a))
			u += 0.01
	return best


func _capture_drive(map_id: String, mode: int, pid: String) -> Image:
	print("LOOK capture ", map_id, " ", mode, " ", pid)
	var packed := load("res://scenes/maps/%s.tscn" % map_id)
	var mapn: Node3D = packed.instantiate()
	world.add_child(mapn)
	var spec := VehicleSpec.from_build(PartDatabase, PartDatabase.stock_build(pid))
	var asm := CarAssembly.new()
	world.add_child(asm)
	asm.setup(spec)
	var xf: Transform3D = mapn.spawn_transform()
	xf.origin.y = spec.wheel_radius
	asm.global_transform = xf
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 70.0 if mode == DrivingCamera.MODE_DRIVER else 65.0
	cam.near = 0.05
	if mode == DrivingCamera.MODE_DRIVER:
		var n := asm.driver_camera_node()
		if n:
			cam.global_transform = n.global_transform * Transform3D(Basis.from_euler(Vector3(DrivingCamera.DRIVER_PITCH, 0.0, 0.0)), Vector3.ZERO)
		else:
			cam.global_transform = xf * Transform3D(Basis.IDENTITY, Vector3(-0.36, 0.77, 0.10))
	else:
		cam.global_position = xf.origin + xf.basis.z * 5.5 + Vector3.UP * 1.8
		var look := xf.origin + Vector3.UP * 1.1 - xf.basis.z * 4.0
		cam.look_at(look, Vector3.UP)
	cam.make_current()
	get_viewport().size = Vector2i(1920, 1080)
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw(true)
	await get_tree().process_frame
	var tex := get_viewport().get_texture()
	var img: Image = null
	if tex:
		img = tex.get_image()
	if img:
		print("LOOK size ", img.get_width(), "x", img.get_height())
	else:
		print("LOOK no image")
	mapn.queue_free()
	asm.queue_free()
	cam.queue_free()
	await get_tree().process_frame
	return img


func _px255(img: Image, u: float, v: float) -> Vector3i:
	var x := clampi(int(u * float(img.get_width())), 0, img.get_width() - 1)
	var y := clampi(int(v * float(img.get_height())), 0, img.get_height() - 1)
	var c := img.get_pixel(x, y)
	return Vector3i(int(c.r * 255.0), int(c.g * 255.0), int(c.b * 255.0))


func _near_road(img: Image, u: float, v: float) -> Vector3i:
	var best := _px255(img, u, v)
	for du: float in [-0.04, 0.0, 0.04]:
		for dv: float in [-0.03, 0.0, 0.03]:
			var p := _px255(img, u + du, v + dv)
			var ok := p.x >= 40 and p.x <= 130 and p.y >= 40 and p.y <= 130 and p.z >= 40 and p.z <= 130
			if ok:
				return p
	return best


func _max_region(img: Image, u0: float, v0: float, u1: float, v1: float) -> int:
	var m := 0
	var u := u0
	while u <= u1:
		var v := v0
		while v <= v1:
			var p := _px255(img, u, v)
			m = maxi(m, maxi(p.x, maxi(p.y, p.z)))
			v += 0.02
		u += 0.02
	return m


func _rgb_dist(a: Vector3i, b: Vector3i) -> int:
	var dx := a.x - b.x
	var dy := a.y - b.y
	var dz := a.z - b.z
	return int(sqrt(float(dx * dx + dy * dy + dz * dz)))


func _flow_checks() -> void:
	print("FLOW start")
	_flow_best()
	_flow_reload()
	await _flow_ab()
	await _flow_pause()
	await _flow_abs()


func _flow_best() -> void:
	BuildState.reset_default()
	var b: Dictionary = PartDatabase.stock_build("pf_rwd_coupe")
	var key := "%s|%s|%s|%s|%s|%s" % ["map_corner", b.get("platform"), b.get("engine"), b.get("tires"), b.get("suspension"), b.get("body")]
	BuildState.best = {key: {"best_lap": -1.0}}
	BuildState.record_metric("map_corner", b, "best_lap", 36.0)
	var got := float(BuildState.get_best("map_corner", b).get("best_lap", -1))
	BuildState.record_metric("map_corner", b, "best_lap", 40.0)
	var kept := float(BuildState.get_best("map_corner", b).get("best_lap", -1))
	_ok("FLOW-best", absf(got - 36.0) < 0.01 and absf(kept - 36.0) < 0.01, "got=%.2f kept=%.2f" % [got, kept])


func _flow_reload() -> void:
	BuildState.reset_default()
	var a: Dictionary = PartDatabase.stock_build("pf_rwd_coupe")
	var b: Dictionary = a.duplicate(true)
	b["tires"] = "ti_allseason"
	BuildState.current = a
	BuildState.compare = b
	BuildState.camera_mode = "driver"
	BuildState.record_metric("map_straight", a, "time_0_100", 8.25)
	BuildState.save()
	BuildState.current = {}
	BuildState.compare = {}
	BuildState.best = {}
	BuildState.camera_mode = "chase"
	BuildState.load_save()
	var same_a := str(BuildState.current.get("tires", "")) == str(a.get("tires", ""))
	var same_b := str(BuildState.compare.get("tires", "")) == "ti_allseason"
	var best_ok := absf(float(BuildState.get_best("map_straight", a).get("time_0_100", -1)) - 8.25) < 0.01
	var cam_ok := BuildState.camera_mode == "driver"
	_ok("FLOW-reload", same_a and same_b and best_ok and cam_ok, "a=%s b=%s cam=%s" % [str(BuildState.current.get("tires")), str(BuildState.compare.get("tires")), BuildState.camera_mode])


func _flow_ab() -> void:
	BuildState.reset_default()
	var a: Dictionary = PartDatabase.stock_build("pf_rwd_coupe")
	var b: Dictionary = a.duplicate(true)
	b["tires"] = "ti_allseason"
	BuildState.current = a
	BuildState.compare = b
	BuildState.best = {}
	var d: Node = preload("res://scenes/maps/drive_world.tscn").instantiate()
	world.add_child(d)
	d.call("start", "map_straight")
	await get_tree().process_frame
	var sess: TestSession = d.get("session")
	BuildState.record_metric("map_straight", a, "time_0_100", 8.50)
	sess.reload_saved()
	var a_has := absf(float(sess.metrics_a.get("time_0_100", -1)) - 8.50) < 0.01
	d.call("_swap")
	await get_tree().process_frame
	sess = d.get("session")
	var b_empty := float(sess.metrics_b.get("time_0_100", -1)) < 0.0
	BuildState.record_metric("map_straight", b, "time_0_100", 7.20)
	sess.reload_saved()
	d.call("_swap")
	await get_tree().process_frame
	sess = d.get("session")
	var a_kept := absf(float(sess.metrics_a.get("time_0_100", -1)) - 8.50) < 0.01
	var b_kept := absf(float(sess.metrics_b.get("time_0_100", -1)) - 7.20) < 0.01
	_ok("FLOW-ab", a_has and b_empty and a_kept and b_kept, "a_has=%s b_empty=%s a=%.2f b=%.2f" % [a_has, b_empty, float(sess.metrics_a.get("time_0_100", -1)), float(sess.metrics_b.get("time_0_100", -1))])
	d.queue_free()
	await get_tree().process_frame


func _flow_pause() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	BuildState.reset_default()
	var d: Node = preload("res://scenes/maps/drive_world.tscn").instantiate()
	world.add_child(d)
	d.call("start", "map_straight")
	await get_tree().physics_frame
	await _wait(0.25)
	var sess: TestSession = d.get("session")
	var t0: float = sess.sim_time
	var using0: bool = bool(d.get("using_a"))
	d.call("_pause")
	var n := 0
	while n < 48:
		await get_tree().process_frame
		n += 1
	var t1: float = sess.sim_time
	d.call("_reset_car")
	d.call("_swap")
	var using1: bool = bool(d.get("using_a"))
	var pause_ok := absf(t1 - t0) < 0.02
	var input_ok := using1 == using0
	d.call("_unpause")
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_INHERIT
	_ok("FLOW-pause", pause_ok and input_ok, "dt=%.4f using %s->%s" % [t1 - t0, using0, using1])
	d.queue_free()
	await get_tree().process_frame


func _flow_abs() -> void:
	var veh := _spawn(PartDatabase.stock_build("pf_rwd_coupe"), &"asphalt")
	veh.assists = true
	await _wait(0.8)
	var t := 0.0
	while veh.speed_kmh() < 80.0 and t < 20.0:
		_hold_straight(veh, 1.0, 0.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	t = 0.0
	var lit20 := false
	while t < 0.6:
		_hold_straight(veh, 0.0, 0.20)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if veh.abs_active:
			lit20 = true
	veh.queue_free()
	await get_tree().physics_frame
	var g := _spawn(PartDatabase.stock_build("pf_rwd_coupe"), &"gravel")
	g.assists = true
	await _wait(0.8)
	t = 0.0
	while g.speed_kmh() < 80.0 and t < 25.0:
		_hold_straight(g, 1.0, 0.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	t = 0.0
	var lit100 := false
	while t < 0.8:
		_hold_straight(g, 0.0, 1.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if g.abs_active:
			lit100 = true
	g.queue_free()
	await get_tree().physics_frame
	_ok("FLOW-abs", (not lit20) and lit100, "asp20=%s grav100=%s" % [lit20, lit100])



