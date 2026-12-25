class_name VehicleSpec
extends RefCounted

var build: Dictionary = {}
var platform_id: String = ""
var errors: PackedStringArray = []

var curb_mass_kg: float = 0.0
var mass_kg: float = 0.0
var rest_mass_kg: float = 0.0
var engine_mass_kg: float = 0.0
var wheel_mass_kg: float = 0.0
var body_delta_kg: float = 0.0
var driver_mass_kg: float = 75.0

var front_share: float = 0.5
var curb_front_share: float = 0.5
var com_local: Vector3 = Vector3.ZERO
var inertia: Vector3 = Vector3.ONE
var wheelbase_m: float = 2.5
var track_front_m: float = 1.5
var track_rear_m: float = 1.5
var length_m: float = 4.2
var width_m: float = 1.8
var height_m: float = 1.4
var steer_max: float = 0.5
var drive_front: float = 0.0
var drive_rear: float = 1.0
var arb_front: float = 0.0
var arb_rear: float = 0.0

var peak_power_kw: float = 0.0
var peak_torque_nm: float = 0.0
var redline_rpm: float = 7000.0
var idle_rpm: float = 750.0
var launch_rpm: float = 3000.0
var drag_a_nm: float = 14.0
var drag_b_nm_per_rpm: float = 0.004
var engine_inertia: float = 0.15
var speed_limit_ms: float = 0.0
var torque_curve: Array = []
var gears: Array[float] = []
var reverse_gear: float = 3.5
var final_drive: Array[float] = []
var final_drive_reverse: float = 4.1
var drivetrain_eff: float = 0.9

var wheel_radius: float = 0.32
var tire_mass: float = 10.4
var rim_mass: float = 9.0
var mu_asphalt: float = 1.1
var mu_gravel: float = 0.52
var mu_dirt: float = 0.45
var crr: float = 0.01
var tire_size: String = "215/40R18"
var tire_model_path: String = ""
var rim_model_path: String = ""

var k_front: float = 25000.0
var k_rear: float = 23000.0
var zeta_bump: float = 0.25
var zeta_rebound: float = 0.40
var drop_m: float = 0.0
var travel_remain_m: float = 0.08
var c_bump_front: float = 0.0
var c_reb_front: float = 0.0
var c_bump_rear: float = 0.0
var c_reb_rear: float = 0.0
var fz_ref_front: float = 0.0
var fz_ref_rear: float = 0.0
var L0_front: float = 0.30
var L0_rear: float = 0.30
var x_max_front: float = 0.1
var x_max_rear: float = 0.1
var strut_height: float = 0.30
var bump_k: float = 150000.0

var cd_a: float = 0.55
var cl_a: float = 0.0
var cl_front_share: float = 0.5
var air_density: float = 1.225
var gravity: float = 9.81

var hub_local: Array[Vector3] = []
var strut_local: Array[Vector3] = []
var engine_local: Vector3 = Vector3.ZERO
var wheel_inertia: float = 1.0
var brake_front: float = 2600.0
var brake_rear: float = 1300.0
var handbrake_torque: float = 2500.0
var collision_size: Vector3 = Vector3(1.8, 1.0, 4.2)
var collision_offset: Vector3 = Vector3(0, 0.2, 0)
var power_weight_kw_per_t: float = 0.0
var cross_platform_engine: bool = false
var display_name: String = ""
var stage: int = 0
var platform_name: String = ""
var engine_name: String = ""
var tire_name: String = ""
var susp_name: String = ""
var body_name: String = ""
var show_rear_seats: bool = true
var show_light_panel: bool = false
var show_aero: bool = false
var shell_model: String = ""
var platform_model: String = ""
var engine_model: String = ""
var susp_model: String = ""
var splitter_model: String = ""
var wing_model: String = ""
var panel_model: String = ""
var steering_model: String = "res://assets/models/steering/steering_plain.glb"
var qualities: Dictionary = {}

const WHEEL_FL := 0
const WHEEL_FR := 1
const WHEEL_RL := 2
const WHEEL_RR := 3


static func from_build(db: Node, build_in: Dictionary) -> VehicleSpec:
	var spec := VehicleSpec.new()
	spec._build(db, build_in)
	return spec


func is_front(i: int) -> bool:
	return i < 2


func is_left(i: int) -> bool:
	return i == 0 or i == 2


func drive_share(i: int) -> float:
	if is_front(i):
		return drive_front * 0.5
	return drive_rear * 0.5


func driven_wheel_count() -> int:
	var n := 0
	for i in 4:
		if drive_share(i) > 1e-6:
			n += 1
	return maxi(n, 1)


func k_at(i: int) -> float:
	return k_front if is_front(i) else k_rear


func c_at(i: int, compressing: bool) -> float:
	if is_front(i):
		return c_bump_front if compressing else c_reb_front
	return c_bump_rear if compressing else c_reb_rear


func arb_at(i: int) -> float:
	return arb_front if is_front(i) else arb_rear


func L0_at(i: int) -> float:
	return L0_front if is_front(i) else L0_rear


func x_max_at(i: int) -> float:
	return x_max_front if is_front(i) else x_max_rear


func fz_ref_at(i: int) -> float:
	return fz_ref_front if is_front(i) else fz_ref_rear


func mu_for(surface: StringName) -> float:
	match String(surface):
		"gravel":
			return mu_gravel
		"dirt":
			return mu_dirt
		"asphalt":
			return mu_asphalt
		_:
			return mu_asphalt


func gear_ratio(gear: int) -> float:
	if gear < 0:
		return -reverse_gear * final_drive_reverse
	if gear <= 0 or gear > gears.size():
		return 0.0
	return gears[gear - 1] * final_drive[mini(gear - 1, final_drive.size() - 1)]


func torque_at_rpm(rpm: float) -> float:
	if torque_curve.is_empty():
		return 0.0
	var n := clampf(rpm, float(torque_curve[0][0]), float(torque_curve[torque_curve.size() - 1][0]))
	for i in range(torque_curve.size() - 1):
		var a: Array = torque_curve[i]
		var b: Array = torque_curve[i + 1]
		if n <= float(b[0]):
			var t := inverse_lerp(float(a[0]), float(b[0]), n)
			return lerpf(float(a[1]), float(b[1]), t)
	return float(torque_curve[torque_curve.size() - 1][1])


func drag_torque(rpm: float) -> float:
	return drag_a_nm + drag_b_nm_per_rpm * rpm


func snapshot_id() -> String:
	return "%s|%s|%s|%s|%s" % [platform_id, build.get("engine", ""), build.get("tires", ""), build.get("suspension", ""), build.get("body", "")]


func summary_line() -> String:
	return "%s · %s · %s · %s · %s" % [platform_name, engine_name, tire_name, susp_name, body_name]


func rolling_radius_from_size(size: String) -> float:
	# 235/40R18
	var parts := size.split("/")
	if parts.size() < 2:
		return 0.32
	var w := float(parts[0])
	var rest := parts[1]
	var r_idx := rest.find("R")
	if r_idx < 0:
		r_idx = rest.find("r")
	if r_idx < 0:
		return 0.32
	var aspect := float(rest.substr(0, r_idx)) / 100.0
	var rim_in := float(rest.substr(r_idx + 1))
	return (rim_in * 25.4 + 2.0 * w * aspect) / 2000.0


func _build(db: Node, build_in: Dictionary) -> void:
	build = build_in.duplicate(true)
	var verr: PackedStringArray = db.validate_build(build)
	errors = verr
	gravity = JsonUtil.v(db.constants, "gravity", 9.81)
	air_density = JsonUtil.v(db.constants, "air_density", 1.225)
	driver_mass_kg = JsonUtil.v(db.constants, "driver_mass_kg", 75.0)
	var driver_half := JsonUtil.v(db.constants, "driver_half_mass_kg", 37.5)
	rim_mass = JsonUtil.v(db.constants, "rim_mass_kg", 9.0)
	strut_height = JsonUtil.v(db.constants, "strut_height_m", 0.30)
	bump_k = JsonUtil.v(db.constants, "bump_stop_n_m", 150000.0)
	drivetrain_eff = JsonUtil.v(db.constants, "drivetrain_efficiency", 0.90)
	var i_factor := JsonUtil.v(db.constants, "wheel_inertia_factor", 0.75)
	brake_front = JsonUtil.v(db.constants, "brake_torque_front_nm", 2600.0)
	brake_rear = JsonUtil.v(db.constants, "brake_torque_rear_nm", 1300.0)
	handbrake_torque = JsonUtil.v(db.constants, "handbrake_torque_nm", 2500.0)

	var plat: Dictionary = db.get_part(str(build.get("platform", "")))
	var eng: Dictionary = db.get_part(str(build.get("engine", "")))
	var tire: Dictionary = db.get_part(str(build.get("tires", "")))
	var susp: Dictionary = db.get_part(str(build.get("suspension", "")))
	var body: Dictionary = db.get_part(str(build.get("body", "")))
	if plat.is_empty() or eng.is_empty() or tire.is_empty() or susp.is_empty() or body.is_empty():
		errors.append("incomplete build")
		return

	platform_id = str(plat.get("id", ""))
	platform_name = str(plat.get("display_name", platform_id))
	engine_name = str(eng.get("display_name", ""))
	tire_name = str(tire.get("display_name", ""))
	susp_name = str(susp.get("display_name", ""))
	body_name = str(body.get("display_name", ""))
	stage = db.build_tier(build)
	display_name = platform_name

	var ps: Dictionary = plat.get("spec", {})
	var es: Dictionary = eng.get("spec", {})
	var ts: Dictionary = tire.get("spec", {})
	var ss: Dictionary = susp.get("spec", {})
	var bs: Dictionary = body.get("spec", {})

	platform_model = str(plat.get("model", ""))
	engine_model = str(eng.get("model", ""))
	shell_model = str(ps.get("shell_model", ""))
	susp_model = str(susp.get("model", ""))
	panel_model = str(body.get("model", ""))
	show_rear_seats = bool(bs.get("show_rear_seats", true))
	show_light_panel = bool(bs.get("show_light_panel", false))
	show_aero = bool(bs.get("show_aero", false))
	splitter_model = str(bs.get("splitter_model", "res://assets/models/aero/aero_splitter.glb"))
	wing_model = str(bs.get("wing_model", "res://assets/models/aero/aero_wing.glb"))

	wheelbase_m = JsonUtil.v(ps, "wheelbase_m")
	track_front_m = JsonUtil.v(ps, "track_front_m")
	track_rear_m = JsonUtil.v(ps, "track_rear_m")
	length_m = JsonUtil.v(ps, "length_m")
	width_m = JsonUtil.v(ps, "width_m")
	height_m = JsonUtil.v(ps, "height_m")
	steer_max = deg_to_rad(JsonUtil.v(ps, "steer_max_deg"))
	drive_front = JsonUtil.v(ps, "drive_front")
	drive_rear = JsonUtil.v(ps, "drive_rear")
	arb_front = JsonUtil.v(ps, "arb_front_n_m")
	arb_rear = JsonUtil.v(ps, "arb_rear_n_m")
	var stock_front := JsonUtil.v(ps, "front_axle_share")
	var official_curb := JsonUtil.v(ps, "mass_curb_kg")
	var com_h := JsonUtil.v(ps, "com_height_m")
	var el: Dictionary = ps.get("engine_local", {})
	engine_local = Vector3(float(el.get("x", 0.0)), float(el.get("y", 0.16)), float(el.get("z", -1.1)))

	var stock: Dictionary = ps.get("stock", {})
	var stock_eng: Dictionary = db.get_part(str(stock.get("engine", "")))
	var stock_tire: Dictionary = db.get_part(str(stock.get("tires", "")))
	cross_platform_engine = str(eng.get("id", "")) != str(stock.get("engine", ""))

	var stock_tire_spec: Dictionary = stock_tire.get("spec", {})
	var stock_tire_mass := JsonUtil.v(stock_tire_spec, "mass_kg", 10.4)
	var stock_eng_mass := JsonUtil.v(stock_eng.get("spec", {}), "mass_kg", 180.0)
	engine_mass_kg = JsonUtil.v(es, "mass_kg")
	tire_mass = JsonUtil.v(ts, "mass_kg")
	rest_mass_kg = official_curb - stock_eng_mass - 4.0 * (stock_tire_mass + rim_mass)
	cd_a = JsonUtil.v(ps, "cd") * JsonUtil.v(ps, "frontal_area_m2")
	cl_a = 0.0
	cl_front_share = 0.5
	var fx := _effects(body.get("effects", []), {
		"mass.delta_kg": 0.0,
		"aero.cd_a_m2": cd_a,
		"aero.cl_a_m2": 0.0,
		"aero.cl_front_share": 0.5,
	})
	body_delta_kg = JsonUtil.v(bs, "mass_delta_kg")
	if not body.get("effects", []).is_empty():
		body_delta_kg = float(fx.get("mass.delta_kg", body_delta_kg))
	cd_a = float(fx.get("aero.cd_a_m2", cd_a))
	cl_a = float(fx.get("aero.cl_a_m2", cl_a))
	cl_front_share = float(fx.get("aero.cl_front_share", cl_front_share))

	wheel_mass_kg = 4.0 * (tire_mass + rim_mass)
	curb_mass_kg = rest_mass_kg + engine_mass_kg + wheel_mass_kg + body_delta_kg
	mass_kg = curb_mass_kg + driver_mass_kg

	peak_power_kw = JsonUtil.v(es, "peak_power_kw")
	peak_torque_nm = JsonUtil.v(es, "peak_torque_nm")
	redline_rpm = JsonUtil.v(es, "redline_rpm")
	idle_rpm = JsonUtil.v(es, "idle_rpm", 750.0)
	launch_rpm = JsonUtil.v(es, "launch_rpm", 3000.0)
	drag_a_nm = JsonUtil.v(es, "drag_a_nm", 14.0)
	drag_b_nm_per_rpm = JsonUtil.v(es, "drag_b_nm_per_rpm", 0.004)
	engine_inertia = JsonUtil.v(es, "inertia_kg_m2", 0.15)
	var lim_kmh := JsonUtil.v(es, "speed_limit_kmh", 0.0)
	speed_limit_ms = 0.0 if lim_kmh <= 0.0 else lim_kmh / 3.6
	var curve_item: Variant = es.get("torque_curve", {})
	torque_curve = curve_item.get("v", []) if typeof(curve_item) == TYPE_DICTIONARY else []

	var tr_id := str(es.get("transmission_ref", ""))
	var tr: Dictionary = db.transmissions.get(tr_id, {})
	gears = JsonUtil.numbered_list(tr.get("gears", {}))
	reverse_gear = JsonUtil.v(tr, "reverse") if tr.has("reverse") else 3.5
	if typeof(tr.get("reverse", null)) == TYPE_DICTIONARY:
		reverse_gear = float(tr["reverse"]["v"])
	final_drive = JsonUtil.numbered_list(tr.get("final_drive", {}))
	final_drive_reverse = JsonUtil.v(tr, "final_drive_reverse") if tr.has("final_drive_reverse") else (final_drive[0] if not final_drive.is_empty() else 4.1)

	var models: Dictionary = ts.get("models_by_platform", {})
	tire_model_path = str(models.get(platform_id, models.get("default", tire.get("model", ""))))
	rim_model_path = str(ts.get("rim_model", "res://assets/models/rims/rim_18.glb"))
	var sizes: Dictionary = ts.get("size_by_platform", {})
	tire_size = str(sizes.get(platform_id, "235/40R18"))
	wheel_radius = rolling_radius_from_size(tire_size)
	mu_asphalt = JsonUtil.v(ts, "mu_asphalt")
	mu_gravel = JsonUtil.v(ts, "mu_gravel")
	mu_dirt = JsonUtil.v(ts, "mu_dirt")
	crr = JsonUtil.v(ts, "rolling_resistance")
	wheel_inertia = i_factor * (tire_mass + rim_mass) * wheel_radius * wheel_radius

	zeta_bump = JsonUtil.v(ss, "zeta_bump")
	zeta_rebound = JsonUtil.v(ss, "zeta_rebound")
	drop_m = JsonUtil.v(ss, "drop_m")
	travel_remain_m = JsonUtil.v(ss, "travel_remain_m", 0.08)
	var kmap: Dictionary = ss.get("k_wheel_kn_m", {}).get(platform_id, {})
	k_front = JsonUtil.v(kmap, "front") * 1000.0
	k_rear = JsonUtil.v(kmap, "rear") * 1000.0

	hub_local = [
		Vector3(-track_front_m * 0.5, 0.0, -wheelbase_m * 0.5),
		Vector3(track_front_m * 0.5, 0.0, -wheelbase_m * 0.5),
		Vector3(-track_rear_m * 0.5, 0.0, wheelbase_m * 0.5),
		Vector3(track_rear_m * 0.5, 0.0, wheelbase_m * 0.5),
	]
	strut_local = []
	for h in hub_local:
		strut_local.append(Vector3(h.x, strut_height, h.z))

	# Stock (no driver) CoM matches published front share and height.
	var z_target := wheelbase_m * (0.5 - stock_front)
	var y_target := com_h - _stock_radius(db, plat)
	var stock_wheel_z := 0.0
	# wheels: two at -wb/2, two at +wb/2, equal mass
	stock_wheel_z = 0.0
	var stock_sum_m := official_curb
	var z_rest := 0.0
	if rest_mass_kg > 1.0:
		z_rest = (stock_sum_m * z_target - stock_eng_mass * engine_local.z - 4.0 * (stock_tire_mass + rim_mass) * stock_wheel_z) / rest_mass_kg
	var y_rest := 0.0
	if rest_mass_kg > 1.0:
		y_rest = (stock_sum_m * y_target - stock_eng_mass * engine_local.y) / rest_mass_kg

	# Current curb CoM (no driver)
	var curb_z := (rest_mass_kg * z_rest + engine_mass_kg * engine_local.z + body_delta_kg * 0.2) / maxf(curb_mass_kg, 1.0)
	var curb_y := (rest_mass_kg * y_rest + engine_mass_kg * engine_local.y + body_delta_kg * 0.25) / maxf(curb_mass_kg, 1.0)
	curb_front_share = (0.5 * wheelbase_m - curb_z) / wheelbase_m

	# Driving CoM includes driver on centerline (avoids launch pull).
	var driver_pos := Vector3(0.0, 0.28, 0.12)
	com_local = (
		rest_mass_kg * Vector3(0, y_rest, z_rest)
		+ engine_mass_kg * engine_local
		+ body_delta_kg * Vector3(0, 0.25, 0.2)
		+ driver_mass_kg * driver_pos
	) / maxf(mass_kg, 1.0)
	front_share = (0.5 * wheelbase_m - com_local.z) / wheelbase_m

	inertia = _inertia_diag(
		rest_mass_kg, Vector3(width_m * 0.95, height_m * 0.80, length_m * 0.90), Vector3(0, y_rest, z_rest),
		engine_mass_kg, Vector3(0.58, 0.52, 0.70), engine_local,
		driver_mass_kg, Vector3(0.50, 0.70, 0.55), driver_pos,
		tire_mass + rim_mass
	)

	var m_front_corner := official_curb * stock_front * 0.5
	var m_rear_corner := official_curb * (1.0 - stock_front) * 0.5
	c_bump_front = 2.0 * zeta_bump * sqrt(k_front * m_front_corner)
	c_reb_front = 2.0 * zeta_rebound * sqrt(k_front * m_front_corner)
	c_bump_rear = 2.0 * zeta_bump * sqrt(k_rear * m_rear_corner)
	c_reb_rear = 2.0 * zeta_rebound * sqrt(k_rear * m_rear_corner)

	var laden := official_curb + driver_half
	fz_ref_front = laden * stock_front * 0.5 * gravity
	fz_ref_rear = laden * (1.0 - stock_front) * 0.5 * gravity
	L0_front = strut_height - drop_m + fz_ref_front / k_front
	L0_rear = strut_height - drop_m + fz_ref_rear / k_rear
	x_max_front = fz_ref_front / k_front + travel_remain_m
	x_max_rear = fz_ref_rear / k_rear + travel_remain_m

	power_weight_kw_per_t = peak_power_kw / maxf(mass_kg, 1.0) * 1000.0
	var clear := JsonUtil.v(db.constants, "collision_clearance_m", 0.12)
	var box_h := height_m * 0.52
	collision_size = Vector3(width_m * 0.92, box_h, length_m * 0.92)
	var bottom := -wheel_radius + clear
	collision_offset = Vector3(0.0, bottom + box_h * 0.5, 0.0)

	_collect_quality(ps, es, ts, ss, bs)


func _stock_radius(db: Node, plat: Dictionary) -> float:
	var stock: Dictionary = plat.get("spec", {}).get("stock", {})
	var st: Dictionary = db.get_part(str(stock.get("tires", "")))
	var sizes: Dictionary = st.get("spec", {}).get("size_by_platform", {})
	return rolling_radius_from_size(str(sizes.get(str(plat.get("id", "")), "215/40R18")))


func _effects(effects: Array, base: Dictionary) -> Dictionary:
	var sets := {}
	var adds := {}
	var muls := {}
	for e in effects:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var target := str(e.get("target", ""))
		var op := str(e.get("op", ""))
		var val := float(e.get("v", 0.0))
		match op:
			"set":
				sets[target] = val
			"add":
				adds[target] = float(adds.get(target, 0.0)) + val
			"mul":
				muls[target] = float(muls.get(target, 1.0)) * val
			_:
				push_error("unknown effect op %s" % op)
	var out := {}
	var keys := {}
	for k in base:
		keys[k] = true
	for k in sets:
		keys[k] = true
	for k in adds:
		keys[k] = true
	for k in muls:
		keys[k] = true
	for k in keys:
		var x := float(base.get(k, 0.0))
		if sets.has(k):
			x = float(sets[k])
		if adds.has(k):
			x += float(adds[k])
		if muls.has(k):
			x *= float(muls[k])
		out[k] = x
	return out


func _inertia_diag(
	m_rest: float, rest_size: Vector3, rest_pos: Vector3,
	m_eng: float, eng_size: Vector3, eng_pos: Vector3,
	m_drv: float, drv_size: Vector3, drv_pos: Vector3,
	m_wh: float
) -> Vector3:
	var I := Vector3.ZERO
	I += _box_i(m_rest, rest_size, rest_pos)
	I += _box_i(m_eng, eng_size, eng_pos)
	I += _box_i(m_drv, drv_size, drv_pos)
	I += _box_i(absf(body_delta_kg), Vector3(1.2, 0.4, 1.6), Vector3(0, 0.25, 0.2))
	for h in hub_local:
		I += _box_i(m_wh, Vector3(0.22, 0.64, 0.64), h)
	# Only diagonal, about vehicle origin then shift to CoM via parallel axis already using |r|^2 from origin.
	# Shift from origin to CoM: I_com = I_origin - m(|c|^2 E - c c^T) diagonal
	var c := com_local
	var m := mass_kg
	I.x -= m * (c.y * c.y + c.z * c.z)
	I.y -= m * (c.x * c.x + c.z * c.z)
	I.z -= m * (c.x * c.x + c.y * c.y)
	I.x = maxf(I.x, 80.0)
	I.y = maxf(I.y, 80.0)
	I.z = maxf(I.z, 80.0)
	return I


func _box_i(m: float, size: Vector3, r: Vector3) -> Vector3:
	if m <= 0.0:
		return Vector3.ZERO
	var ix := m * (size.y * size.y + size.z * size.z) / 12.0
	var iy := m * (size.x * size.x + size.z * size.z) / 12.0
	var iz := m * (size.x * size.x + size.y * size.y) / 12.0
	var r2 := r.length_squared()
	return Vector3(
		ix + m * (r2 - r.x * r.x),
		iy + m * (r2 - r.y * r.y),
		iz + m * (r2 - r.z * r.z)
	)


func _collect_quality(ps: Dictionary, es: Dictionary, ts: Dictionary, ss: Dictionary, bs: Dictionary) -> void:
	qualities = {
		"mass": JsonUtil.q(ps, "mass_curb_kg"),
		"power": JsonUtil.q(es, "peak_power_kw"),
		"torque": JsonUtil.q(es, "peak_torque_nm"),
		"mu": JsonUtil.q(ts, "mu_asphalt"),
		"body_mass": JsonUtil.q(bs, "mass_delta_kg"),
	}


func delta_against(other: VehicleSpec) -> Dictionary:
	return {
		"mass_kg": mass_kg - other.mass_kg,
		"curb_mass_kg": curb_mass_kg - other.curb_mass_kg,
		"peak_power_kw": peak_power_kw - other.peak_power_kw,
		"peak_torque_nm": peak_torque_nm - other.peak_torque_nm,
		"power_weight": power_weight_kw_per_t - other.power_weight_kw_per_t,
		"front_share": front_share - other.front_share,
		"mu_asphalt": mu_asphalt - other.mu_asphalt,
		"cl_a": cl_a - other.cl_a,
		"cd_a": cd_a - other.cd_a,
	}


func downforce_n_at(speed_ms: float) -> float:
	return 0.5 * air_density * cl_a * speed_ms * speed_ms
