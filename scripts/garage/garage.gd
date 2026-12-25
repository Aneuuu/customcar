extends Node3D

signal request_maps
signal request_about

var assembly: CarAssembly
var orbit: OrbitCamera
var ui
var selected_slot: String = "platform"
var preview_id: String = ""
@onready var world: Node3D = $World


func _ready() -> void:
	InputSetup.ensure()
	_build_world()
	_build_ui()
	selected_slot = BuildState.garage_slot if BuildState.garage_slot != "" else "platform"
	_refresh_car()
	if ui and ui.has_method("refresh"):
		ui.refresh()
	if not PartDatabase.valid:
		_show_data_error()


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.13, 0.15)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.63, 0.66)
	e.ambient_light_energy = 1.15
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	# Closed garage mesh + Compatibility/llvmpipe shadows paint the interior black.
	sun.shadow_enabled = false
	sun.rotation_degrees = Vector3(-28, 75, 0)
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.55
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-18, -80, 0)
	world.add_child(fill)
	if ResourceLoader.exists("res://assets/models/props/garage_room.glb"):
		var room: Node3D = (load("res://assets/models/props/garage_room.glb") as PackedScene).instantiate()
		world.add_child(room)
	assembly = CarAssembly.new()
	assembly.name = "CarAssembly"
	assembly.position = Vector3(0, 0.32, 0)
	world.add_child(assembly)
	orbit = OrbitCamera.new()
	orbit.name = "OrbitRig"
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 50.0
	cam.current = true
	orbit.add_child(cam)
	orbit.target = assembly
	world.add_child(orbit)
	orbit.restore_from({
		"yaw_deg": BuildState.garage_yaw,
		"pitch_deg": BuildState.garage_pitch,
		"distance": BuildState.garage_distance,
		"target_x": BuildState.garage_target_x,
		"target_y": BuildState.garage_target_y,
		"target_z": BuildState.garage_target_z,
	})
	_apply_slot_xray()
	for other in world.find_children("*", "Camera3D", true, false):
		if other != cam:
			(other as Camera3D).current = false
	cam.make_current()


func _build_ui() -> void:
	ui = load("res://scripts/ui/garage_ui.gd").new()
	ui.name = "GarageUI"
	ui.bind(self)
	$UI.add_child(ui)
	orbit.set_ui_blocker(func() -> bool:
		var h := get_viewport().gui_get_hovered_control()
		return h != null
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("slot_1"):
		select_slot("platform")
	elif event.is_action_pressed("slot_2"):
		select_slot("engine")
	elif event.is_action_pressed("slot_3"):
		select_slot("tires")
	elif event.is_action_pressed("slot_4"):
		select_slot("suspension")
	elif event.is_action_pressed("slot_5"):
		select_slot("body")
	elif event.is_action_pressed("toggle_xray"):
		assembly.toggle_xray()
		BuildState.garage_xray = assembly.xray
		if ui and ui.has_method("refresh"):
			ui.refresh()


func select_slot(slot: String) -> void:
	selected_slot = slot
	preview_id = ""
	BuildState.garage_slot = slot
	var def: Dictionary = PartDatabase.get_slot(slot)
	if def.has("camera"):
		orbit.go_to_slot(def["camera"])
	_apply_slot_xray()
	if ui and ui.has_method("refresh"):
		ui.refresh()


func preview_part(pid: String) -> void:
	preview_id = pid
	if ui and ui.has_method("refresh"):
		ui.refresh()


func install_part(pid: String) -> void:
	var part: Dictionary = PartDatabase.get_part(pid)
	var slot := str(part.get("slot", selected_slot))
	BuildState.set_part(slot, pid)
	_refresh_car(slot)
	preview_id = ""
	if ui and ui.has_method("refresh"):
		ui.refresh()


func restore_stock() -> void:
	BuildState.restore_stock()
	_refresh_car()
	if ui and ui.has_method("refresh"):
		ui.refresh()


func set_compare() -> void:
	BuildState.set_compare_from_current()
	if ui and ui.has_method("refresh"):
		ui.refresh()


func _refresh_car(animate_slot: String = "") -> void:
	var spec := BuildState.current_spec()
	assembly.setup(spec, animate_slot)
	_apply_slot_xray()
	_store_orbit()
	BuildState.save()


func current_and_preview_specs() -> Array:
	var cur := BuildState.current_spec()
	var cmp := BuildState.compare_spec()
	var preview: VehicleSpec = cur
	if preview_id != "":
		var b := BuildState.current.duplicate(true)
		var part: Dictionary = PartDatabase.get_part(preview_id)
		b[str(part.get("slot", selected_slot))] = preview_id
		preview = VehicleSpec.from_build(PartDatabase, b)
	return [cur, cmp, preview]


func _show_data_error() -> void:
	var l := UiTheme.label(Locale.t("data_error") + "\n" + "\n".join(PartDatabase.errors), 16, Color(1, 0.4, 0.35))
	l.position = Vector2(40, 80)
	$UI.add_child(l)


func _apply_slot_xray() -> void:
	if assembly == null:
		return
	if selected_slot == "engine" or selected_slot == "suspension":
		assembly.apply_xray(true)
	else:
		assembly.apply_xray(BuildState.garage_xray)


func _store_orbit() -> void:
	if orbit == null:
		return
	var snap: Dictionary = orbit.snapshot()
	BuildState.garage_yaw = float(snap.get("yaw_deg", 35.0))
	BuildState.garage_pitch = float(snap.get("pitch_deg", 18.0))
	BuildState.garage_distance = float(snap.get("distance", 6.0))
	BuildState.garage_target_x = float(snap.get("target_x", 0.0))
	BuildState.garage_target_y = float(snap.get("target_y", 0.45))
	BuildState.garage_target_z = float(snap.get("target_z", 0.0))
	BuildState.garage_slot = selected_slot


func go_maps() -> void:
	if not PartDatabase.valid:
		return
	_store_orbit()
	BuildState.save()
	request_maps.emit()


func _exit_tree() -> void:
	_store_orbit()
	BuildState.save()
