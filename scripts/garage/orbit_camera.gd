class_name OrbitCamera
extends Node3D

@export var target: Node3D
@export var min_distance: float = 2.0
@export var max_distance: float = 7.2
@export var min_pitch_deg: float = -5.0
@export var max_pitch_deg: float = 80.0
@export var deg_per_pixel: float = 0.3
@export var smooth: float = 10.0

var yaw: float = deg_to_rad(35.0)
var pitch: float = deg_to_rad(18.0)
var distance: float = 6.0
var target_offset: Vector3 = Vector3(0, 0.5, 0)

var _yaw: float
var _pitch: float
var _dist: float
var _look: Vector3
var _slot_tween: bool = false
var _ui_blocker: Callable = Callable()
@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	_yaw = yaw
	_pitch = pitch
	_dist = distance
	if camera:
		camera.current = true


func set_ui_blocker(cb: Callable) -> void:
	_ui_blocker = cb


func jump() -> void:
	_yaw = yaw
	_pitch = pitch
	_dist = distance
	_apply(1.0)


func snapshot() -> Dictionary:
	return {
		"yaw_deg": rad_to_deg(_yaw),
		"pitch_deg": rad_to_deg(_pitch),
		"distance": _dist,
		"target_x": target_offset.x,
		"target_y": target_offset.y,
		"target_z": target_offset.z,
	}


func restore_from(cam: Dictionary) -> void:
	yaw = deg_to_rad(float(cam.get("yaw_deg", 35.0)))
	pitch = deg_to_rad(float(cam.get("pitch_deg", 18.0)))
	distance = float(cam.get("distance", 6.0))
	target_offset = Vector3(
		float(cam.get("target_x", 0.0)),
		float(cam.get("target_y", 0.5)),
		float(cam.get("target_z", 0.0))
	)
	jump()


func go_to_slot(cam: Dictionary) -> void:
	yaw = deg_to_rad(float(cam.get("yaw_deg", 35.0)))
	pitch = deg_to_rad(float(cam.get("pitch_deg", 18.0)))
	distance = float(cam.get("distance", 6.0))
	target_offset = Vector3(
		float(cam.get("target_x", 0.0)),
		float(cam.get("target_y", 0.5)),
		float(cam.get("target_z", 0.0))
	)
	_slot_tween = true


func _unhandled_input(event: InputEvent) -> void:
	if _over_ui():
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_slot_tween = false
		yaw -= deg_to_rad(deg_per_pixel) * event.relative.x
		pitch += deg_to_rad(deg_per_pixel) * event.relative.y
		pitch = clampf(pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance - 0.35, min_distance, max_distance)
			_slot_tween = false
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance + 0.35, min_distance, max_distance)
			_slot_tween = false


func _process(dt: float) -> void:
	var k := 1.0 - exp(-smooth * dt)
	if _slot_tween:
		var slot_k := 1.0 - exp(- (1.0 / 0.4) * 4.0 * dt)
		_yaw = lerp_angle(_yaw, yaw, slot_k)
		_pitch = lerpf(_pitch, pitch, slot_k)
		_dist = lerpf(_dist, distance, slot_k)
		if absf(wrapf(_yaw - yaw, -PI, PI)) < 0.01 and absf(_pitch - pitch) < 0.01 and absf(_dist - distance) < 0.02:
			_slot_tween = false
	else:
		_yaw = lerp_angle(_yaw, yaw, k)
		_pitch = lerpf(_pitch, pitch, k)
		_dist = lerpf(_dist, distance, k)
	_apply(k)


func _apply(_k: float) -> void:
	var focus := Vector3.ZERO
	if target:
		focus = target.global_position
	focus += target_offset
	_look = _look.lerp(focus, 1.0 - exp(-smooth * get_process_delta_time())) if _look != Vector3.ZERO else focus
	var dir := Vector3(
		sin(_yaw) * cos(_pitch),
		sin(_pitch),
		cos(_yaw) * cos(_pitch)
	)
	var pos := _look + dir * _dist
	pos.y = maxf(pos.y, 0.15)
	global_position = pos
	look_at(_look, Vector3.UP)


func _over_ui() -> bool:
	if _ui_blocker.is_valid():
		return _ui_blocker.call()
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null
