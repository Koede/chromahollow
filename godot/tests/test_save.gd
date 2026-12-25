extends SceneTree
## Closing the game and opening it again keeps what she had and where she was.
## Run: godot --headless --path godot -s tests/test_save.gd

const Save := preload("res://save.gd")
const PATH := "user://test_save.json"

var failed := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failed += 1


func open_game() -> Node2D:
	var m: Node2D = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	m.saving = true
	m.save_path = PATH
	return m


func close_game(m: Node2D) -> void:
	m._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	m.free()


func _init() -> void:
	Save.erase(PATH)
	var real: bool = FileAccess.file_exists(Save.PATH)
	var m: Node2D = await open_game()
	check("a test or a debug run does not save", FileAccess.file_exists(Save.PATH) == real)
	check("no save: nothing to load", not m._load_game())

	# in the hub with colors, a survivor met and settings changed
	m.taken = {"red": true, "blue": true, "yellow": true}
	m.met = {"chorister": true}
	m.hollow = true
	m.shapes = false
	m.wheel.favorites[3] = "yellow"
	m.depart_id = "jetty"
	m._begin("home", "", m._hub_carry(""))
	m.bloom = {"red": 0.5}
	close_game(m)

	m = await open_game()
	check("the save loads", m._load_game())
	check("she is back in the hub", m.stage == "home" and m.game.hub != null)
	check("with her colors", m.game.owns("red") and m.game.owns("blue") and m.game.owns("yellow"))
	check("in the order she took them", m.taken.keys() == ["red", "blue", "yellow"])
	check("who she met, the settings and the favorites are kept",
		m.met.has("chorister") and m.hollow and not m.shapes and m.wheel.favorites[3] == "yellow" and m.bloom.red == 0.5)
	check("hollow mode is on in the stage", m.game.iris.hp <= m.game.max_hp() and m.game.hollow)

	# leaving for a world, and closing inside it
	m.game.depart = "green"
	m.game.depart_from = "last_tree"
	m.game.done = true
	m._save_what_follows()
	m.free()   # no close notice at all: what was written at the door is enough
	m = await open_game()
	m._load_game()
	check("a way taken from the hub is saved", m.stage == "green" and m.depart_id == "last_tree" and m.game.owns("blue"))

	# closing on a world's end card leads to the hub, with its color
	m.game.grant("green")
	m.game.done = true
	m._save_what_follows()
	m.free()
	m = await open_game()
	m._load_game()
	check("closed on the end card: in the hub, with the new color", m.stage == "home" and m.game.hub != null and m.game.owns("green"))

	# the first two stages follow each other
	m._new_game()
	m.game.done = true
	m._save_what_follows()
	m.free()
	m = await open_game()
	m._load_game()
	check("after Gray Hollow comes the Red Kingdom", m.stage == "red" and not m.game.has_red)

	# a new game forgets what she had
	m.taken = {"red": true}
	m.met = {"chorister": true}
	m._new_game()
	check("a new game starts in Gray Hollow with nothing", m.stage == "gray" and m.taken.is_empty() and m.met.is_empty() and not m.game.has_red)
	close_game(m)
	check("... and that is what is saved", Save.read(PATH).get("stage") == "gray" and Save.read(PATH).taken.is_empty())

	# a broken or foreign file is no save
	for bad: String in ["", "{", "[1]", "{\"version\":1,\"stage\":\"nowhere\"}", "{\"version\":1,\"stage\":\"gray\"}"]:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		check("not a save: '%s'" % bad, Save.read(PATH).is_empty())
	Save.erase(PATH)
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)
