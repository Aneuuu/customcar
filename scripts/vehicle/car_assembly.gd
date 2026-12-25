class_name CarAssembly
extends Node3D

var spec: VehicleSpec
var xray: bool = false
var _platform: Node3D
var _shell: Node3D
var _engine: Node3D
var _wheels: Array[Node3D] = []
var _rims: Array[Node3D] = []
var _tires: Array[Node3D] = []
var _struts: Array[Node3D] = []
var _coils: Array[Node3D] = []
var _steering: Node3D
var _panel: Node3D
var _splitter: Node3D
var _wing: Node3D
var _spin: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _anim_from: Dictionary = {}
var _anim_t: float = 1.0
const INSTALL_TIME := 0.4


func setup(p_spec: VehicleSpec, animate_slot: String = "") -> void:
	spec = p_spec
	_clear()
	_platform = _instance(spec.platform_model)
	if _platform == null:
		return
	add_child(_platform)
	_shell = _mount("mount_shell", spec.shell_model)
	_engine = _mount("mount_engine", spec.engine_model)
	_steering = _mount("mount_steering", spec.steering_model)
	_wheels.clear()
	_rims.clear()
	_tires.clear()
	_struts.clear()
	_coils.clear()
	var hubs := ["mount_hub_fl", "mount_hub_fr", "mount_hub_rl", "mount_hub_rr"]
	var struts := ["mount_strut_fl", "mount_strut_fr", "mount_strut_rl", "mount_strut_rr"]
	for i in 4:
		var hub := _find(hubs[i])
		var tire := _instance(spec.tire_model_path)
		var rim := _instance(spec.rim_model_path)
		if hub and tire:
			hub.add_child(tire)
			if spec.is_left(i):
				tire.rotate_object_local(Vector3.UP, PI)
			_tires.append(tire)
			_wheels.append(hub)
		else:
			_tires.append(null)
			_wheels.append(hub)
		if hub and rim:
			hub.add_child(rim)
			if spec.is_left(i):
				rim.rotate_object_local(Vector3.UP, PI)
			_rims.append(rim)
		else:
			_rims.append(null)
		var st := _find(struts[i])
		var strut_vis := _instance(spec.susp_model)
		if st and strut_vis:
			st.add_child(strut_vis)
			_struts.append(strut_vis)
			var coil_n := _find_named(strut_vis, "coil")
			if coil_n:
				coil_n.position.x = -0.16 if spec.is_left(i) else 0.16
			_coils.append(coil_n)
		else:
			_struts.append(null)
			_coils.append(null)
	if spec.show_light_panel:
		_panel = _mount("mount_shell", spec.panel_model)
		if _panel:
			_panel.position = Vector3(0, 0.15, 0.55)
	_set_rear_seats(spec.show_rear_seats)
	if spec.show_aero:
		_splitter = _mount("mount_aero_front", spec.splitter_model)
		_wing = _mount("mount_aero_rear", spec.wing_model)
	apply_xray(xray)
	_apply_garage_drop()
	if animate_slot != "":
		_start_install(animate_slot)


func apply_xray(on: bool) -> void:
	xray = on
	_set_shell_alpha(0.28 if on else 1.0)


func toggle_xray() -> void:
	apply_xray(not xray)


func _apply_garage_drop() -> void:
	if spec == null or spec.drop_m <= 1e-4:
		return
	if get_parent() is VehicleController:
		return
	if _platform:
		_platform.position.y = -spec.drop_m
	for hub in _wheels:
		if hub:
			hub.position.y += spec.drop_m


func sync_from_vehicle(veh: VehicleController, dt: float) -> void:
	if veh == null or spec == null:
		return
	for i in 4:
		if i < _wheels.size() and _wheels[i]:
			var hub := _wheels[i]
			hub.position.y = veh.wheel_visual_y[i]
			if spec.is_front(i):
				hub.rotation.y = -veh.steer_angle[i]
			_spin[i] = fmod(_spin[i] + veh.omega[i] * dt, TAU)
			if i < _tires.size() and _tires[i]:
				_tires[i].rotation.x = _spin[i]
			if i < _rims.size() and _rims[i]:
				_rims[i].rotation.x = _spin[i]
		if i < _coils.size() and _coils[i]:
			var x := veh.compression[i]
			var L0 := spec.L0_at(i)
			var s := clampf(1.0 - x / maxf(L0, 0.05), 0.35, 1.15)
			_coils[i].scale.y = s
	if _steering and spec.steer_max > 1e-4:
		var avg := (veh.steer_angle[0] + veh.steer_angle[1]) * 0.5
		_steering.rotation.z = -(avg / spec.steer_max) * PI * 0.5


func driver_camera_node() -> Node3D:
	return _find("cam_driver")


func _process(dt: float) -> void:
	if _anim_t < 1.0:
		_anim_t = minf(1.0, _anim_t + dt / INSTALL_TIME)
		var k := _anim_t * _anim_t * (3.0 - 2.0 * _anim_t)
		for node in _anim_from:
			var n: Node3D = node
			var start: Vector3 = _anim_from[node]
			n.position = start.lerp(Vector3.ZERO, k)


func _start_install(slot: String) -> void:
	_anim_from.clear()
	_anim_t = 0.0
	var node: Node3D
	var dir := Vector3(0, 0.6, 0)
	match slot:
		"engine":
			node = _engine
			dir = Vector3(0, 0.5, -0.4)
		"tires":
			for t in _tires:
				if t:
					_anim_from[t] = Vector3(0.4, 0, 0)
			return
		"suspension":
			for s in _struts:
				if s:
					_anim_from[s] = Vector3(0, 0.4, 0)
			return
		"body":
			node = _shell
			dir = Vector3(0, 0.8, 0)
		"platform":
			node = _platform
			dir = Vector3(0, -0.4, 0)
		_:
			return
	if node:
		_anim_from[node] = dir
		node.position = dir


func _set_rear_seats(show: bool) -> void:
	var n := _find("vis_seats_rear")
	if n:
		n.visible = show


func _set_shell_alpha(a: float) -> void:
	if _shell == null:
		return
	_tint(_shell, a)


func _tint(n: Node, a: float) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if str(mi.name).begins_with("vis_shell") or str(mi.name).begins_with("vis_glass"):
			# Opaque means the authored GLB material; the override exists only for the cutaway view.
			mi.material_override = null
			var src := mi.get_active_material(0) as BaseMaterial3D
			if a < 0.99 and src:
				var mat := src.duplicate() as BaseMaterial3D
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = minf(mat.albedo_color.a, a)
				mi.material_override = mat
	for c in n.get_children():
		_tint(c, a)


func _mount(empty_name: String, path: String) -> Node3D:
	var parent := _find(empty_name)
	var node := _instance(path)
	if parent and node:
		parent.add_child(node)
	elif node:
		add_child(node)
	return node


func _find(node_name: String) -> Node3D:
	if _platform:
		var n := _platform.find_child(node_name, true, false)
		if n is Node3D:
			return n
	var n2 := find_child(node_name, true, false)
	return n2 as Node3D


func _find_named(root: Node, node_name: String) -> Node3D:
	if root == null:
		return null
	if root.name == node_name and root is Node3D:
		return root
	var n := root.find_child(node_name, true, false)
	return n as Node3D


func _instance(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var packed := load(path)
	if packed is PackedScene:
		return (packed as PackedScene).instantiate() as Node3D
	return null


func _clear() -> void:
	for c in get_children():
		c.queue_free()
	_platform = null
	_shell = null
	_engine = null
	_steering = null
	_panel = null
	_splitter = null
	_wing = null
