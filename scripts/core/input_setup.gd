class_name InputSetup
extends RefCounted


static func ensure() -> void:
	_action("throttle", [KEY_W, KEY_UP])
	_action("brake_reverse", [KEY_S, KEY_DOWN])
	_action("steer_left", [KEY_A, KEY_LEFT])
	_action("steer_right", [KEY_D, KEY_RIGHT])
	_action("handbrake", [KEY_SPACE])
	_action("toggle_camera", [KEY_C])
	_action("swap_build", [KEY_B])
	_action("reset_car", [KEY_R])
	_action("toggle_assists", [KEY_T])
	_action("toggle_xray", [KEY_X])
	_action("toggle_telemetry", [KEY_F3])
	_action("pause", [KEY_ESCAPE])
	_action("slot_1", [KEY_1])
	_action("slot_2", [KEY_2])
	_action("slot_3", [KEY_3])
	_action("slot_4", [KEY_4])
	_action("slot_5", [KEY_5])
	_action("zone_1", [KEY_1])
	_action("zone_2", [KEY_2])
	_action("zone_3", [KEY_3])


static func _action(name: String, keys: Array) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		if not InputMap.action_has_event(name, ev):
			InputMap.action_add_event(name, ev)
