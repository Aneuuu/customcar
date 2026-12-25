class_name Drivetrain
extends RefCounted

var gear: int = 1
var shift_timer: float = 0.0
var engine_rpm: float = 800.0
var clutch_slipping: bool = false
var in_reverse: bool = false


func reset(spec: VehicleSpec) -> void:
	gear = 1
	shift_timer = 0.0
	engine_rpm = spec.idle_rpm
	clutch_slipping = false
	in_reverse = false


func current_i(spec: VehicleSpec) -> float:
	if in_reverse:
		return spec.gear_ratio(-1)
	return spec.gear_ratio(gear)


func step(
	spec: VehicleSpec,
	dt: float,
	throttle_raw: float,
	brake_held: bool,
	speed: float,
	driven_omega_avg: float,
	forward_pedal: float = -1.0,
	reverse_pedal: float = -1.0
) -> Dictionary:
	var fwd := forward_pedal if forward_pedal >= 0.0 else throttle_raw
	var rev := reverse_pedal if reverse_pedal >= 0.0 else (1.0 if brake_held else 0.0)
	if speed < 0.5 and rev > 0.35 and fwd < 0.05:
		in_reverse = true
		gear = 1
	if in_reverse and fwd > 0.15:
		in_reverse = false
		gear = 1

	if shift_timer > 0.0:
		shift_timer = maxf(0.0, shift_timer - dt)

	var i := current_i(spec)
	var n_wheel := driven_omega_avg * absf(i) * 60.0 / TAU
	var launch := throttle_raw * spec.launch_rpm
	clutch_slipping = n_wheel < launch
	engine_rpm = maxf(n_wheel, spec.idle_rpm)
	engine_rpm = maxf(engine_rpm, launch)
	if engine_rpm > spec.redline_rpm:
		engine_rpm = spec.redline_rpm

	var thr := throttle_raw
	if shift_timer > 0.0:
		thr = 0.0
	if engine_rpm >= spec.redline_rpm - 1.0:
		thr = 0.0
	if spec.speed_limit_ms > 0.0 and not in_reverse:
		var vlim := spec.speed_limit_ms
		var v := absf(speed)
		if v >= vlim:
			thr = 0.0
		elif v > vlim - 0.2:
			thr *= inverse_lerp(vlim, vlim - 0.2, v)

	var t_eng := 0.0
	if clutch_slipping:
		t_eng = thr * spec.torque_at_rpm(engine_rpm)
	else:
		t_eng = thr * spec.torque_at_rpm(engine_rpm) - (1.0 - thr) * spec.drag_torque(engine_rpm)

	if not in_reverse:
		_autoshift(spec, dt, throttle_raw, speed)

	return {
		"engine_rpm": engine_rpm,
		"gear": -1 if in_reverse else gear,
		"i": current_i(spec),
		"t_engine": t_eng,
		"clutch_slipping": clutch_slipping,
		"shifting": shift_timer > 0.0,
	}


func _autoshift(spec: VehicleSpec, _dt: float, throttle: float, speed: float) -> void:
	if shift_timer > 0.0 or spec.gears.is_empty():
		return
	var n_up := lerpf(0.50, 0.97, throttle) * spec.redline_rpm
	var r := spec.wheel_radius
	var n_spd := func(g: int) -> float:
		return (speed / r) * absf(spec.gear_ratio(g)) * 60.0 / TAU
	if gear < spec.gears.size() and n_spd.call(gear) >= n_up:
		gear += 1
		shift_timer = JsonUtil.v(PartDatabase.constants, "shift_time_s", 0.25)
		return
	if gear > 1:
		var n_after: float = float(n_spd.call(gear - 1))
		if n_after < 0.75 * n_up and n_after < spec.redline_rpm * 0.96:
			gear -= 1
			shift_timer = JsonUtil.v(PartDatabase.constants, "shift_time_s", 0.25)
