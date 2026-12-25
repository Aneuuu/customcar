extends Control

signal cont
signal to_garage
signal to_maps

var grid: GridContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := UiTheme.panel()
	panel.position = Vector2(420, 160)
	panel.custom_minimum_size = Vector2(1080, 620)
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	v.add_child(UiTheme.label(Locale.t("results"), 28))
	grid = GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	var row := HBoxContainer.new()
	var b1 := UiTheme.button(Locale.t("continue"))
	b1.pressed.connect(func(): cont.emit())
	var b2 := UiTheme.button(Locale.t("back_garage"))
	b2.pressed.connect(func(): to_garage.emit())
	var b3 := UiTheme.button(Locale.t("change_map"))
	b3.pressed.connect(func(): to_maps.emit())
	row.add_child(b1)
	row.add_child(b2)
	row.add_child(b3)
	v.add_child(row)


func show_results(session: TestSession) -> void:
	for c in grid.get_children():
		c.queue_free()
	var keys := _keys_for(session.map_id)
	var a_mark := "  ←" if session.using_a else ""
	var b_mark := "  ←" if not session.using_a else ""
	grid.add_child(UiTheme.label(""))
	grid.add_child(UiTheme.label(Locale.t("config_a_current") + a_mark))
	grid.add_child(UiTheme.label(Locale.t("config_b_compare") + b_mark))
	grid.add_child(UiTheme.label(Locale.t("delta_ab")))
	var a: Dictionary = session.metrics_a
	var b: Dictionary = session.metrics_b
	for k in keys:
		grid.add_child(UiTheme.label(_name_of(k)))
		grid.add_child(UiTheme.label(_fmt(k, a.get(k, -1))))
		grid.add_child(UiTheme.label(_fmt(k, b.get(k, -1))))
		grid.add_child(UiTheme.label(_delta(k, a.get(k, -1), b.get(k, -1))))


func _keys_for(map_id: String) -> PackedStringArray:
	match map_id:
		"map_straight":
			return PackedStringArray(["time_0_100", "time_quarter", "trap_speed", "vmax", "brake_100_0"])
		"map_corner":
			return PackedStringArray(["best_lap", "lat_g"])
		"map_mixed":
			return PackedStringArray(["time_0_100_asphalt", "time_0_100_gravel", "brake_100_0_asphalt", "brake_100_0_gravel"])
		_:
			var _never: String = map_id
			return PackedStringArray(["time_0_100", "vmax"])


func _name_of(key: String) -> String:
	match key:
		"time_0_100":
			return Locale.t("time_0_100")
		"time_0_60":
			return Locale.t("time_0_60")
		"time_quarter":
			return Locale.t("time_quarter")
		"trap_speed":
			return Locale.t("trap_speed")
		"vmax":
			return Locale.t("vmax")
		"brake_100_0":
			return Locale.t("brake_100_0")
		"lat_g":
			return Locale.t("lat_g")
		"best_lap":
			return Locale.t("best")
		"time_0_100_asphalt":
			return Locale.t("time_0_100_asphalt")
		"time_0_100_gravel":
			return Locale.t("time_0_100_gravel")
		"brake_100_0_asphalt":
			return Locale.t("brake_100_0_asphalt")
		"brake_100_0_gravel":
			return Locale.t("brake_100_0_gravel")
		_:
			var _never: String = key
			return key


func _fmt(key: String, val: Variant) -> String:
	if val == null or (typeof(val) in [TYPE_FLOAT, TYPE_INT] and float(val) < 0):
		return Locale.t("untested")
	var x := float(val)
	match key:
		"trap_speed", "vmax":
			return "%.0f km/h" % x
		"brake_100_0", "brake_100_0_asphalt", "brake_100_0_gravel":
			return "%.1f m" % x
		"lat_g":
			return "%.2f g" % x
		_:
			return "%.2f s" % x


func _delta(key: String, a: Variant, b: Variant) -> String:
	if typeof(a) not in [TYPE_FLOAT, TYPE_INT] or typeof(b) not in [TYPE_FLOAT, TYPE_INT]:
		return Locale.t("untested")
	if float(a) < 0 or float(b) < 0:
		return Locale.t("untested")
	return "%+.2f" % (float(a) - float(b))
