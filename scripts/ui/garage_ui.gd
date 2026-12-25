extends Control

var garage: Node
var title: Label
var stage_l: Label
var spec_box: VBoxContainer
var delta_box: VBoxContainer
var cards: HBoxContainer
var slot_btns: VBoxContainer


func bind(g: Node) -> void:
	garage = g


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(margin)
	var root := VBoxContainer.new()
	root.mouse_filter = MOUSE_FILTER_IGNORE
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var top := HBoxContainer.new()
	title = UiTheme.label("", 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	stage_l = UiTheme.label("", 20, Color(0.85, 0.78, 0.45))
	top.add_child(stage_l)
	var drive := UiTheme.with_icon(UiTheme.button(Locale.t("select_map"), 20), "res://assets/ui/map_straight.svg")
	drive.pressed.connect(func(): garage.go_maps())
	top.add_child(drive)
	var about := UiTheme.button(Locale.t("about_title"), 16)
	about.pressed.connect(_show_about)
	top.add_child(about)
	root.add_child(top)
	var mid := HBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	root.add_child(mid)
	var left := UiTheme.panel()
	left.custom_minimum_size = Vector2(220, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_btns = VBoxContainer.new()
	left.add_child(slot_btns)
	mid.add_child(left)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	mid.add_child(spacer)
	var right := UiTheme.panel()
	right.custom_minimum_size = Vector2(280, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rv := VBoxContainer.new()
	right.add_child(rv)
	rv.add_child(UiTheme.label("整车参数", 20, Color(0.8, 0.85, 0.9)))
	spec_box = VBoxContainer.new()
	rv.add_child(spec_box)
	rv.add_child(UiTheme.label(Locale.t("delta_vs_compare"), 18, Color(0.85, 0.8, 0.55)))
	delta_box = VBoxContainer.new()
	rv.add_child(delta_box)
	var row := HBoxContainer.new()
	var stock := UiTheme.button(Locale.t("restore_stock"))
	stock.pressed.connect(func(): garage.restore_stock())
	var cmp := UiTheme.with_icon(UiTheme.button(Locale.t("set_compare")), "res://assets/ui/icon_compare.svg")
	cmp.pressed.connect(func(): garage.set_compare())
	row.add_child(stock)
	row.add_child(cmp)
	rv.add_child(row)
	mid.add_child(right)
	var bottom := UiTheme.panel()
	bottom.custom_minimum_size = Vector2(0, 170)
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	bottom.add_child(cards)
	root.add_child(bottom)
	refresh()


func refresh() -> void:
	if garage == null:
		return
	var pack: Array = garage.current_and_preview_specs()
	var cur: VehicleSpec = pack[0]
	var cmp: VehicleSpec = pack[1]
	var prev: VehicleSpec = pack[2]
	title.text = "%s" % cur.platform_name
	stage_l.text = "%s：%s" % [Locale.t("stage"), Locale.stage_name(cur.stage)]
	_fill_spec(cur)
	_fill_delta(prev, cmp)
	_fill_slots()
	_fill_cards()


func _fill_spec(cur: VehicleSpec) -> void:
	for c in spec_box.get_children():
		c.queue_free()
	spec_box.add_child(UiTheme.label("%s %.0f kg" % [Locale.t("curb_mass"), cur.curb_mass_kg]))
	spec_box.add_child(UiTheme.label("%s %.0f kg" % [Locale.t("mass_with_driver"), cur.mass_kg]))
	spec_box.add_child(UiTheme.label("%s %.1f kW" % [Locale.t("power"), cur.peak_power_kw]))
	spec_box.add_child(UiTheme.label("%s %.1f N·m" % [Locale.t("torque"), cur.peak_torque_nm]))
	spec_box.add_child(UiTheme.label("%s %.0f/%.0f %%" % [Locale.t("front_rear"), cur.front_share * 100.0, (1.0 - cur.front_share) * 100.0]))
	spec_box.add_child(UiTheme.label("%s %.1f kW/t" % [Locale.t("pwr_weight"), cur.power_weight_kw_per_t]))
	if cur.cross_platform_engine:
		spec_box.add_child(UiTheme.label(Locale.t("cross_engine"), 14, Color(0.95, 0.75, 0.4)))


func _fill_delta(prev: VehicleSpec, cmp: VehicleSpec) -> void:
	for c in delta_box.get_children():
		c.queue_free()
	var d := prev.delta_against(cmp)
	delta_box.add_child(_delta_line(Locale.t("mass_with_driver"), d["mass_kg"], " kg"))
	delta_box.add_child(_delta_line(Locale.t("power"), d["peak_power_kw"], " kW"))
	delta_box.add_child(_delta_line(Locale.t("pwr_weight"), d["power_weight"], " kW/t"))
	delta_box.add_child(_delta_line("前轴占比", d["front_share"] * 100.0, " pp"))
	delta_box.add_child(_delta_line(Locale.t("grip"), d["mu_asphalt"], ""))
	delta_box.add_child(_delta_line(Locale.t("downforce"), d["cl_a"], " m²"))


func _delta_line(name: String, val: float, unit: String) -> Label:
	var arrow := "—"
	if val > 0.02:
		arrow = "↑"
	elif val < -0.02:
		arrow = "↓"
	return UiTheme.label("%s %s %+.2f%s" % [name, arrow, val, unit], 16, Color(0.85, 0.86, 0.88))


func _fill_slots() -> void:
	for c in slot_btns.get_children():
		c.queue_free()
	slot_btns.add_child(UiTheme.label("槽位", 18, Color(0.8, 0.85, 0.9)))
	for s in PartDatabase.slots:
		if not bool(s.get("enabled", true)):
			continue
		var sid := str(s.get("id", ""))
		var b := UiTheme.with_icon(
			UiTheme.button("%d  %s" % [int(s.get("index", 0)), s.get("name", sid)]),
			"res://assets/ui/slot_%s.svg" % sid
		)
		if sid == garage.selected_slot:
			b.modulate = Color(1.15, 1.05, 0.8)
		b.pressed.connect(func(): garage.select_slot(sid))
		slot_btns.add_child(b)


func _fill_cards() -> void:
	for c in cards.get_children():
		c.queue_free()
	var slot: String = garage.selected_slot
	for part in PartDatabase.get_parts_in_slot(slot):
		var pid := str(part.get("id", ""))
		var card := PanelContainer.new()
		card.theme = UiTheme.theme()
		card.custom_minimum_size = Vector2(280, 168)
		var v := VBoxContainer.new()
		card.add_child(v)
		v.add_child(UiTheme.label(str(part.get("display_name", pid)), 18))
		v.add_child(UiTheme.label("%s %s" % [Locale.t("stage"), Locale.stage_name(int(part.get("tier", 0)))], 14, Color(0.8, 0.75, 0.5)))
		var installed_id := str(BuildState.current.get(slot, ""))
		var installed := installed_id == pid
		var installed_part: Dictionary = PartDatabase.get_part(installed_id)
		for line in _card_lines(slot, part, installed_part):
			v.add_child(UiTheme.label(line, 13, Color(0.82, 0.84, 0.86)))
		var preview_b := UiTheme.button(Locale.t("preview"), 16)
		preview_b.pressed.connect(func(): garage.preview_part(pid))
		var inst := UiTheme.with_icon(UiTheme.button(Locale.t("install"), 16), "res://assets/ui/icon_install.svg", 22)
		inst.disabled = installed
		inst.pressed.connect(func(): garage.install_part(pid))
		var row := HBoxContainer.new()
		row.add_child(preview_b)
		row.add_child(inst)
		v.add_child(row)
		if pid == garage.preview_id:
			card.modulate = Color(1.1, 1.1, 0.85)
		if installed:
			card.modulate = Color(0.85, 1.1, 0.9)
		cards.add_child(card)


func _card_lines(slot: String, part: Dictionary, installed: Dictionary) -> PackedStringArray:
	var spec: Dictionary = part.get("spec", {})
	var ispec: Dictionary = installed.get("spec", {})
	var keys: PackedStringArray = PackedStringArray()
	match slot:
		"engine":
			keys = PackedStringArray(["peak_power_kw", "peak_torque_nm", "mass_kg"])
		"tires":
			keys = PackedStringArray(["mu_asphalt", "mass_kg", "rolling_resistance"])
		"suspension":
			keys = PackedStringArray(["drop_m", "k_wheel_kn_m", "zeta_bump"])
		"body":
			keys = PackedStringArray(["mass_delta_kg"])
		"platform":
			keys = PackedStringArray(["mass_curb_kg", "wheelbase_m", "cd"])
		_:
			var _never: String = slot
			keys = PackedStringArray()
	var lines := PackedStringArray()
	for k in keys:
		var val := JsonUtil.v(spec, k)
		var q := JsonUtil.q(spec, k)
		var tag := ""
		if q in ["unverified", "tuned", "estimated"]:
			tag = " " + Locale.t("estimate")
		var dtxt := ""
		if not installed.is_empty() and ispec.has(k):
			var d := val - JsonUtil.v(ispec, k)
			if absf(d) > 1e-4:
				dtxt = "  %+0.2f" % d
		lines.append("%s %.2f%s%s" % [k, val, dtxt, tag])
	return lines


func _show_about() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.62)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := UiTheme.panel()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(480, 220)
	panel.custom_minimum_size = Vector2(960, 420)
	overlay.add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	v.add_child(UiTheme.label(Locale.t("about_title"), 28))
	var body := UiTheme.label(Locale.t("about_body"), 18, Color(0.88, 0.89, 0.9))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(900, 220)
	v.add_child(body)
	var ok := UiTheme.button(Locale.t("ok"))
	ok.pressed.connect(overlay.queue_free)
	v.add_child(ok)
	add_child(overlay)
