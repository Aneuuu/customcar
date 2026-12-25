extends CanvasLayer

var session: TestSession
var vehicle: VehicleController
var spec: VehicleSpec
var map_name: String = ""
var telemetry_on: bool = false
var speed_l: Label
var gear_l: Label
var rpm_l: Label
var map_l: Label
var build_l: Label
var summary_l: Label
var result_l: Label
var assist_l: Label
var tel_l: Label
var rpm_bar: ProgressBar


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var cluster := ColorRect.new()
	cluster.color = Color(0.04, 0.05, 0.06, 0.62)
	cluster.position = Vector2(740, 900)
	cluster.size = Vector2(500, 130)
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cluster)
	speed_l = UiTheme.label("0", 64)
	speed_l.position = Vector2(860, 920)
	root.add_child(speed_l)
	gear_l = UiTheme.label("N", 28)
	gear_l.position = Vector2(1080, 940)
	root.add_child(gear_l)
	rpm_bar = ProgressBar.new()
	rpm_bar.position = Vector2(760, 1000)
	rpm_bar.size = Vector2(400, 14)
	rpm_bar.show_percentage = false
	root.add_child(rpm_bar)
	rpm_l = UiTheme.label("", 14)
	rpm_l.position = Vector2(1170, 994)
	root.add_child(rpm_l)
	var cam_icon := UiTheme.icon_rect("res://assets/ui/icon_camera.svg", 28.0)
	cam_icon.position = Vector2(24, 14)
	root.add_child(cam_icon)
	map_l = UiTheme.label("", 18)
	map_l.position = Vector2(58, 18)
	root.add_child(map_l)
	build_l = UiTheme.label("", 16)
	build_l.position = Vector2(24, 44)
	root.add_child(build_l)
	summary_l = UiTheme.label("", 15)
	summary_l.position = Vector2(24, 860)
	root.add_child(summary_l)
	result_l = UiTheme.label("", 16)
	result_l.position = Vector2(1500, 18)
	root.add_child(result_l)
	assist_l = UiTheme.label("", 16, Color(1, 0.6, 0.35))
	assist_l.position = Vector2(860, 880)
	root.add_child(assist_l)
	tel_l = UiTheme.label("", 13, Color(0.8, 0.9, 0.8))
	tel_l.position = Vector2(24, 80)
	tel_l.visible = false
	root.add_child(tel_l)


func bind(p_session: TestSession, p_veh: VehicleController, p_spec: VehicleSpec, p_map: String) -> void:
	session = p_session
	vehicle = p_veh
	spec = p_spec
	map_name = p_map


func _process(_dt: float) -> void:
	if vehicle == null or spec == null:
		return
	speed_l.text = "%d" % int(round(vehicle.speed_kmh()))
	var g := vehicle.gear_display
	gear_l.text = "R" if g < 0 else str(g)
	rpm_bar.max_value = spec.redline_rpm
	rpm_bar.value = vehicle.engine_rpm
	rpm_l.text = "%d" % int(vehicle.engine_rpm)
	var cfg := Locale.t("config_a") if session == null or session.using_a else Locale.t("config_b")
	map_l.text = "%s  ·  %s" % [map_name, cfg]
	build_l.text = "%s  ·  %s：%s" % [spec.platform_name, Locale.t("stage"), Locale.stage_name(spec.stage)]
	summary_l.text = "%s\n%.0f kg  ·  %.0f kW" % [spec.summary_line(), spec.mass_kg, spec.peak_power_kw]
	if session:
		var m: Dictionary = session.current_metrics
		var saved: Dictionary = BuildState.get_best(session.map_id, session.active_build())
		var now_lines: PackedStringArray = PackedStringArray()
		var best_lines: PackedStringArray = PackedStringArray()
		_hud_metric_line(now_lines, "0–100", m.get("time_0_100", -1), "s", 2)
		_hud_metric_line(now_lines, "402 m", m.get("time_quarter", -1), "s", 2)
		_hud_metric_line(now_lines, "100–0", m.get("brake_100_0", -1), "m", 1)
		_hud_metric_line(now_lines, Locale.t("lap"), m.get("lap", -1), "s", 2)
		_hud_metric_line(best_lines, "0–100", saved.get("time_0_100", saved.get("time_0_100_asphalt", saved.get("time_0_100_gravel", -1))), "s", 2)
		_hud_metric_line(best_lines, "402 m", saved.get("time_quarter", -1), "s", 2)
		_hud_metric_line(best_lines, "100–0", saved.get("brake_100_0", saved.get("brake_100_0_asphalt", saved.get("brake_100_0_gravel", -1))), "m", 1)
		_hud_metric_line(best_lines, Locale.t("best"), saved.get("best_lap", -1), "s", 2)
		if not bool(m.get("valid", true)):
			now_lines.append(Locale.t("invalid"))
		var now_txt := Locale.t("this_run") + "\n" + ("\n".join(now_lines) if now_lines.size() > 0 else Locale.t("untested"))
		var best_txt := Locale.t("best_run") + "\n" + ("\n".join(best_lines) if best_lines.size() > 0 else Locale.t("untested"))
		result_l.text = now_txt + "\n\n" + best_txt
	var bits: PackedStringArray = PackedStringArray()
	if not vehicle.assists:
		bits.append(Locale.t("assist_off"))
	else:
		if vehicle.abs_active:
			bits.append(Locale.t("abs"))
		if vehicle.tcs_active:
			bits.append(Locale.t("tcs"))
	if session and session.flip_timer > 3.0:
		assist_l.text = Locale.t("rollover_hint")
	else:
		assist_l.text = "  ".join(bits)
	if telemetry_on:
		tel_l.visible = true
		tel_l.text = "Fz %.0f/%.0f/%.0f/%.0f N\nκ %.2f/%.2f/%.2f/%.2f\nx %.3f/%.3f/%.3f/%.3f m\n%s\nax %.2f g  ay %.2f g" % [
			vehicle.fz[0], vehicle.fz[1], vehicle.fz[2], vehicle.fz[3],
			vehicle.kappa[0], vehicle.kappa[1], vehicle.kappa[2], vehicle.kappa[3],
			vehicle.compression[0], vehicle.compression[1], vehicle.compression[2], vehicle.compression[3],
			"%s %s %s %s" % [vehicle.surface_at[0], vehicle.surface_at[1], vehicle.surface_at[2], vehicle.surface_at[3]],
			vehicle.accel_long / 9.81, vehicle.accel_lat / 9.81,
		]
	else:
		tel_l.visible = false


func _hud_metric_line(lines: PackedStringArray, label: String, val: Variant, unit: String, digits: int) -> void:
	if val == null or typeof(val) not in [TYPE_FLOAT, TYPE_INT] or float(val) < 0.0:
		return
	if digits == 1:
		lines.append("%s  %.1f %s" % [label, float(val), unit])
	else:
		lines.append("%s  %.2f %s" % [label, float(val), unit])
