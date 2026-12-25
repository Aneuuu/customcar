extends Node

## Headed stills. Saves PNG under user://shots.


func _ready() -> void:
	InputSetup.ensure()
	BuildState.camera_mode = "chase"
	await get_tree().process_frame
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	await _shot_garage(dir)
	await _shot_drive(dir, DrivingCamera.MODE_CHASE, "/drive_chase.png")
	await _shot_drive(dir, DrivingCamera.MODE_DRIVER, "/drive_hood.png")
	print("screenshots written to ", ProjectSettings.globalize_path(dir))
	get_tree().quit(0)


func _shot_garage(dir: String) -> void:
	var g := preload("res://scenes/garage/garage.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	await get_tree().process_frame
	for cam in g.find_children("*", "Camera3D", true, false):
		var c := cam as Camera3D
		c.current = c.name == "Camera3D"
		if c.current:
			c.make_current()
	await get_tree().create_timer(2.5).timeout
	await _save(dir + "/garage.png")
	g.queue_free()
	await get_tree().process_frame


func _shot_drive(dir: String, mode: int, file: String) -> void:
	BuildState.camera_mode = "driver" if mode == DrivingCamera.MODE_DRIVER else "chase"
	var d := preload("res://scenes/maps/drive_world.tscn").instantiate()
	add_child(d)
	d.start("map_straight")
	await get_tree().process_frame
	if d.cam:
		d.cam.set_mode(mode)
		d.cam.snap()
	await get_tree().create_timer(0.5).timeout
	if d.vehicle:
		d.vehicle.set_test_input(1.0, 0.0, 0.0)
	await get_tree().create_timer(1.6).timeout
	await _save(dir + file)
	d.queue_free()
	await get_tree().process_frame


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("saved ", path, " ", img.get_width(), "x", img.get_height())
