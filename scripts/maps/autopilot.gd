class_name Autopilot
extends RefCounted

var enabled: bool = false
var center: TrackGeometry
var s: float = 0.0
var inited: bool = false


func reset_at(pos: Vector3) -> void:
	if center == null:
		return
	s = center.closest_s(pos)
	inited = true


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
	var spd := maxf(veh.linear_velocity.length(), 0.35)
	var la := clampf(7.0 + 0.28 * spd, 8.0, 18.0)
	var aim: Vector3
	if absf(cte) > 5.0:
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
	var steer := clampf(1.05 * heading + 0.08 * cte, -1.0, 1.0)
	var v_max := _speed_cap(s, spec)
	if absf(cte) > 4.0:
		v_max = minf(v_max, 10.0)
	if absf(cte) > 6.0:
		v_max = minf(v_max, 6.0)
	if absf(heading) > 0.55:
		v_max = minf(v_max, 12.0)
	var throttle := 0.0
	var brake := 0.0
	if spd > v_max + 0.6:
		brake = clampf((spd - v_max) / 8.0, 0.1, 0.9)
		throttle = 0.0
	else:
		throttle = clampf((v_max - spd) / 6.5, 0.12, 0.95)
		if absf(heading) > 0.45:
			throttle = minf(throttle, 0.28)
	veh.set_test_input(throttle, brake, steer, false)


func _speed_cap(s0: float, spec: VehicleSpec) -> float:
	var mu := spec.mu_asphalt * 0.50 * pow(spec.mu_asphalt / 1.10, 0.40)
	var a_brake := 6.4 * spec.mu_asphalt
	var v_cap := 30.0
	var ds := 0.0
	while ds <= 180.0:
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
