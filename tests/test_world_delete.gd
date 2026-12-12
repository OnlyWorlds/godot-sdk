extends RefCounted
## An element taken out of a world: from a world folder on disk ([method OWWorld.delete_element]) and from a world held
## in memory ([method OWWorld.remove_element]). Ported from the Unity SDK's OWFolderWriter.DeleteElement tests
## (Tests/Editor/OWFolderWriterTests.cs, OWFolderNamesTests.cs): found by its id, never its file name, in whichever type
## folder holds it; only a file the reader serves is removed; a folder holding a fixed name in another case is refused
## with nothing removed. The TypeScript SDK has no folder writer's delete.

const P = preload("res://tests/paths.gd")

const WORLD := "{\n  \"id\": \"019a9400-0000-7000-8000-000000000001\",\n  \"name\": \"W\"\n}\n"
const ID := "11111111-2222-4333-8444-555555555501"
const OTHER := "11111111-2222-4333-8444-555555555502"
## An id with letters in it, so its capitals are another id.
const LETTERED := "0196f0a2-0000-7000-8000-0000000000ab"

static func _body(id: String, name := "A", type := "") -> String:
	var typed := "" if type == "" else ",\n  \"type\": \"%s\"" % type
	return "{\n  \"id\": \"%s\",\n  \"name\": \"%s\"%s\n}\n" % [id, name, typed]

static func _root(tag: String) -> String:
	return ProjectSettings.globalize_path(P.TMP + "/delete-" + tag)

static func _write_tree(root: String, files: Dictionary) -> void:
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root)
	for rel: String in files:
		DirAccess.make_dir_recursive_absolute((root + "/" + rel).get_base_dir())
		var f := FileAccess.open(root + "/" + rel, FileAccess.WRITE)
		f.store_buffer(String(files[rel]).to_utf8_buffer())
		f.close()

static func _has(root: String, rel: String) -> bool:
	# By the listing, as written: on a disk that folds case a lookup of x.json would find X.JSON.
	var d := DirAccess.open((root + "/" + rel).get_base_dir())
	if d == null:
		return false
	d.include_hidden = true
	return Array(d.get_files()).has(rel.get_file())

# Unity OWFolderWriterTests.cs:736 (Delete_RemovesTheFile_ByIdNotByName).
func test_it_removes_the_file_by_its_id_not_its_name_and_a_second_delete_finds_none(t) -> void:
	var root := _root("by-id")
	P.remove_tree(root)
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	var alice := OWTypes.make("character", {"id": ID, "name": "Alice"})
	w.add_element(alice)
	t.eq(w.write_folder(root), OK, "written")
	var rel := "elements/character/alice--55555501.json"
	t.ok(_has(root, rel), "the file the writer named")
	t.eq(OWWorld.delete_element(root, ID), OK, "removed")
	t.ok(not _has(root, rel), "the file is gone")
	t.ok(_has(root, "world.json"), "world.json stays")
	t.eq(OWWorld.delete_element(root, ID), ERR_DOES_NOT_EXIST, "deleting what is already gone answers so, and removes nothing")
	P.remove_tree(root)
	t.done()

# Unity OWFolderWriterTests.cs:749 (Delete_FindsTheElement_EvenInADifferentTypeDirectory).
func test_it_finds_the_element_in_whichever_type_folder_holds_it(t) -> void:
	var root := _root("other-type")
	_write_tree(root, {"world.json": WORLD, "elements/location/somewhere.json": _body(ID, "Somewhere", "character"),
		"elements/location/kept.json": _body(OTHER, "Kept")})
	t.eq(OWWorld.delete_element(root, ID), OK,
		"an element's type may have changed since it was written; a delete that looked only where it expects the file would leave one the reader serves")
	var read := OWWorld.read_folder(root)
	t.eq(read.elements.map(func(e): return e.id), [OTHER], "the reader serves the other element alone")
	P.remove_tree(root)
	t.done()

# Unity OWFolderNamesTests.cs:365 (Writer_DeleteRemovesOnlyFilesTheReaderServes), and the dated spatial/ layout's four
# type folders, which Godot's reader serves from (folder spec section 4.8).
func test_it_removes_only_the_files_the_reader_serves(t) -> void:
	var root := _root("served")
	_write_tree(root, {
		"world.json": WORLD,
		"elements/character/kira.json": _body(ID, "Kira"),
		"elements/character/kira-old.JSON": _body(ID, "Unread"),
		"elements/character/.kira.json": _body(ID, "Hidden"),
		"elements/widget/kira.json": _body(ID, "Unread"),
		"elements/.atlas/kira.json": _body(ID, "Tool"),
		"elements/kira.json": _body(ID, "Loose"),
		"spatial/pin/kira.json": _body(ID, "Pinned"),
		"spatial/character/kira.json": _body(ID, "Unread"),
		"media/kira.json": _body(ID, "Media"),
	})
	t.eq(OWWorld.delete_element(root, ID), OK, "removed")
	t.ok(not _has(root, "elements/character/kira.json"), "the served file is removed")
	t.ok(not _has(root, "spatial/pin/kira.json"), "a file under spatial/'s four type folders is served, so removed")
	for rel in ["elements/character/kira-old.JSON", "elements/character/.kira.json", "elements/widget/kira.json",
			"elements/.atlas/kira.json", "elements/kira.json", "spatial/character/kira.json", "media/kira.json", "world.json"]:
		t.ok(_has(root, rel), "%s is not the element's file, and stays" % rel)
	P.remove_tree(root)
	t.done()

# Unity's DeleteElement removes every file holding the id; an id is compared as written (ordinal).
func test_every_file_holding_the_id_goes_and_no_other(t) -> void:
	var root := _root("every")
	_write_tree(root, {
		"world.json": WORLD,
		"elements/character/a.json": _body(LETTERED, "A"),
		"elements/location/b.json": _body(LETTERED, "B"),
		"elements/character/upper.json": _body(LETTERED.to_upper(), "Upper"),
		"elements/character/other.json": _body(OTHER, "Other"),
		"elements/character/broken.json": "{ not json",
		"elements/character/list.json": "[\"" + LETTERED + "\"]",
		"elements/character/number.json": "{\"id\": 5, \"name\": \"" + LETTERED + "\"}",
	})
	t.eq(OWWorld.delete_element(root, LETTERED), OK, "removed")
	t.ok(not _has(root, "elements/character/a.json"), "the file in its own type folder")
	t.ok(not _has(root, "elements/location/b.json"), "and the one in another")
	for rel in ["elements/character/upper.json", "elements/character/other.json", "elements/character/broken.json",
			"elements/character/list.json", "elements/character/number.json"]:
		t.ok(_has(root, rel), "%s stays: it does not hold the id as written" % rel)
	P.remove_tree(root)
	t.done()

# Unity's DeleteElement refuses a folder holding world.json, elements/ or spatial/ in another case (name_case).
func test_a_folder_holding_a_fixed_name_in_another_case_is_refused_and_nothing_is_removed(t) -> void:
	var root := _root("case")
	_write_tree(root, {"world.json": WORLD, "Elements/character/kira.json": _body(ID, "Kira")})
	t.eq(OWWorld.delete_element(root, ID), ERR_INVALID_DATA, "refused")
	t.ok(_has(root, "Elements/character/kira.json"), "nothing removed")
	P.remove_tree(root)
	t.done()

# Unity's ArgumentNullException for an empty folder or id; its false for a folder with no elements/.
func test_an_empty_path_or_id_is_refused_and_a_folder_with_nothing_to_remove_says_so(t) -> void:
	var root := _root("empty")
	_write_tree(root, {"world.json": WORLD, "elements/character/kira.json": _body(ID, "Kira")})
	t.eq(OWWorld.delete_element("", ID), ERR_INVALID_PARAMETER, "no folder")
	t.eq(OWWorld.delete_element(root, ""), ERR_INVALID_PARAMETER, "no id")
	t.ok(_has(root, "elements/character/kira.json"), "nothing removed")
	t.eq(OWWorld.delete_element(root + "/nowhere", ID), ERR_DOES_NOT_EXIST, "a folder that is not there")
	_write_tree(root, {"world.json": WORLD})
	t.eq(OWWorld.delete_element(root, ID), ERR_DOES_NOT_EXIST, "a folder with no elements/")
	P.remove_tree(root)
	t.done()

# The folder's path in Godot's own forms: a backslash, a trailing slash, a user:// path.
func test_the_path_is_read_as_the_folder_reader_reads_it(t) -> void:
	var rel := P.TMP + "/delete-forms"
	var root := ProjectSettings.globalize_path(rel)
	for given in [root.replace("/", "\\") + "\\", rel + "/"]:
		_write_tree(root, {"world.json": WORLD, "elements/character/kira.json": _body(ID, "Kira")})
		t.eq(OWWorld.delete_element(given, ID), OK, given)
		t.ok(not _has(root, "elements/character/kira.json"), "%s: removed" % given)
	P.remove_tree(root)
	t.done()

# The world in memory: a removed element is served by no reader of it and written by no writer.
func test_remove_element_takes_the_id_out_of_the_world_held_in_memory(t) -> void:
	var root := _root("memory")
	_write_tree(root, {"world.json": WORLD, "elements/creature/wolf.json": _body(ID, "Wolf"),
		"elements/creature/bear.json": _body(OTHER, "Bear")})
	var w := OWWorld.read_folder(root)
	t.eq(w.remove_element(ID), true, "removed")
	t.eq(w.get_element(ID), null, "get_element serves it no more")
	t.eq(w.of_type("creature").map(func(e): return e.id), [OTHER], "of_type lists the other alone")
	t.eq(w.elements.size(), 1, "")
	t.ok(not w.to_files().has("elements/creature/wolf.json"), "a write carries it no more")
	t.eq(w.remove_element(ID), false, "an id the world does not hold: false")
	t.eq(w.remove_element(""), false, "no id: false")
	t.eq(w.write_refusal(), "", "the world still writes")
	P.remove_tree(root)
	t.done()

# An id held under two types is the id: both go.
func test_remove_element_takes_the_id_from_every_type(t) -> void:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer(),
		"elements/character/a.json": _body(ID, "A").to_utf8_buffer(),
		"elements/location/b.json": _body(ID, "B").to_utf8_buffer(),
		"elements/location/c.json": _body(OTHER, "C").to_utf8_buffer()})
	t.eq(w.remove_element(ID), true, "removed")
	t.eq(w.elements.map(func(e): return e.id), [OTHER], "both bodies of the id are gone")
	t.eq(w.get_element(ID), null, "")
	var added := OWTypes.make("character", {"id": ID, "name": "Back"})
	w.add_element(added)
	t.eq(w.get_element(ID), added, "an element added under the id again is served")
	t.done()

# The two together, as a game keeping its world in a folder uses them: the creature that died goes from memory and disk.
func test_removed_in_memory_and_deleted_on_disk_the_folder_reads_without_it(t) -> void:
	var root := _root("together")
	_write_tree(root, {"world.json": WORLD, "elements/creature/wolf.json": _body(ID, "Wolf"),
		"elements/creature/bear.json": _body(OTHER, "Bear")})
	var w := OWWorld.read_folder(root)
	w.remove_element(ID)
	t.eq(OWWorld.delete_element(w.root, ID), OK, "deleted from the folder it was read from")
	t.eq(w.write_folder(root), OK, "written back")
	var again := OWWorld.read_folder(root)
	t.eq(again.elements.map(func(e): return e.id), [OTHER], "the folder reads without it")
	P.remove_tree(root)
	t.done()
