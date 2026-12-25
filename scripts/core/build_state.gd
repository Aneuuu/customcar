extends Node

signal build_changed
signal compare_changed
signal save_repaired(backup_path: String)

const SAVE_PATH := "user://save.json"

var current: Dictionary = {}
var compare: Dictionary = {}
var best: Dictionary = {} # key -> Dictionary of results
var camera_mode: String = "chase"
var assists: bool = true
var garage_xray: bool = false
var garage_slot: String = "platform"
var garage_yaw: float = 35.0
var garage_pitch: float = 18.0
var garage_distance: float = 6.0
var garage_target_x: float = 0.0
var garage_target_y: float = 0.45
var garage_target_z: float = 0.0
var save_path: String = SAVE_PATH


func _ready() -> void:
	load_save()
	if current.is_empty():
		reset_default()
		save()


func reset_default() -> void:
	current = PartDatabase.default_build()
	compare = current.duplicate(true)
	best = {}
	camera_mode = "chase"
	assists = true
	garage_xray = false
	build_changed.emit()
	compare_changed.emit()


func set_part(slot: String, part_id: String) -> void:
	if slot == "platform":
		current["platform"] = part_id
	else:
		current[slot] = part_id
	var errs: PackedStringArray = PartDatabase.validate_build(current)
	if not errs.is_empty():
		push_warning("build warnings: %s" % ", ".join(errs))
	save()
	build_changed.emit()


func restore_stock() -> void:
	current = PartDatabase.stock_build(str(current.get("platform", "pf_rwd_coupe")))
	save()
	build_changed.emit()


func set_compare_from_current() -> void:
	compare = current.duplicate(true)
	save()
	compare_changed.emit()


func swap_current_and_compare() -> void:
	var tmp := current
	current = compare
	compare = tmp
	save()
	build_changed.emit()
	compare_changed.emit()


func current_spec() -> VehicleSpec:
	return VehicleSpec.from_build(PartDatabase, current)


func compare_spec() -> VehicleSpec:
	return VehicleSpec.from_build(PartDatabase, compare)


func record_result(map_id: String, build: Dictionary, metrics: Dictionary) -> void:
	for m in metrics:
		record_metric(map_id, build, str(m), metrics[m])


func record_metric(map_id: String, build: Dictionary, metric: String, neu: Variant) -> void:
	if not _is_score_value(neu):
		return
	var key := _result_key(map_id, build)
	var prev: Dictionary = best.get(key, {})
	if _better(metric, neu, prev.get(metric, null)):
		prev[metric] = neu
		best[key] = prev
		save()


func get_best(map_id: String, build: Dictionary) -> Dictionary:
	return best.get(_result_key(map_id, build), {})


func _is_score_value(neu: Variant) -> bool:
	if neu == null:
		return false
	if typeof(neu) == TYPE_FLOAT or typeof(neu) == TYPE_INT:
		return float(neu) >= 0.0
	return false


func _result_key(map_id: String, build: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s" % [
		map_id,
		build.get("platform", ""),
		build.get("engine", ""),
		build.get("tires", ""),
		build.get("suspension", ""),
		build.get("body", ""),
	]


func _better(metric: String, neu: Variant, old: Variant) -> bool:
	if not _is_score_value(neu):
		return false
	var n := float(neu)
	if old == null or not _is_score_value(old):
		return true
	var o := float(old)
	match metric:
		"vmax", "trap_speed", "lat_g":
			return n > o
		"time_0_100", "time_0_60", "time_quarter", "brake_100_0", "best_lap", "lap", "time_0_100_asphalt", "time_0_100_gravel", "brake_100_0_asphalt", "brake_100_0_gravel":
			return n < o
		_:
			var _never: String = metric
			return n < o


func save() -> void:
	var doc := {
		"current": current,
		"compare": compare,
		"best": best,
		"camera_mode": camera_mode,
		"assists": assists,
		"garage_xray": garage_xray,
		"garage_slot": garage_slot,
		"garage_yaw": garage_yaw,
		"garage_pitch": garage_pitch,
		"garage_distance": garage_distance,
		"garage_target_x": garage_target_x,
		"garage_target_y": garage_target_y,
		"garage_target_z": garage_target_z,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(doc, "\t"))


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		reset_default()
		return
	var txt := FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		_backup_and_reset()
		return
	var doc: Dictionary = parsed
	current = doc.get("current", {})
	compare = doc.get("compare", {})
	best = doc.get("best", {})
	camera_mode = str(doc.get("camera_mode", "chase"))
	assists = bool(doc.get("assists", true))
	garage_xray = bool(doc.get("garage_xray", false))
	garage_slot = str(doc.get("garage_slot", "platform"))
	garage_yaw = float(doc.get("garage_yaw", 35.0))
	garage_pitch = float(doc.get("garage_pitch", 18.0))
	garage_distance = float(doc.get("garage_distance", 6.0))
	garage_target_x = float(doc.get("garage_target_x", 0.0))
	garage_target_y = float(doc.get("garage_target_y", 0.45))
	garage_target_z = float(doc.get("garage_target_z", 0.0))
	if PartDatabase.validate_build(current).size() > 0 or PartDatabase.validate_build(compare).size() > 0:
		_backup_and_reset()
		return
	if current.is_empty():
		reset_default()


func _backup_and_reset() -> void:
	var bak := save_path + ".bad." + str(Time.get_unix_time_from_system())
	if FileAccess.file_exists(save_path):
		var src := FileAccess.get_file_as_string(save_path)
		var f := FileAccess.open(bak, FileAccess.WRITE)
		if f:
			f.store_string(src)
	reset_default()
	save()
	save_repaired.emit(bak)
