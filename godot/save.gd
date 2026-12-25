extends RefCounted
## The saved game: where she is and what she carries, so that closing the game loses nothing but the place inside a
## stage. One file, written when a stage begins, when it ends, and when the window is left or closed. Loading it begins
## that stage from its start (as holding R does), with every color and survivor she had. Rules never read it; main.gd
## does. The endings ever seen are kept apart (epilogue.gd), so a new game does not forget them.

const Sim := preload("res://sim.gd")

const PATH := "user://save.json"
const VERSION := 1
const NEVER_SAVED := ["parkour", "yellow_room"]   # debug rooms


## The saved game, or {} when there is none that can be read.
static func read(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	var stage: Variant = d.get("stage")
	if int(d.get("version", 0)) != VERSION or not stage is String or not Sim.STAGES.has(stage) or NEVER_SAVED.has(stage):
		return {}
	for k: String in ["carry", "bloom"]:
		if not d.get(k) is Dictionary:
			return {}
	for k: String in ["taken", "met", "favorites"]:
		if not d.get(k) is Array:
			return {}
	return d


## Written beside the old file first and then moved over it, so that a game closed mid-write keeps the old one.
static func write(data: Dictionary, path := PATH) -> bool:
	var d := data.duplicate()
	d["version"] = VERSION
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func erase(path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
