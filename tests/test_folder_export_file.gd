extends RefCounted
## OWFolderExport.export_file: the onlyworlds.com download (keel's API spec section 8c, schema-dist's
## example/world-export.json) written as a world folder, read back by the addon's own folder reader. The Unity SDK's
## OWFolderExport.ExportFileAsync is the sibling; its folder for the published fixture is byte for byte this one's.

const P = preload("res://tests/paths.gd")
const FIXTURE := "res://codegen/schema-dist/example/world-export.json"

## A fresh parent folder for one test (the world folder inside it is not made).
static func _parent() -> String:
	var parent := ProjectSettings.globalize_path(P.TMP + "/folder-export-file")
	P.remove_tree(parent)
	DirAccess.make_dir_recursive_absolute(parent)
	return parent

## Everything in a folder, hidden entries too, sorted.
static func _entries(path: String) -> Array:
	var d := DirAccess.open(path)
	if d == null:
		return []
	d.include_hidden = true
	var out := Array(d.get_files()) + Array(d.get_directories())
	out.sort()
	return out

## An envelope written to a file in the parent, its path.
static func _file(parent: String, elements: String, world := "{\"id\":\"w1\",\"name\":\"W\"}") -> String:
	var path := parent + "/download.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"format\":\"onlyworlds-world-export\",\"world\":" + world + ",\"elements\":" + elements + "}")
	f.close()
	return path

static func _world_json(folder: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(folder + "/world.json"))

## A refusal: not ok, its message, no counts, and the parent holding only the download.
static func _refused(t, report: OWFolderExport.Report, message: String, parent: String) -> void:
	t.ok(not report.ok, "refused")
	t.eq(report.message, message, "")
	t.eq(report.counts, {}, "no counts on a refusal")
	t.eq(_entries(parent), ["download.json"], "no folder left, and no build beside it")

# -- The published fixture ---------------------------------------------------------------------------------------------

func test_the_fixture_written_and_read_back_is_the_file_element_for_element(t) -> void:
	var folder := _parent() + "/world"
	var report := OWFolderExport.export_file(FIXTURE, folder)
	t.ok(report.ok, report.message)
	t.eq(report.folder, folder, "")
	t.eq(report.world_id, "01999999-0000-7000-8000-000000000420", "")
	t.eq(report.world_name, "Fixture World", "")
	t.eq(report.counts, {"character": 2, "location": 2, "trait": 1}, "")
	t.eq(report.total(), 5, "")

	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var w := OWWorld.read_folder(folder)
	t.ok(w != null, "the folder reads")
	t.eq(w.errors, PackedStringArray(), "nothing skipped on the way back")
	var n := 0
	for type: String in doc["elements"]:
		for body: Dictionary in doc["elements"][type]:
			n += 1
			var e := w.get_element(body["id"])
			t.ok(e != null, "%s read back" % body["id"])
			if e == null:
				continue
			t.eq(String(e.get_type()), type, "%s in its type" % body["id"])
			t.eq(JSON.stringify(e.to_dict()), JSON.stringify(body), "%s whole, keys in the file's order" % body["id"])
	t.eq(w.elements.size(), n, "no element more")

	# world.json is the world block whole, in its order, the now renamed and the folder's version added last.
	var disk := _world_json(folder)
	var want := {}
	for key: String in doc["world"]:
		want["time_current" if key == "time_range_current" else key] = doc["world"][key]
	want["format_version"] = OWFolderExport.FORMAT_VERSION
	t.eq(JSON.stringify(disk), JSON.stringify(want), "every key the block carries, none added but the version")
	t.done()

func test_the_fixtures_provenance_is_written_as_the_file_gives_it_and_no_producer_is_invented(t) -> void:
	var folder := _parent() + "/world"
	var report := OWFolderExport.export_file(FIXTURE, folder)
	t.ok(report.ok, report.message)
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var disk := _world_json(folder)
	for key in ["source", "exported_as", "origin"]:
		t.eq(JSON.stringify(disk[key]), JSON.stringify(doc["world"][key]), key + " verbatim")
	t.ok(not doc["world"].has("producer"), "the fixture carries no producer")
	t.ok(not disk.has("producer"), "so the folder carries none: the file's maker is the folder's maker")
	t.done()

func test_a_files_producer_source_and_origin_are_written_verbatim(t) -> void:
	var parent := _parent()
	var world := "{\"id\":\"w1\",\"name\":\"W\",\"origin\":{\"source\":{\"server\":\"https://a.test\",\"world\":\"w0\",\"at\":\"2026-01-01T00:00:00Z\"},\"producer\":{\"tool\":\"atlas\",\"version\":\"1.0.0\",\"input\":\"server\"}}," \
		+ "\"source\":{\"server\":\"https://www.onlyworlds.com\",\"world\":\"w1\",\"at\":\"2026-02-02T00:00:00Z\"}," \
		+ "\"producer\":{\"version\":\"9.9.9\",\"tool\":\"someone-else\",\"input\":\"server\",\"x_note\":1}}"
	var path := _file(parent, "{}", world)
	var report := OWFolderExport.export_file(path, parent + "/world")
	t.ok(report.ok, report.message)
	var disk := _world_json(parent + "/world")
	var given: Dictionary = JSON.parse_string(world)
	for key in ["origin", "source", "producer"]:
		t.eq(JSON.stringify(disk[key]), JSON.stringify(given[key]), key + " as the file gives it, keys in its order")
	t.ok(not disk.has("exported_as"), "none given, none written")
	t.done()

func test_a_file_with_no_provenance_gives_a_folder_with_none(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"character\":[{\"id\":\"c1\",\"name\":\"Ann\"}]}")
	var report := OWFolderExport.export_file(path, parent + "/world")
	t.ok(report.ok, report.message)
	var disk := _world_json(parent + "/world")
	t.eq(disk.keys(), ["id", "name", "format_version"], "no producer, source, origin or exported_as")
	t.done()

# -- One id, one element -----------------------------------------------------------------------------------------------

func test_one_id_twice_in_one_type_writes_the_last_body_once(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"character\":[{\"id\":\"a-1\",\"name\":\"Old\"},{\"id\":\"b-2\",\"name\":\"Bea\"},{\"id\":\"a-1\",\"name\":\"New\"}]}")
	var report := OWFolderExport.export_file(path, parent + "/world")
	t.ok(report.ok, report.message)
	t.eq(_entries(parent + "/world/elements/character"), ["bea--b-2.json", "new--a-1.json"], "the last body, once")
	t.eq(report.counts, {"character": 2}, "")
	t.done()

func test_a_bodys_own_type_beats_its_group(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"character\":[{\"id\":\"l-1\",\"type\":\"location\",\"name\":\"Keep\"}]}")
	var report := OWFolderExport.export_file(path, parent + "/world")
	t.ok(report.ok, report.message)
	t.eq(_entries(parent + "/world/elements"), ["location"], "the folder the reader would read it from")
	t.done()

# -- Refused, nothing left ---------------------------------------------------------------------------------------------

func test_an_element_with_no_id_is_refused(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"character\":[{\"id\":\"c1\",\"name\":\"Ann\"},{\"name\":\"Nobody\"}]}")
	var report := OWFolderExport.export_file(path, parent + "/world")
	_refused(t, report, "%s#elements/character/1: no id (a non-empty String), and a folder is written whole or not at all; nothing was written." % path, parent)
	t.done()

func test_a_group_outside_the_22_is_left_out_whole_and_named(t) -> void:
	# A type the standard gains is in the files of its day; an addon older than it writes the rest. No body of such a
	# group is read as another type, whatever it declares.
	var parent := _parent()
	var path := _file(parent, "{\"character\":[{\"id\":\"c1\",\"name\":\"Ann\"}],\"widget\":[{\"id\":\"x1\",\"type\":\"character\",\"name\":\"Cog\"},{\"name\":\"no id\"}],\"Location\":7}")
	var report := OWFolderExport.export_file(path, parent + "/world")
	t.ok(report.ok, report.message)
	t.eq(report.left_out, {"widget": 2, "Location": 0}, "each named, with how many it held")
	t.eq(report.counts, {"character": 1}, "the rest is written")
	t.eq(_entries(parent + "/world/elements"), ["character"], "no folder for one")
	t.eq(_entries(parent + "/world/elements/character"), ["ann--c1.json"], "and no body among the Characters")
	t.eq(OWFolderExport.export_file(FIXTURE, parent + "/fixture").left_out, {}, "none in the fixture")
	t.done()

func test_a_group_that_is_not_a_list_and_an_entry_that_is_not_an_object_are_refused(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"character\":{\"id\":\"c1\"}}")
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"%s#elements/character: not a list, and a folder is written whole or not at all; nothing was written." % path, parent)
	path = _file(parent, "{\"character\":[{\"id\":\"c1\",\"name\":\"Ann\"},\"c2\"]}")
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"%s#elements/character/1: not an object, and a folder is written whole or not at all; nothing was written." % path, parent)
	t.done()

func test_elements_that_is_not_an_object_or_is_not_there_is_refused(t) -> void:
	var parent := _parent()
	var path := _file(parent, "[{\"id\":\"c1\",\"type\":\"character\"}]")
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"%s is not an OnlyWorlds world export: its elements are not an object; nothing was written." % path, parent)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"format\":\"onlyworlds-world-export\",\"world\":{\"id\":\"w1\",\"name\":\"W\"}}")
	f.close()
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"%s is not an OnlyWorlds world export: it has no elements; nothing was written." % path, parent)
	t.done()

func test_one_id_under_two_types_is_refused(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"location\":[{\"id\":\"same\",\"name\":\"B\"}],\"character\":[{\"id\":\"same\",\"name\":\"A\"}]}")
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"Element id same came back under both character and location; nothing was written.", parent)
	t.done()

func test_an_occupied_folder_is_refused_and_left_as_it_was(t) -> void:
	var parent := _parent()
	var folder := parent + "/world"
	DirAccess.make_dir_recursive_absolute(folder)
	var f := FileAccess.open(folder + "/notes.txt", FileAccess.WRITE)
	f.store_string("mine")
	f.close()
	var path := _file(parent, "{\"character\":[{\"id\":\"c1\",\"name\":\"Ann\"}]}")
	var report := OWFolderExport.export_file(path, folder)
	t.ok(not report.ok, "refused")
	t.eq(report.message, "'%s' exists and is not an empty directory; a world folder is written whole, once. Nothing was read." % folder, "")
	t.eq(_entries(folder), ["notes.txt"], "the folder as it was")
	t.eq(_entries(parent), ["download.json", "world"], "no build beside it")
	t.done()

func test_an_id_that_cannot_be_a_file_name_is_refused(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{\"character\":[{\"id\":\"c-1\",\"name\":\"Fine\"},{\"id\":\"../x\",\"name\":\"\"}]}")
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"character element id \"../x\" cannot be a file name: it holds a path separator, / or \\. Nothing was written.", parent)
	t.done()

func test_a_file_the_reader_refuses_is_refused_in_the_readers_words(t) -> void:
	var parent := _parent()
	var path := parent + "/download.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"format\":\"something-else\",\"world\":{\"id\":\"w1\",\"name\":\"W\"}}")
	f.close()
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"%s is not an OnlyWorlds world export (format is 'something-else', not 'onlyworlds-world-export'); nothing was written." % path, parent)
	var none := OWFolderExport.export_file(parent + "/absent.json", parent + "/world")
	t.ok(not none.ok, "no file")
	t.eq(_entries(parent), ["download.json"], "")
	t.done()

func test_a_world_block_with_no_name_is_refused(t) -> void:
	var parent := _parent()
	var path := _file(parent, "{}", "{\"id\":\"w1\"}")
	_refused(t, OWFolderExport.export_file(path, parent + "/world"),
		"world.json requires a string name, which may be empty (folder spec section 4.1); nothing was written.", parent)
	t.done()
