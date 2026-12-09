extends RefCounted
## Godot's own file access on Windows will not open a file whose name ends in a dot or a space, or whose stem before
## its first dot, lowercased, is one of thirty device names (Godot 4.7's FileAccessWindows::is_path_invalid). Ten of
## them are wider than the standard's twenty-two (com0, lpt0 and the superscript digits), so an element id like com0
## passes write_refusal and the engine then refuses its file. write_folder refuses such a file before its first write
## on Windows, so a refused write leaves nothing behind; elsewhere the engine writes it, and so does write_folder.

const P = preload("res://tests/paths.gd")

const WORLD := "{\"id\": \"w-1\", \"name\": \"W\"}"

## Paths the engine refuses on Windows, each with the name its reason quotes.
const REFUSED := [
	["elements/character/com0.json", "com0.json"],
	["elements/character/COM0.json", "COM0.json"],
	["elements/character/com¹.json", "com¹.json"],
	["elements/character/LPT³.json", "LPT³.json"],
	["elements/character/lpt0.json", "lpt0.json"],
	["elements/character/con.json", "con.json"],
	["elements/character/nul.x.json", "nul.x.json"],
	["media/aux", "aux"],
	["elements/character/a.json.", "a.json."],
	["elements/character/a.json ", "a.json "],
]
## Paths it opens: a longer stem, a stem that only holds a device name, a name the list does not hold, a dot inside a folder name.
const OPENED := [
	"elements/character/com10.json",
	"elements/character/bob--com0.json",
	"elements/character/com0x.json",
	"elements/character/conin$.json",
	"elements/character/com⁴.json",
	"records/con.d/notes.json",
	"world.json",
]

static func _root() -> String:
	var root := ProjectSettings.globalize_path(P.TMP + "/engine-names")
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root)
	return root

static func _world(ids: Array) -> OWWorld:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	for id: String in ids:
		w.add_element(OWTypes.make("character", {"id": id}))
	return w

func test_the_engine_refuses_the_names_it_keeps_for_devices(t) -> void:
	for pair: Array in REFUSED:
		var why := OWWorld.engine_name_fault(pair[0])
		t.ok(why.contains("\"%s\"" % pair[1]), "%s refused, naming its file: %s" % [pair[0], why])
	t.done()

func test_the_engine_opens_every_other_name(t) -> void:
	for rel: String in OPENED:
		t.eq(OWWorld.engine_name_fault(rel), "", rel)
	t.done()

## The list is the engine's own: on Windows a bare open of each refused name fails, and of each opened name succeeds.
func test_the_list_is_the_engine_s_own(t) -> void:
	if OS.get_name() != "Windows":
		t.skip("Godot keeps this list only on Windows")
		return
	var root := _root()
	for name: String in ["com0.json", "com¹.json", "lpt³.json", "con.json", "nul.x.json"]:
		t.ok(FileAccess.open(root + "/" + name, FileAccess.WRITE) == null, "the engine refuses " + name)
		t.ok(OWWorld.engine_name_fault(name) != "", "and so does the check: " + name)
	for name: String in ["com10.json", "bob--com0.json", "com⁴.json"]:
		var f := FileAccess.open(root + "/" + name, FileAccess.WRITE)
		t.ok(f != null, "the engine opens " + name)
		if f != null:
			f.close()
		t.eq(OWWorld.engine_name_fault(name), "", "and so does the check: " + name)
	P.remove_tree(root)
	t.done()

## The whole write: on Windows refused before the first file, nothing left behind; elsewhere written whole.
func test_write_folder_writes_all_or_nothing(t) -> void:
	var w := _world(["a1", "com0", "z9"])
	t.eq(w.write_refusal(), "", "the standard allows com0")
	var root := _root()
	var err := w.write_folder(root + "/w")
	if OS.get_name() == "Windows":
		t.eq(err, ERR_INVALID_DATA, "refused on Windows")
		t.eq(Array(DirAccess.get_directories_at(root)) + Array(DirAccess.get_files_at(root)), [], "nothing written")
	else:
		t.eq(err, OK, "written where the engine can")
		t.eq(P.count_element_files(root + "/w"), 3, "all three files")
	P.remove_tree(root)
	t.done()

## An edited-only write into a folder already on disk refuses the same way and leaves the folder as it was.
func test_an_edited_write_leaves_the_folder_as_it_was(t) -> void:
	var root := _root()
	var w := _world(["a1"])
	t.eq(w.write_folder(root + "/w"), OK, "the folder first")
	var before := FileAccess.get_file_as_bytes(root + "/w/world.json")
	w.add_element(OWTypes.make("character", {"id": "com0"}))
	var err := w.write_folder(root + "/w", true)
	if OS.get_name() == "Windows":
		t.eq(err, ERR_INVALID_DATA, "refused on Windows")
		t.eq(P.count_element_files(root + "/w"), 1, "the one file there before, and no other")
	else:
		t.eq(err, OK, "written where the engine can")
		t.eq(P.count_element_files(root + "/w"), 2, "both files")
	t.eq(FileAccess.get_file_as_bytes(root + "/w/world.json"), before, "world.json as it was")
	P.remove_tree(root)
	t.done()

## A folder another engine wrote with an element file Godot on Windows cannot open: read without it, the errors line
## naming the engine's refusal (before, it read as an empty file that is not JSON). Elsewhere the file is read.
func test_read_folder_names_the_engine_s_refusal(t) -> void:
	var root := _root()
	t.eq(_world(["a1", "b2"]).write_folder(root + "/w"), OK, "the folder first")
	var dir := root + "/w/elements/character"
	if DirAccess.rename_absolute(dir + "/b2.json", dir + "/com0.json") != OK:
		P.remove_tree(root)
		t.skip("this system would not rename a file to com0.json")
		return
	var w := OWWorld.read_folder(root + "/w")
	var ids := []
	for e in w.elements:
		ids.append(e.id)
	if OS.get_name() == "Windows":
		t.eq(ids, ["a1"], "read without the file the engine cannot open")
		t.eq(Array(w.errors), ["elements/character/com0.json: not read: " + OWWorld.engine_name_fault("com0.json")],
			"the errors line names the engine's refusal")
	else:
		t.eq(ids.size(), 2, "both read where the engine can open them")
	P.remove_tree(root)
	t.done()
