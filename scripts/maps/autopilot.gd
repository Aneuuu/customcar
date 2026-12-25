class_name Autopilot
extends RefCounted

var enabled: bool = false
var center: TrackGeometry
var s: float = 0.0
var inited: bool = false
var last_cte: float = 0.0
var last_heading: float = 0.0
var last_v_max: float = 0.0


func reset_at(pos: Vector3) -> void:
	if center == null:
		return
	s = center.closest_s(pos)
	inited = true
	last_cte = 0.0
	last_heading = 0.0


func drive(veh: VehicleController, spec: VehicleSpec) -> void:
	if not enabled or veh == null or center == null:
		return
	var pos := veh.global_position
	if not inited:
		reset_at(pos)
	var here: Dictionary = TrackGeometry.sample_at(center, s)
	var hpos: Vector3 = here["pos"]
	var hf: Vector3 = here["fwd"]
	var hr: Vector3 = here["right"]
	hpos.y = 0.0
	hf.y = 0.0
	hr.y = 0.0
	if hf.length() < 1e-4 or hr.length() < 1e-4:
		return
	hf = hf.normalized()
	hr = hr.normalized()
	var flat := Vector3(pos.x, 0.0, pos.z)
	var cte := hr.dot(flat - hpos)
	if absf(cte) <= 7.0:
		s = center.closest_s(pos, s, 40.0, 6.0)
		here = TrackGeometry.sample_at(center, s)
		hpos = here["pos"]
		hf = here["fwd"]
		hr = here["right"]
		hpos.y = 0.0
		hf.y = 0.0
		hr.y = 0.0
		hf = hf.normalized()
		hr = hr.normalized()
		cte = hr.dot(flat - hpos)
	last_cte = cte
	var spd := maxf(veh.linear_velocity.length(), 0.35)
	var la := clampf(0.48 * spd, 10.0, 24.0)
	var kappa := _curvature(s + 5.0)
	var aim: Vector3
	if absf(cte) > 4.5:
		aim = hpos - flat
	else:
		var target: Dictionary = TrackGeometry.sample_at(center, s + la)
		aim = target["pos"] - flat
	aim.y = 0.0
	if aim.length() < 0.15:
		aim = hf
	else:
		aim = aim.normalized()
	var fwd := -veh.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 1e-4:
		fwd = hf
	else:
		fwd = fwd.normalized()
	var heading := atan2(fwd.cross(aim).y, fwd.dot(aim))
	last_heading = heading
	var steer_ff := clampf(atan(spec.wheelbase_m * kappa) / maxf(spec.steer_max, 0.25), -1.0, 1.0)
	var steer_cte := atan(2.0 * cte / maxf(spd, 5.0))
	# Terms are left-positive (cte > 0 means left of centre); vehicle steer is right-positive.
	var steer := clampf(-(steer_ff + 0.95 * heading - steer_cte), -1.0, 1.0)
	var v_max := _speed_cap(s, spec)
	if absf(cte) > 3.0:
		v_max *= 0.90
	if absf(cte) > 5.0:
		v_max = minf(v_max, 14.0)
	if absf(cte) > 7.0:
		v_max = minf(v_max, 8.0)
	last_v_max = v_max
	var throttle := 0.0
	var brake := 0.0
	if spd > v_max + 0.4:
		brake = clampf((spd - v_max) / 7.0, 0.12, 0.95)
		throttle = 0.0
	else:
		throttle = clampf((v_max - spd) / 5.5, 0.14, 0.98)
		if absf(heading) > 0.70:
			throttle = minf(throttle, 0.42)
		if absf(cte) > 5.0:
			throttle = minf(throttle, 0.35)
	veh.set_test_input(throttle, brake, steer, false)


func _curvature(s0: float) -> float:
	var ds := 6.0
	var p1: Dictionary = TrackGeometry.sample_at(center, s0)
	var p2: Dictionary = TrackGeometry.sample_at(center, s0 + ds)
	var f1: Vector3 = p1["fwd"]
	var f2: Vector3 = p2["fwd"]
	f1.y = 0.0
	f2.y = 0.0
	if f1.length() < 1e-4 or f2.length() < 1e-4:
		return 0.0
	f1 = f1.normalized()
	f2 = f2.normalized()
	return atan2(f1.cross(f2).y, f1.dot(f2)) / ds


func _speed_cap(s0: float, spec: VehicleSpec) -> float:
	var mu := spec.mu_asphalt * 0.50
	var a_brake := 5.0 * spec.mu_asphalt
	var v_cap := 34.0
	var ds := 0.0
	while ds <= 240.0:
		var p1: Dictionary = TrackGeometry.sample_at(center, s0 + ds)
		var p2: Dictionary = TrackGeometry.sample_at(center, s0 + ds + 8.0)
		var f1: Vector3 = p1["fwd"]
		var f2: Vector3 = p2["fwd"]
		f1.y = 0.0
		f2.y = 0.0
		if f1.length() > 1e-4 and f2.length() > 1e-4:
			f1 = f1.normalized()
			f2 = f2.normalized()
			var dpsi := absf(atan2(f1.cross(f2).y, f1.dot(f2)))
			var R := 8.0 / maxf(dpsi, 1e-4)
			var v_c := sqrt(mu * spec.gravity * maxf(R, 14.0))
			var v_allow := sqrt(v_c * v_c + 2.0 * a_brake * ds)
			v_cap = minf(v_cap, v_allow)
		ds += 6.0
	return maxf(v_cap, 8.0)
