extends Node

const SAVE_PATH := "user://leiku_save.json"

var lang: String = "fr"
var lang_chosen: bool = false
var diff: int = 1 # 0=Recluta, 1=Detective, 2=Inspector
var theme_idx: int = 0
var xp: int = 0
var solved: Dictionary = {}
var daily_solved: Dictionary = {}
var last_case_id: int = 0


func _ready() -> void:
	load_save()


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	lang = str(parsed.get("lang", "fr"))
	lang_chosen = bool(parsed.get("lang_chosen", false))
	diff = int(parsed.get("diff", 1))
	theme_idx = int(parsed.get("theme_idx", 0))
	xp = int(parsed.get("xp", 0))
	solved = parsed.get("solved", {})
	daily_solved = parsed.get("daily_solved", {})
	last_case_id = int(parsed.get("last_case_id", 0))


func write_save() -> void:
	var payload := {
		"lang": lang,
		"lang_chosen": lang_chosen,
		"diff": diff,
		"theme_idx": theme_idx,
		"xp": xp,
		"solved": solved,
		"daily_solved": daily_solved,
		"last_case_id": last_case_id
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload))


func mark_case_solved(case_id: int, elapsed_sec: int, is_daily: bool = false) -> int:
	var key := str(case_id)
	var gained := 120 + (diff * 40)
	if not solved.has(key):
		xp += gained
		solved[key] = {"time": elapsed_sec}
	else:
		gained = 35
		xp += gained
		var prev := int(solved[key].get("time", 99999))
		if elapsed_sec < prev:
			solved[key]["time"] = elapsed_sec
	if is_daily:
		var dt := Time.get_date_dict_from_system()
		var dkey := "%04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]]
		daily_solved[dkey] = true
	last_case_id = case_id
	write_save()
	return gained


func is_case_solved(case_id: int) -> bool:
	return solved.has(str(case_id))


func reset_progress() -> void:
	solved.clear()
	daily_solved.clear()
	xp = 0
	last_case_id = 0
	write_save()
