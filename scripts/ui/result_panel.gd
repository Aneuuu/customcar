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
	var keys := ["time_0_100", "time_0_60", "time_quarter", "trap_speed", "vmax", "brake_100_0", "lat_g", "best_lap"]
	var names := {
		"time_0_100": Locale.t("time_0_100"),
		"time_0_60": Locale.t("time_0_60"),
		"time_quarter": Locale.t("time_quarter"),
		"trap_speed": Locale.t("trap_speed"),
		"vmax": Locale.t("vmax"),
		"brake_100_0": Locale.t("brake_100_0"),
		"lat_g": Locale.t("lat_g"),
		"best_lap": Locale.t("best"),
	}
	grid.add_child(UiTheme.label(""))
	grid.add_child(UiTheme.label(Locale.t("current_build")))
	grid.add_child(UiTheme.label(Locale.t("compare_build")))
	grid.add_child(UiTheme.label(Locale.t("delta")))
	var a: Dictionary = session.metrics_a
	var b: Dictionary = session.metrics_b
	if not session.using_a:
		# current is B
		pass
	var cur: Dictionary = session.metrics_a if session.using_a else session.metrics_b
	var oth: Dictionary = session.metrics_b if session.using_a else session.metrics_a
	# Show A as current column if using_a else B. Compare is the other.
	# Design: current, compare, delta. Compare config is BuildState.compare.
	# Session using_a means current vehicle is build A (BuildState.current at enter? We set A=current B=compare)
	cur = a if session.using_a else b
	oth = b if session.using_a else a
	for k in keys:
		grid.add_child(UiTheme.label(str(names.get(k, k))))
		grid.add_child(UiTheme.label(_fmt(k, cur.get(k, -1))))
		grid.add_child(UiTheme.label(_fmt(k, oth.get(k, -1))))
		grid.add_child(UiTheme.label(_delta(k, cur.get(k, -1), oth.get(k, -1))))


func _fmt(key: String, val: Variant) -> String:
	if val == null or (typeof(val) in [TYPE_FLOAT, TYPE_INT] and float(val) < 0):
		return Locale.t("untested")
	var x := float(val)
	match key:
		"trap_speed", "vmax":
			return "%.0f km/h" % x
		"brake_100_0":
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
