class_name VehicleController
extends RigidBody3D

signal telemetry(data: Dictionary)

var spec: VehicleSpec

var test_mode: bool = false
var test_throttle: float = 0.0
var test_brake: float = 0.0
var test_steer: float = 0.0
var test_handbrake: bool = false
var test_reverse: bool = false
var forced_surface: StringName = &""
var assists: bool = true

var drivetrain := Drivetrain.new()
var omega: Array[float] = [0.0, 0.0, 0.0, 0.0]
var compression: Array[float] = [0.0, 0.0, 0.0, 0.0]
var compression_prev: Array[float] = [0.0, 0.0, 0.0, 0.0]
var fz: Array[float] = [0.0, 0.0, 0.0, 0.0]
var fx: Array[float] = [0.0, 0.0, 0.0, 0.0]
var fy: Array[float] = [0.0, 0.0, 0.0, 0.0]
var kappa: Array[float] = [0.0, 0.0, 0.0, 0.0]
var slip_y: Array[float] = [0.0, 0.0, 0.0, 0.0]
var on_ground: Array[bool] = [false, false, false, false]
var surface_at: Array[StringName] = [&"asphalt", &"asphalt", &"asphalt", &"asphalt"]
var steer_angle: Array[float] = [0.0, 0.0, 0.0, 0.0]
var hit_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var wheel_visual_y: Array[float] = [0.0, 0.0, 0.0, 0.0]
var abs_active: bool = false
var tcs_active: bool = false
var abs_hold: float = 0.0
var tcs_hold: float = 0.0
var wheel_locked: Array[bool] = [false, false, false, false]

var throttle_s: float = 0.0
var brake_s: float = 0.0
var steer_s: float = 0.0
var first_frame: bool = true
var speed_ms: float = 0.0
var accel_long: float = 0.0
var accel_lat: float = 0.0
var accel_vert: float = 0.0
var roll_rad: float = 0.0
var last_vel: Vector3 = Vector3.ZERO
var engine_rpm: float = 800.0
var gear_display: int = 1

var _body_shape: CollisionShape3D
var _configured: bool = false


func configure(p_spec: VehicleSpec) -> void:
	spec = p_spec
	mass = spec.mass_kg
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.com_local
	inertia = spec.inertia
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	can_sleep = false
	gravity_scale = 1.0
	continuous_cd = true
	collision_layer = 2
	collision_mask = 1
	# Grip comes from the tire model. Body-box friction against the ground
	# would fake extra drag when the chassis squats into the road.
	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.0
	pmat.bounce = 0.0
	physics_material_override = pmat
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
	if _body_shape == null:
		_body_shape = CollisionShape3D.new()
		_body_shape.name = "BodyCollision"
		add_child(_body_shape)
	var box := BoxShape3D.new()
	box.size = spec.collision_size
	_body_shape.shape = box
	_body_shape.position = spec.collision_offset
	drivetrain.reset(spec)
	for i in 4:
		omega[i] = 0.0
		compression[i] = 0.0
		compression_prev[i] = 0.0
	first_frame = true
	_configured = true


func reset_at(xf: Transform3D) -> void:
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if spec:
		drivetrain.reset(spec)
	for i in 4:
		omega[i] = 0.0
		compression[i] = 0.0
		compression_prev[i] = 0.0
	throttle_s = 0.0
	brake_s = 0.0
	steer_s = 0.0
	first_frame = true
	reset_physics_interpolation()


func set_test_input(throttle: float, brake: float, steer: float, handbrake: bool = false, reverse: bool = false) -> void:
	test_mode = true
	test_throttle = clampf(throttle, 0.0, 1.0)
	test_brake = clampf(brake, 0.0, 1.0)
	test_steer = clampf(steer, -1.0, 1.0)
	test_handbrake = handbrake
	test_reverse = reverse


func speed_kmh() -> float:
	return speed_ms * 3.6


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if spec == null or not _configured:
		return
	var dt := state.step
	if dt <= 0.0:
		return
	_smooth_input(dt)
	var xform := state.transform
	var com_world := xform * spec.com_local
	var up := xform.basis.y.normalized()
	var fwd := (-xform.basis.z).normalized()
	var right := xform.basis.x.normalized()
	speed_ms = state.linear_velocity.dot(fwd)
	var vel := state.linear_velocity
	var acc := Vector3.ZERO
	if first_frame:
		last_vel = vel
	else:
		acc = (vel - last_vel) / dt
		last_vel = vel
	accel_long = acc.dot(fwd)
	accel_lat = acc.dot(right)
	accel_vert = acc.y
	var local_up := xform.basis.inverse() * Vector3.UP
	roll_rad = atan2(local_up.x, local_up.y)

	var th := throttle_s
	var br := brake_s
	var hand := test_handbrake if test_mode else Input.is_action_pressed("handbrake")

	var avg_omega := 0.0
	var wsum := 0.0
	for i in 4:
		var sh := spec.drive_share(i)
		if sh > 0.0:
			avg_omega += omega[i] * sh
			wsum += sh
	if wsum > 0.0:
		avg_omega /= wsum
	var speed_abs := vel.length()
	var forward_pedal := th
	var reverse_pedal := br
	if not test_mode:
		forward_pedal = Input.get_action_strength("throttle")
		reverse_pedal = Input.get_action_strength("brake_reverse")
	elif test_reverse:
		forward_pedal = 0.0
		reverse_pedal = 1.0
		drivetrain.in_reverse = true
	var dt_info := drivetrain.step(spec, dt, th, br > 0.2, speed_ms, avg_omega, forward_pedal, reverse_pedal)
	engine_rpm = float(dt_info["engine_rpm"])
	gear_display = int(dt_info["gear"])
	var i_ratio := float(dt_info["i"])
	var t_engine := float(dt_info["t_engine"])
	var slipping: bool = dt_info["clutch_slipping"]
	var n_driven := spec.driven_wheel_count()
	var i_eng_wheel := 0.0
	if not slipping:
		i_eng_wheel = spec.engine_inertia * i_ratio * i_ratio / float(n_driven)

	var delta_cmd := steer_s * spec.steer_max
	var mu_lim := spec.mu_asphalt
	var ap_lim := 0.14
	if forced_surface != &"":
		var sdef: Dictionary = PartDatabase.get_surface(forced_surface)
		mu_lim = spec.mu_for(forced_surface)
		ap_lim = float(sdef.get("ap", 0.14))
	var v2 := maxf(speed_ms * speed_ms, 0.25)
	var dlim := minf(spec.steer_max, atan(spec.wheelbase_m * mu_lim * spec.gravity / v2) + ap_lim)
	delta_cmd = clampf(delta_cmd, -dlim, dlim)

	var abs_hit := false
	var tcs_hit := false
	var xs: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var xdots: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var normals: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	var contacts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var space := state.get_space_state()

	for i in 4:
		var strut_world := xform * spec.strut_local[i]
		var ray_dir := -up
		var L0 := spec.L0_at(i)
		var ray_len := L0 + spec.wheel_radius
		var query := PhysicsRayQueryParameters3D.create(strut_world, strut_world + ray_dir * ray_len)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		query.hit_from_inside = true
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			on_ground[i] = false
			xs[i] = 0.0
			xdots[i] = 0.0
			wheel_visual_y[i] = spec.strut_local[i].y - ray_len + spec.wheel_radius
			continue
		on_ground[i] = true
		var dist := strut_world.distance_to(hit.position)
		xs[i] = L0 - (dist - spec.wheel_radius)
		xs[i] = maxf(xs[i], 0.0)
		if first_frame:
			xdots[i] = 0.0
		else:
			xdots[i] = (xs[i] - compression_prev[i]) / dt
		normals[i] = hit.normal.normalized()
		contacts[i] = hit.position
		hit_pos[i] = hit.position
		surface_at[i] = _surface_at(hit.position)
		wheel_visual_y[i] = spec.strut_local[i].y - (dist - spec.wheel_radius)

	for i in 4:
		compression[i] = xs[i]
		if not on_ground[i]:
			fz[i] = 0.0
			continue
		var opp := i + 1 if i % 2 == 0 else i - 1
		var x_opp := xs[opp] if on_ground[opp] else xs[i]
		var compressing := xdots[i] > 0.0
		var c := spec.c_at(i, compressing)
		var k := spec.k_at(i)
		var f := k * xs[i] + c * xdots[i] + spec.arb_at(i) * (xs[i] - x_opp)
		var bump := spec.bump_k * maxf(0.0, xs[i] - spec.x_max_at(i))
		f += bump
		fz[i] = maxf(f, 0.0)

	for i in 4:
		steer_angle[i] = 0.0
		if spec.is_front(i):
			steer_angle[i] = _ackermann(delta_cmd, spec.hub_local[i].x)
		var share := spec.drive_share(i)
		var t_drive := t_engine * i_ratio * spec.drivetrain_eff * share
		var t_br := br * (spec.brake_front if spec.is_front(i) else spec.brake_rear)
		var use_abs := assists and not (hand and not spec.is_front(i))
		if hand and not spec.is_front(i):
			t_br += spec.handbrake_torque
		var i_w := spec.wheel_inertia + (i_eng_wheel if share > 0.0 else 0.0)
		if not on_ground[i]:
			var air := TireModel.step_airborne(omega[i], i_w, dt, t_drive, t_br)
			omega[i] = float(air["omega"])
			fx[i] = 0.0
			fy[i] = 0.0
			kappa[i] = 0.0
			continue
		var nrm: Vector3 = normals[i]
		var contact: Vector3 = contacts[i]
		var vel_pt := state.linear_velocity + state.angular_velocity.cross(contact - com_world)
		# steer > 0 is a right turn; rotation about +Y is left-positive.
		var wf := fwd.rotated(up, -steer_angle[i])
		var wr := right.rotated(up, -steer_angle[i])
		wf = (wf - nrm * wf.dot(nrm))
		wr = (wr - nrm * wr.dot(nrm))
		if wf.length() < 1e-4 or wr.length() < 1e-4:
			continue
		wf = wf.normalized()
		wr = wr.normalized()
		var vx := vel_pt.dot(wf)
		var vy := vel_pt.dot(wr)
		var surf_name := surface_at[i]
		var surf := PartDatabase.get_surface(surf_name)
		var mu0 := spec.mu_for(surf_name)
		var tr := TireModel.step_grounded(
			omega[i], vx, vy, spec.wheel_radius, i_w, dt, fz[i], mu0, spec.crr, surf, t_drive, t_br, use_abs, assists, speed_abs
		)
		omega[i] = float(tr["omega"])
		fx[i] = float(tr["fx"])
		fy[i] = float(tr["fy"])
		kappa[i] = float(tr["kappa"])
		slip_y[i] = float(tr["sy"])
		wheel_locked[i] = bool(tr["locked"])
		var t_br_act := float(tr.get("t_brake_act", t_br))
		var t_dr_act := float(tr.get("t_drive_act", t_drive))
		if t_br > 1.0 and t_br_act < 0.98 * t_br:
			abs_hit = true
		if t_drive > 1.0 and t_dr_act < 0.98 * t_drive:
			tcs_hit = true
		var force := nrm * fz[i] + wf * fx[i] + wr * fy[i]
		_apply_world_force(state, force, contact, com_world)

	var v := state.linear_velocity
	var f_drag := -0.5 * spec.air_density * spec.cd_a * v.length() * v
	state.apply_central_force(f_drag)
	var v2a := v.length_squared()
	var f_down := 0.5 * spec.air_density * spec.cl_a * v2a
	if f_down > 0.0:
		var down := -Vector3.UP * f_down
		var front_mid := xform * Vector3(0, 0, -spec.wheelbase_m * 0.5)
		var rear_mid := xform * Vector3(0, 0, spec.wheelbase_m * 0.5)
		_apply_world_force(state, down * spec.cl_front_share, front_mid, com_world)
		_apply_world_force(state, down * (1.0 - spec.cl_front_share), rear_mid, com_world)

	if abs_hit:
		abs_hold = 0.2
	else:
		abs_hold = maxf(0.0, abs_hold - dt)
	if tcs_hit:
		tcs_hold = 0.2
	else:
		tcs_hold = maxf(0.0, tcs_hold - dt)
	abs_active = abs_hold > 0.0
	tcs_active = tcs_hold > 0.0

	for i in 4:
		compression_prev[i] = compression[i]
	first_frame = false
	_emit_tel()


func _ackermann(delta: float, x_j: float) -> float:
	var t := tan(delta)
	var den := spec.wheelbase_m - x_j * t
	if absf(den) < 1e-4:
		return delta
	return atan(spec.wheelbase_m * t / den)


func _apply_world_force(state: PhysicsDirectBodyState3D, force: Vector3, world_pos: Vector3, com_world: Vector3) -> void:
	state.apply_central_force(force)
	state.apply_torque((world_pos - com_world).cross(force))


func _smooth_input(dt: float) -> void:
	var th_t := 0.0
	var br_t := 0.0
	var st_t := 0.0
	if test_mode:
		th_t = test_throttle
		br_t = test_brake
		st_t = test_steer
	else:
		th_t = Input.get_action_strength("throttle")
		br_t = Input.get_action_strength("brake_reverse")
		st_t = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
		if drivetrain.in_reverse:
			var tmp := th_t
			th_t = br_t
			br_t = tmp
	throttle_s = move_toward(throttle_s, th_t, dt / (0.15 if th_t > throttle_s else 0.10))
	brake_s = move_toward(brake_s, br_t, dt / (0.15 if br_t > brake_s else 0.10))
	var srate := 0.25 if absf(st_t) >= absf(steer_s) - 0.001 else 0.20
	steer_s = move_toward(steer_s, st_t, dt / srate)


func _surface_at(pos: Vector3) -> StringName:
	if forced_surface != &"":
		return forced_surface
	var maps := get_tree().get_nodes_in_group("test_map")
	if maps.size() > 0 and maps[0].has_method("get_surface_at"):
		return maps[0].get_surface_at(pos)
	return &"asphalt"


func _emit_tel() -> void:
	telemetry.emit({
		"speed_kmh": speed_kmh(),
		"rpm": engine_rpm,
		"gear": gear_display,
		"fz": fz.duplicate(),
		"kappa": kappa.duplicate(),
		"compression": compression.duplicate(),
		"surface": surface_at.duplicate(),
		"ax": accel_long / spec.gravity,
		"ay": accel_lat / spec.gravity,
		"az": accel_vert,
		"roll_deg": rad_to_deg(roll_rad),
		"abs": abs_active,
		"tcs": tcs_active,
		"locked": wheel_locked.duplicate(),
		"on_ground": on_ground.duplicate(),
	})


func all_wheels_off_asphalt() -> bool:
	for i in 4:
		if on_ground[i] and surface_at[i] == &"asphalt":
			return false
	return true


func fz_sum() -> float:
	return fz[0] + fz[1] + fz[2] + fz[3]
