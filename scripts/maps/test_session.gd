class_name TestSession
extends Node

signal results_ready(data: Dictionary)
signal invalid_run(reason: String)

var map_id: String = ""
var vehicle: VehicleController
var map_node: Node
var build_a: Dictionary
var build_b: Dictionary
var using_a: bool = true
var current_metrics: Dictionary = {}
var metrics_a: Dictionary = {}
var metrics_b: Dictionary = {}
var run_valid: bool = true
var started: bool = false
var t0: float = 0.0
var dist: float = 0.0
var last_pos: Vector3 = Vector3.ZERO
var reached_100: bool = false
var t_100: float = -1.0
var t_60: float = -1.0
var t_q: float = -1.0
var q_speed: float = 0.0
var vmax: float = 0.0
var braking: bool = false
var brake_from: Vector3 = Vector3.ZERO
var brake_start_speed: float = 0.0
var brake_dist: float = -1.0
var max_lat: float = 0.0
var lap_state: int = 0 # 0 outlap, 1 flying, checkpoints
var checkpoints: Array[bool] = [false, false, false]
var lap_t0: float = 0.0
var last_lap: float = -1.0
var best_lap: float = -1.0
var off_asphalt_timer: float = 0.0
var flip_timer: float = 0.0
var sim_time: float = 0.0
var lap_prog_hint: float = -1.0


func setup(p_map: String, veh: VehicleController, p_map_node: Node, a: Dictionary, b: Dictionary) -> void:
	map_id = p_map
	vehicle = veh
	map_node = p_map_node
	build_a = a
	build_b = b
	using_a = true
	reset_run()


func reset_run() -> void:
	current_metrics = {}
	run_valid = true
	started = false
	t0 = 0.0
	dist = 0.0
	reached_100 = false
	t_100 = -1.0
	t_60 = -1.0
	t_q = -1.0
	q_speed = 0.0
	vmax = 0.0
	braking = false
	brake_dist = -1.0
	max_lat = 0.0
	lap_state = 0
	checkpoints = [false, false, false]
	last_lap = -1.0
	lap_prog_hint = -1.0
	off_asphalt_timer = 0.0
	flip_timer = 0.0
	sim_time = 0.0
	if vehicle:
		last_pos = vehicle.global_position


func _physics_process(dt: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	sim_time += dt
	var spd := vehicle.speed_kmh()
	var pos := vehicle.global_position
	if last_pos != Vector3.ZERO:
		dist += pos.distance_to(last_pos)
	if not started:
		if vehicle.linear_velocity.length() > 0.4:
			started = true
			t0 = sim_time
			dist = 0.0
	else:
		var t := sim_time - t0
		if t_60 < 0.0 and spd >= 96.5606:
			t_60 = t
		if t_100 < 0.0 and spd >= 100.0:
			t_100 = t
			reached_100 = true
		if map_id == "map_straight" and t_q < 0.0 and absf(pos.z) >= 402.34:
			t_q = t
			q_speed = spd
		vmax = maxf(vmax, spd)
		max_lat = maxf(max_lat, absf(vehicle.accel_lat) / 9.81)
		_brake_logic(spd, pos)
		if map_id == "map_corner":
			_lap_logic(pos, dt)
	last_pos = pos
	if vehicle.global_transform.basis.y.dot(Vector3.UP) < 0.2:
		flip_timer += dt
	else:
		flip_timer = 0.0
	_store()


func _brake_logic(spd: float, pos: Vector3) -> void:
	var braking_now := vehicle.brake_s > 0.6
	if not braking and reached_100 and spd >= 100.0 and braking_now:
		braking = true
		brake_from = pos
		brake_start_speed = spd
	if braking:
		if not braking_now:
			braking = false
			return
		if spd <= 1.0:
			brake_dist = pos.distance_to(brake_from)
			braking = false


func _lap_logic(pos: Vector3, dt: float) -> void:
	if map_node and map_node.has_method("get_surface_at"):
		if vehicle.all_wheels_off_asphalt():
			off_asphalt_timer += dt
			if off_asphalt_timer > 0.15 and lap_state == 1:
				run_valid = false
				lap_state = 2
				checkpoints = [false, false, false]
				invalid_run.emit("出界")
		else:
			off_asphalt_timer = 0.0
	var prog := 0.0
	if map_node and map_node.has_method("progress_of"):
		prog = map_node.progress_of(pos, lap_prog_hint)
		lap_prog_hint = prog
	var L := 1508.0
	if map_node and map_node.get("center") and map_node.center:
		L = map_node.center.length
	if lap_state == 0 and prog > 80.0:
		lap_state = 2 # waiting for line after outlap travel
	# checkpoints at 1/4 1/2 3/4
	if lap_state >= 1:
		if prog > L * 0.25:
			checkpoints[0] = true
		if prog > L * 0.5:
			checkpoints[1] = true
		if prog > L * 0.75:
			checkpoints[2] = true
	# start/finish near s~0 or s~L
	var on_asp := not vehicle.all_wheels_off_asphalt()
	var near_line := prog < 12.0 or prog > L - 12.0
	if near_line and vehicle.speed_ms > 5.0 and on_asp:
		if lap_state == 2:
			lap_state = 1
			lap_t0 = sim_time
			checkpoints = [false, false, false]
			run_valid = true
		elif lap_state == 1 and run_valid and checkpoints[0] and checkpoints[1] and checkpoints[2] and sim_time - lap_t0 > 20.0:
			last_lap = sim_time - lap_t0
			if best_lap < 0.0 or last_lap < best_lap:
				best_lap = last_lap
			lap_t0 = sim_time
			checkpoints = [false, false, false]


func _store() -> void:
	current_metrics = {
		"time_0_100": t_100,
		"time_0_60": t_60,
		"time_quarter": t_q,
		"trap_speed": q_speed,
		"vmax": vmax,
		"brake_100_0": brake_dist,
		"lat_g": max_lat,
		"lap": last_lap,
		"best_lap": best_lap,
		"valid": run_valid,
	}
	if using_a:
		metrics_a = current_metrics.duplicate()
	else:
		metrics_b = current_metrics.duplicate()


func snapshot_results() -> Dictionary:
	return {
		"map": map_id,
		"a": metrics_a,
		"b": metrics_b,
		"current": current_metrics,
		"using_a": using_a,
	}
