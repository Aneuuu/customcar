extends Node

## Headless-friendly stills. With a display, saves PNG under user://shots.


func _ready() -> void:
	InputSetup.ensure()
	await get_tree().process_frame
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	await _shot_garage(dir)
	await _shot_drive(dir)
	print("screenshots written to ", ProjectSettings.globalize_path(dir))
	get_tree().quit(0)


func _shot_garage(dir: String) -> void:
	var g := preload("res://scenes/garage/garage.tscn").instantiate()
	add_child(g)
	await get_tree().create_timer(1.2).timeout
	_save(dir + "/garage.png")
	g.queue_free()
	await get_tree().process_frame


func _shot_drive(dir: String) -> void:
	var d := preload("res://scenes/maps/drive_world.tscn").instantiate()
	add_child(d)
	d.start("map_straight")
	await get_tree().create_timer(0.6).timeout
	if d.vehicle:
		d.vehicle.set_test_input(1.0, 0.0, 0.0)
	await get_tree().create_timer(1.5).timeout
	_save(dir + "/drive_chase.png")
	if d.cam:
		d.cam.set_mode(DrivingCamera.MODE_HOOD)
	await get_tree().create_timer(0.4).timeout
	_save(dir + "/drive_hood.png")
	d.queue_free()


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("saved ", path)
