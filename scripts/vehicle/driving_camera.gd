class_name DrivingCamera
extends Node3D

const MODE_CHASE := 0
const MODE_HOOD := 1
const CHASE_BACK := 5.5
const CHASE_UP := 1.8

var mode: int = MODE_CHASE
var vehicle: VehicleController
var assembly: CarAssembly
var chase: Camera3D
var hood: Camera3D
var chase_pos: Vector3 = Vector3.ZERO
var snap_next: bool = true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	chase = Camera3D.new()
	chase.name = "ChaseCamera"
	chase.fov = 65.0
	chase.current = true
	add_child(chase)
	hood = Camera3D.new()
	hood.name = "DriverCamera"
	hood.fov = 70.0
	hood.near = 0.05
	hood.current = false
	add_child(hood)


func set_mode(m: int) -> void:
	mode = m
	var use_hood := mode == MODE_HOOD
	if hood:
		hood.current = use_hood
	if chase:
		chase.current = not use_hood
	BuildState.camera_mode = "driver" if use_hood else "chase"
	BuildState.save()


func toggle() -> void:
	set_mode(MODE_HOOD if mode == MODE_CHASE else MODE_CHASE)


func snap() -> void:
	snap_next = true


func _process(dt: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var xf := vehicle.get_global_transform_interpolated()
	var speed := absf(vehicle.speed_kmh())
	if mode == MODE_CHASE:
		var desired := xf.origin + xf.basis.z * CHASE_BACK + Vector3.UP * CHASE_UP
		if snap_next:
			chase_pos = desired
			snap_next = false
		else:
			var k := 1.0 - exp(-6.0 * maxf(dt, 0.0001))
			chase_pos = chase_pos.lerp(desired, k)
		var look_at_pt := xf.origin + Vector3.UP * 1.1 - xf.basis.z * 4.0
		var from := xf.origin + Vector3.UP * 1.2
		var cam_pos := _blocked(from, chase_pos)
		chase.global_position = cam_pos
		if chase.global_position.distance_to(look_at_pt) > 0.01:
			chase.look_at(look_at_pt, Vector3.UP)
		chase.fov = lerpf(65.0, 78.0, clampf(speed / 200.0, 0.0, 1.0))
	else:
		var cam_n: Node3D = null
		if assembly:
			cam_n = assembly.driver_camera_node()
		if cam_n:
			hood.global_transform = cam_n.get_global_transform_interpolated()
		else:
			hood.global_position = xf.origin + xf.basis * Vector3(-0.32, 0.62, 0.08)
			var ahead := xf.origin - xf.basis.z * 8.0 + Vector3.UP * 0.4
			if hood.global_position.distance_to(ahead) > 0.01:
				hood.look_at(ahead, Vector3.UP)
		hood.fov = 70.0
		hood.near = 0.05


func _blocked(from: Vector3, desired: Vector3) -> Vector3:
	if vehicle == null:
		return desired
	var space := vehicle.get_world_3d().direct_space_state
	if space == null:
		return desired
	var query := PhysicsRayQueryParameters3D.create(from, desired)
	query.exclude = [vehicle.get_rid()]
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return desired
	var nrm: Vector3 = hit.normal
	return hit.position + nrm * 0.25
