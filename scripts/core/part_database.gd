extends Node

signal validation_finished(ok: bool, errors: PackedStringArray)

var constants: Dictionary = {}
var slots: Array = []
var surfaces: Dictionary = {}
var maps: Array = []
var parts: Dictionary = {} # id -> dict
var parts_by_slot: Dictionary = {} # slot -> Array
var transmissions: Dictionary = {}
var errors: PackedStringArray = []
var valid: bool = false

const REQUIRED_COMMON := ["schema_version", "id", "slot", "tier", "display_name", "model", "spec"]
const QUALITY_NEED_SRC := ["official", "third_party", "derived"]


func _ready() -> void:
	reload()


func reload() -> void:
	errors.clear()
	parts.clear()
	parts_by_slot.clear()
	transmissions.clear()
	constants = JsonUtil.load_dict("res://data/constants.json")
	var slots_doc := JsonUtil.load_dict("res://data/slots.json")
	slots = slots_doc.get("slots", [])
	var surf_doc := JsonUtil.load_dict("res://data/surfaces.json")
	surfaces = surf_doc.get("surfaces", {})
	var maps_doc := JsonUtil.load_dict("res://data/maps.json")
	maps = maps_doc.get("maps", [])
	_load_dir("res://data/parts")
	_load_transmissions("res://data/transmissions")
	_validate_all()
	valid = errors.is_empty()
	validation_finished.emit(valid, errors)
	if not valid:
		for e in errors:
			push_error(e)


func get_part(id: String) -> Dictionary:
	return parts.get(id, {})


func get_parts_in_slot(slot: String) -> Array:
	return parts_by_slot.get(slot, [])


func get_slot(slot_id: String) -> Dictionary:
	for s in slots:
		if str(s.get("id", "")) == slot_id:
			return s
	return {}


func get_surface(name: StringName) -> Dictionary:
	return surfaces.get(String(name), surfaces.get("asphalt", {}))


func get_map(id: String) -> Dictionary:
	for m in maps:
		if str(m.get("id", "")) == id:
			return m
	return {}


func stock_build(platform_id: String) -> Dictionary:
	var p: Dictionary = get_part(platform_id)
	var stock: Dictionary = p.get("spec", {}).get("stock", {})
	return {
		"platform": platform_id,
		"engine": str(stock.get("engine", "")),
		"tires": str(stock.get("tires", "")),
		"suspension": str(stock.get("suspension", "")),
		"body": str(stock.get("body", "")),
	}


func default_build() -> Dictionary:
	return stock_build("pf_rwd_coupe")


func is_stock_part(platform_id: String, slot: String, part_id: String) -> bool:
	if slot == "platform":
		return part_id == platform_id
	var stock := stock_build(platform_id)
	return str(stock.get(slot, "")) == part_id


func build_tier(build: Dictionary) -> int:
	var platform_id := str(build.get("platform", ""))
	var tier := 0
	for slot in ["platform", "engine", "tires", "suspension", "body"]:
		var pid := str(build.get(slot, ""))
		var part: Dictionary = get_part(pid)
		if part.is_empty():
			continue
		var t := int(part.get("tier", 0))
		if is_stock_part(platform_id, slot, pid):
			t = 0
		elif slot == "engine" and not is_stock_part(platform_id, "engine", pid):
			t = maxi(t, 1)
		tier = maxi(tier, t)
	return tier


func validate_build(build: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for slot in ["platform", "engine", "tires", "suspension", "body"]:
		var pid := str(build.get(slot, ""))
		if not parts.has(pid):
			out.append("unknown part %s in slot %s" % [pid, slot])
			continue
		var part: Dictionary = parts[pid]
		if str(part.get("slot", "")) != slot:
			out.append("part %s is not a %s" % [pid, slot])
		var fits: Array = part.get("fits", ["*"])
		if not _fits(fits, str(build.get("platform", ""))):
			out.append("part %s does not fit %s" % [pid, build.get("platform", "")])
		for req in part.get("requires", []):
			if not _build_has(build, str(req)):
				out.append("part %s requires %s" % [pid, req])
		for c in part.get("conflicts", []):
			if _build_has(build, str(c)):
				out.append("part %s conflicts with %s" % [pid, c])
	return out


func validate_mutated(file_path: String, mutated: Dictionary) -> PackedStringArray:
	var bak := errors
	errors = PackedStringArray()
	_validate_part(file_path, mutated)
	var result := errors
	errors = bak
	return result


func _build_has(build: Dictionary, token: String) -> bool:
	if token.begins_with("slot:"):
		return true
	for slot in ["platform", "engine", "tires", "suspension", "body"]:
		if str(build.get(slot, "")) == token:
			return true
	return false


func _fits(fits: Array, platform_id: String) -> bool:
	if fits.is_empty() or (fits.size() == 1 and str(fits[0]) == "*"):
		return true
	return platform_id in fits


func _load_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		errors.append("cannot open %s" % path)
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			_load_dir(child)
		elif name.ends_with(".json"):
			var doc := JsonUtil.load_dict(child)
			if doc.is_empty():
				errors.append("%s is empty or invalid JSON" % child)
			else:
				_register_part(child, doc)
		name = dir.get_next()
	dir.list_dir_end()


func _load_transmissions(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		errors.append("cannot open %s" % path)
		return
	for fname in dir.get_files():
		if not fname.ends_with(".json"):
			continue
		var full := path.path_join(fname)
		var doc := JsonUtil.load_dict(full)
		var tid := str(doc.get("id", ""))
		if tid.is_empty():
			errors.append("%s missing id" % full)
			continue
		transmissions[tid] = doc
		_check_quality_fields(full, doc, ["gears", "reverse", "final_drive", "final_drive_reverse"])


func _register_part(path: String, doc: Dictionary) -> void:
	var pid := str(doc.get("id", ""))
	if pid.is_empty():
		errors.append("%s missing id" % path)
		return
	if parts.has(pid):
		errors.append("duplicate id %s in %s" % [pid, path])
		return
	doc["_file"] = path
	parts[pid] = doc
	var slot := str(doc.get("slot", ""))
	if not parts_by_slot.has(slot):
		parts_by_slot[slot] = []
	parts_by_slot[slot].append(doc)


func _validate_all() -> void:
	for pid in parts:
		_validate_part(str(parts[pid].get("_file", pid)), parts[pid])
	for slot_def in slots:
		var sid := str(slot_def.get("id", ""))
		if not parts_by_slot.has(sid) or parts_by_slot[sid].is_empty():
			errors.append("slot %s has no parts" % sid)
	_validate_cross_refs()


func _validate_part(path: String, doc: Dictionary) -> void:
	for k in REQUIRED_COMMON:
		if not doc.has(k):
			errors.append("%s missing field %s" % [path, k])
	var spec: Dictionary = doc.get("spec", {})
	if typeof(spec) != TYPE_DICTIONARY:
		errors.append("%s spec must be an object" % path)
		return
	_scan_quality(path, spec)
	var effects: Variant = doc.get("effects", [])
	if typeof(effects) == TYPE_ARRAY:
		var set_targets := {}
		for e in effects:
			if typeof(e) != TYPE_DICTIONARY:
				errors.append("%s effects entry is not an object" % path)
				continue
			var target := str(e.get("target", ""))
			var op := str(e.get("op", ""))
			if target.is_empty() or op.is_empty() or not e.has("v"):
				errors.append("%s effects entry missing target/op/v" % path)
			if op == "set":
				if set_targets.has(target):
					errors.append("%s multiple set on %s" % [path, target])
				set_targets[target] = true
			_check_one_quality(path, "effects.%s" % target, e)
	match str(doc.get("slot", "")):
		"platform":
			_need_keys(path, spec, ["mass_curb_kg", "front_axle_share", "wheelbase_m", "track_front_m", "track_rear_m", "length_m", "width_m", "height_m", "cd", "frontal_area_m2", "steer_max_deg", "drive_front", "drive_rear", "com_height_m", "stock", "visual_mounts"])
			_range(path, spec, "mass_curb_kg", 800, 2500)
			_range(path, spec, "front_axle_share", 0.4, 0.7)
			_range(path, spec, "wheelbase_m", 2.0, 3.2)
		"engine":
			_need_keys(path, spec, ["mass_kg", "peak_power_kw", "peak_torque_nm", "torque_curve", "redline_rpm", "transmission_ref"])
			_range(path, spec, "mass_kg", 50, 400)
			_range(path, spec, "peak_power_kw", 40, 800)
			_range(path, spec, "redline_rpm", 4000, 12000)
			var href := str(spec.get("transmission_ref", ""))
			if not transmissions.has(href) and not href.is_empty():
				# filled after transmissions load; re-checked in _validate_cross_refs
				pass
		"tires":
			_need_keys(path, spec, ["mass_kg", "mu_asphalt", "mu_gravel", "mu_dirt", "rolling_resistance"])
			_range(path, spec, "mass_kg", 5, 30)
			_range(path, spec, "mu_asphalt", 0.3, 2.0)
		"suspension":
			_need_keys(path, spec, ["zeta_bump", "zeta_rebound", "drop_m", "k_wheel_kn_m"])
		"body":
			_need_keys(path, spec, ["mass_delta_kg"])
		_:
			pass


func _validate_cross_refs() -> void:
	for pid in parts:
		var doc: Dictionary = parts[pid]
		if str(doc.get("slot", "")) != "engine":
			continue
		var href := str(doc.get("spec", {}).get("transmission_ref", ""))
		if href.is_empty() or not transmissions.has(href):
			errors.append("%s transmission_ref %s not found" % [doc.get("_file", pid), href])
		var curve: Variant = doc.get("spec", {}).get("torque_curve", {})
		var pts: Variant = curve.get("v", []) if typeof(curve) == TYPE_DICTIONARY else []
		if typeof(pts) != TYPE_ARRAY or pts.size() < 2:
			errors.append("%s torque_curve needs at least 2 points" % doc.get("_file", pid))


func _need_keys(path: String, spec: Dictionary, keys: Array) -> void:
	for k in keys:
		if not spec.has(k):
			errors.append("%s missing field spec.%s" % [path, k])


func _range(path: String, spec: Dictionary, key: String, lo: float, hi: float) -> void:
	if not spec.has(key):
		return
	var x := JsonUtil.v(spec, key)
	if x < lo or x > hi:
		errors.append("%s field spec.%s value %s out of range [%s, %s]" % [path, key, x, lo, hi])


func _scan_quality(path: String, node: Variant, prefix: String = "spec") -> void:
	if typeof(node) == TYPE_DICTIONARY:
		if node.has("v") and node.has("q"):
			_check_one_quality(path, prefix, node)
			return
		for k in node:
			_scan_quality(path, node[k], "%s.%s" % [prefix, k])
	elif typeof(node) == TYPE_ARRAY:
		var i := 0
		for item in node:
			_scan_quality(path, item, "%s[%d]" % [prefix, i])
			i += 1


func _check_quality_fields(path: String, doc: Dictionary, keys: Array) -> void:
	for k in keys:
		if doc.has(k) and typeof(doc[k]) == TYPE_DICTIONARY:
			_check_one_quality(path, k, doc[k])


func _check_one_quality(path: String, field: String, node: Dictionary) -> void:
	var q := str(node.get("q", ""))
	if q.is_empty():
		errors.append("%s field %s missing q" % [path, field])
		return
	if q in QUALITY_NEED_SRC:
		var src: Variant = node.get("src", null)
		if src == null or str(src) == "":
			errors.append("%s field %s quality %s requires src" % [path, field, q])
