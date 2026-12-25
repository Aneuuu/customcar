class_name TireModel
extends RefCounted


static func magic_force(rho: float, mu: float, fz: float, c_shape: float) -> float:
	var b := tan(PI / (2.0 * c_shape))
	return mu * fz * sin(c_shape * atan(b * rho))


static func load_mu(mu0: float, fz: float, ref_n: float = 3500.0) -> float:
	return mu0 * clampf(1.0 - 0.10 * (fz / ref_n - 1.0), 0.6, 1.15)


static func step_grounded(
	omega: float,
	vx: float,
	vy: float,
	radius: float,
	inertia: float,
	dt: float,
	fz: float,
	mu0: float,
	crr: float,
	surf: Dictionary,
	t_drive: float,
	t_brake: float,
	abs_on: bool,
	tcs_on: bool,
	speed: float
) -> Dictionary:
	var kp := float(surf.get("kp", 0.10))
	var ap := float(surf.get("ap", 0.14))
	var c_shape := float(surf.get("C", 1.35))
	var rr_mult := float(surf.get("rr_mult", 1.0))
	var vd := maxf(absf(vx), 3.0)
	var kappa := (omega * radius - vx) / vd
	var sx := kappa / kp
	var sy := (vy / vd) / ap
	var rho := maxf(sqrt(sx * sx + sy * sy), 1e-4)
	var mu := load_mu(mu0, fz)
	var f_magic := magic_force(rho, mu, fz, c_shape)
	var g_mf := f_magic / rho
	var a_term := inertia / dt + radius * radius * g_mf / (kp * vd)
	var omega_star := (inertia * omega / dt + t_drive + radius * g_mf * vx / (kp * vd)) / a_term
	var lat_term := sqrt(maxf(0.1, 1.0 - minf(sy * sy, 1.0)))
	var t_drive_act := t_drive
	if tcs_on and t_drive > 0.0:
		var k_max := 0.60 * kp * lat_term
		var w_max := (vx + k_max * vd) / radius
		if omega_star > w_max:
			t_drive_act = w_max * a_term - inertia * omega / dt - radius * g_mf * vx / (kp * vd)
			t_drive_act = maxf(t_drive_act, 0.0)
			omega_star = w_max
	var t_res := t_brake + crr * rr_mult * fz * radius
	var omega_new := move_toward(omega_star, 0.0, t_res / a_term)
	var t_brake_act := t_brake
	if abs_on and t_brake > 0.0 and speed > 1.5:
		var k_min := -0.90 * kp * lat_term
		var w_min := (vx + k_min * vd) / radius
		if omega_new < w_min:
			var t_res_act := (omega_star - w_min) * a_term
			t_brake_act = maxf(t_res_act - crr * rr_mult * fz * radius, 0.0)
			omega_new = w_min
	var fx := g_mf * (omega_new * radius - vx) / (vd * kp)
	var fy := -g_mf * sy
	var f_cap := mu * fz
	var f_xy := Vector2(fx, fy)
	if f_xy.length() > f_cap and f_xy.length() > 1e-6:
		f_xy = f_xy.normalized() * f_cap
		fx = f_xy.x
		fy = f_xy.y
	return {
		"omega": omega_new,
		"fx": fx,
		"fy": fy,
		"kappa": (omega_new * radius - vx) / vd,
		"sy": sy,
		"rho": rho,
		"mu": mu,
		"locked": absf(omega_new) < 0.4 and absf(vx) > 2.0 and t_brake > 1.0,
		"t_drive_act": t_drive_act,
		"t_brake_act": t_brake_act,
	}


static func step_airborne(omega: float, inertia: float, dt: float, t_drive: float, t_brake: float) -> Dictionary:
	var a_term := inertia / dt
	var omega_star := (inertia * omega / dt + t_drive) / a_term
	var omega_new := move_toward(omega_star, 0.0, t_brake / a_term)
	return {
		"omega": omega_new,
		"fx": 0.0,
		"fy": 0.0,
		"kappa": 0.0,
		"sy": 0.0,
		"rho": 0.0,
		"mu": 0.0,
		"locked": false,
	}
