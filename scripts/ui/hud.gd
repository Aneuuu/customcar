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
		var lines := []
		if float(m.get("time_0_100", -1)) >= 0:
			lines.append("0–100  %.2f s" % float(m["time_0_100"]))
		if float(m.get("time_quarter", -1)) >= 0:
			lines.append("402 m  %.2f s" % float(m["time_quarter"]))
		if float(m.get("brake_100_0", -1)) >= 0:
			lines.append("100–0  %.1f m" % float(m["brake_100_0"]))
		if float(m.get("lap", -1)) >= 0:
			lines.append("%s  %.2f s" % [Locale.t("lap"), float(m["lap"])])
		if float(m.get("best_lap", -1)) >= 0:
			lines.append("%s  %.2f s" % [Locale.t("best"), float(m["best_lap"])])
		if not bool(m.get("valid", true)):
			lines.append(Locale.t("invalid"))
		result_l.text = "\n".join(lines)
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
