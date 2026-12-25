extends Node

enum State { GARAGE, MAP_SELECT, DRIVING }

var state: State = State.GARAGE
var world: Node
var ui: CanvasLayer
var fade: ColorRect


func _ready() -> void:
	InputSetup.ensure()
	world = $World
	ui = $UI
	_make_fade()
	_go_garage()


func _make_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	add_child(layer)


func _clear_world() -> void:
	for c in world.get_children():
		c.queue_free()
	for c in ui.get_children():
		c.queue_free()
	get_tree().paused = false


func _go_garage() -> void:
	_clear_world()
	state = State.GARAGE
	var g := preload("res://scenes/garage/garage.tscn").instantiate()
	world.add_child(g)
	g.request_maps.connect(_go_maps)


func _go_maps() -> void:
	_clear_world()
	state = State.MAP_SELECT
	var sel = load("res://scripts/ui/map_select.gd").new()
	ui.add_child(sel)
	sel.chosen.connect(_go_drive)
	sel.back.connect(_go_garage)


func _go_drive(map_id: String) -> void:
	_clear_world()
	state = State.DRIVING
	var d := preload("res://scenes/maps/drive_world.tscn").instantiate()
	world.add_child(d)
	d.start(map_id)
	d.request_garage.connect(_go_garage)
	d.request_maps.connect(_go_maps)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and state == State.MAP_SELECT:
		_go_garage()
