class_name JsonUtil
extends RefCounted


static func load_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("missing file %s" % path)
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("not an object: %s" % path)
		return {}
	return parsed


static func v(spec: Dictionary, key: String, default: float = 0.0) -> float:
	if not spec.has(key):
		return default
	var item: Variant = spec[key]
	if typeof(item) == TYPE_DICTIONARY and item.has("v"):
		return float(item["v"])
	if typeof(item) in [TYPE_FLOAT, TYPE_INT]:
		return float(item)
	return default


static func q(spec: Dictionary, key: String) -> String:
	if not spec.has(key):
		return ""
	var item: Variant = spec[key]
	if typeof(item) == TYPE_DICTIONARY:
		return str(item.get("q", ""))
	return ""


static func src(spec: Dictionary, key: String) -> Variant:
	if not spec.has(key):
		return null
	var item: Variant = spec[key]
	if typeof(item) == TYPE_DICTIONARY:
		return item.get("src", null)
	return null


static func extra(spec: Dictionary, key: String, field: String, default: Variant = null) -> Variant:
	if not spec.has(key):
		return default
	var item: Variant = spec[key]
	if typeof(item) == TYPE_DICTIONARY:
		return item.get(field, default)
	return default


static func numbered_list(item: Variant) -> Array[float]:
	var out: Array[float] = []
	var raw: Variant = item
	if typeof(item) == TYPE_DICTIONARY and item.has("v"):
		raw = item["v"]
	if typeof(raw) != TYPE_ARRAY:
		return out
	for x in raw:
		out.append(float(x))
	return out
