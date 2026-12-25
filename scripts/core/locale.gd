extends Node

var S: Dictionary = {}


func _ready() -> void:
	var txt := FileAccess.get_file_as_string("res://data/ui_strings.json")
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		S = parsed


func t(key: String) -> String:
	return str(S.get(key, key))


func quality_label(q: String) -> String:
	match q:
		"official":
			return t("quality_official")
		"third_party":
			return t("quality_third_party")
		"derived":
			return t("quality_derived")
		"unverified":
			return t("quality_unverified")
		"tuned":
			return t("quality_tuned")
		_:
			return q


func stage_name(tier: int) -> String:
	match clampi(tier, 0, 3):
		0:
			return t("stage_0")
		1:
			return t("stage_1")
		2:
			return t("stage_2")
		3:
			return t("stage_3")
		_:
			return t("stage_0")
