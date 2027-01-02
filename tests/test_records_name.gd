extends RefCounted
## The list of a world's records, records/RECORDS.json, says which of them are private, and is read as written. Under
## another spelling (records.json, Records.json) nobody reads it, so a writer refuses the world with the cause name_case
## and writes nothing, unless it was asked for the private records too; a reader that only opens the world reads on.
## The right name is compared by OW-18's fold, and only directly under records/.
##
## On Windows and macOS the disk itself finds records.json when asked for RECORDS.json, so the folder tests here list
## the folder rather than ask for the file, and pass on both kinds of disk.

const P = preload("res://tests/paths.gd")

const WORLD := "{\n  \"id\": \"019a9400-0000-7000-8000-000000000001\",\n  \"name\": \"W\"\n}\n"
const ID_A := "019a9400-0000-7000-8000-00000000000a"
const LIST := "[{\"producer\": \"diary\", \"private\": true}, {\"producer\": \"open\"}]"
const SECRET := "records/diary/secret.txt"
## What the fold makes RECORDS.json, the long s (U+017F) among them.
const OTHER_NAMES := ["records.json", "Records.json", "RECORDS.JSON", "record\u017F.json"]

static func _files(list_name: String) -> Dictionary:
	var out := {"world.json": WORLD, SECRET: "mine", "records/open/a.txt": "anyone's", "records/open/records.json": "[]",
		"elements/character/a.json": "{\n  \"id\": \"%s\",\n  \"name\": \"A\"\n}\n" % ID_A}
	if list_name != "":
		out["records/" + list_name] = LIST
	for rel: String in out:
		out[rel] = (out[rel] as String).to_utf8_buffer()
	return out

static func _on_disk(files: Dictionary) -> String:
	var root := ProjectSettings.globalize_path(P.TMP + "/records-name/w")
	P.remove_tree(root)
	for rel: String in files:
		DirAccess.make_dir_recursive_absolute((root + "/" + rel).get_base_dir())
		var f := FileAccess.open(root + "/" + rel, FileAccess.WRITE)
		f.store_buffer(files[rel])
		f.close()
	return root

static func _clear() -> void:
	P.remove_tree(ProjectSettings.globalize_path(P.TMP + "/records-name"))

## Every road that makes a world file of its own choosing of files: its name -> what it answered.
static func _roads(files: Dictionary, include_private := false) -> Dictionary:
	var root := _on_disk(files)
	return {
		"pack_folder, a copy": OWWorldArchive.pack_folder(root, false, include_private),
		"pack_folder, a share": OWWorldArchive.pack_folder(root, false, include_private, false, false),
		"OWWorld.pack, a copy": OWWorld.from_files(files).pack("w", false, true, include_private),
		"OWWorld.pack, a share": OWWorld.from_files(files).pack("w", false, false, include_private),
	}

static func _holds_secret(p: OWWorldArchive.Packed) -> bool:
	return p.ok and OWWorldArchive.read(p.bytes).files.has(SECRET)

func test_a_list_of_records_in_another_case_refuses_every_world_file(t) -> void:
	for name: String in OTHER_NAMES:
		var roads := _roads(_files(name))
		for road: String in roads:
			var p: OWWorldArchive.Packed = roads[road]
			t.ok(not _holds_secret(p), "%s, %s: the private file stays home" % [road, name])
			t.ok(not p.ok and p.bytes.is_empty() and p.names.is_empty(), "%s, %s: refused, nothing packed" % [road, name])
			t.ok(p.message.contains(("name_case: records/%s has to be called RECORDS.json: under its own name nothing says which "
				+ "records are private. Rename it, or pack with include_private to carry the private records too; nothing was "
				+ "written") % name), "%s, %s: the cause and the file (%s)" % [road, name, p.message])
	_clear()
	t.done()

func test_a_refused_pack_leaves_no_file_and_keeps_the_one_there(t) -> void:
	for share in [false, true]:
		var root := _on_disk(_files("records.json"))
		var out := root.get_base_dir() + "/out.owworld"
		var p := OWWorldArchive.pack(root, out, false, false, false, not share)
		t.ok(not p.ok and not FileAccess.file_exists(out), "share %s: refused, no file made" % share)
		t.eq(Array(DirAccess.get_files_at(root.get_base_dir())), [], "share %s: and no half of one beside it" % share)
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("an older one")
		f.close()
		OWWorldArchive.pack(root, out, false, false, false, not share)
		t.eq(FileAccess.get_file_as_string(out), "an older one", "share %s: a file already there is left as it was" % share)
		DirAccess.remove_absolute(out)
	_clear()
	t.done()

func test_asked_for_the_private_records_it_goes_through(t) -> void:
	for name: String in OTHER_NAMES:
		var files := _files(name)
		var roads := _roads(files, true)
		for road: String in roads:
			var p: OWWorldArchive.Packed = roads[road]
			t.ok(p.ok, "%s, %s: packed (%s)" % [road, name, p.message])
			t.eq(OWWorldArchive.read(p.bytes).files, files, "%s, %s: every file, byte for byte" % [road, name])
	_clear()
	t.done()

## As before: RECORDS.json read, and a folder with no list at all, a producer's own records.json deeper down no list.
func test_the_name_as_written_and_no_list_at_all_pack_as_before(t) -> void:
	var roads := _roads(_files("RECORDS.json"))
	for road: String in roads:
		var p: OWWorldArchive.Packed = roads[road]
		t.ok(p.ok, "%s: packed (%s)" % [road, p.message])
		t.ok(not _holds_secret(p), "%s: the private file stays home" % road)
		t.ok(OWWorldArchive.read(p.bytes).files.has("records/open/records.json"), "%s: a producer's own file travels" % road)
	roads = _roads(_files(""))
	for road: String in roads:
		t.ok(roads[road].ok and _holds_secret(roads[road]), "%s: no list, so nothing is private (%s)" % [road, roads[road].message])
	_clear()
	t.done()

## Both spellings (only a disk that keeps case holds them): the right one is read, and the two are one name in a world
## file, refused as they were.
func test_both_spellings_are_the_collision_they_were(t) -> void:
	var files := _files("RECORDS.json")
	files["records/records.json"] = "[]".to_utf8_buffer()
	for share in [false, true]:
		var p := OWWorld.from_files(files).pack("w", false, not share)
		t.ok(not p.ok and p.message.contains("collision") and not p.message.contains("name_case"),
			"share %s: the collision (%s)" % [share, p.message])
	t.done()

func test_a_reader_that_only_opens_the_world_reads_on(t) -> void:
	for name: String in OTHER_NAMES:
		var files := _files(name)
		var root := _on_disk(files)
		var w := OWWorld.read_folder(root)
		t.ok(w != null and w.errors.is_empty() and w.get_element(ID_A) != null, "%s: the folder reads, nothing said" % name)
		var r := OWWorldArchive.read(OWWorldArchive.pack_files(files, "w").bytes)
		t.ok(r.ok, "%s: a world file that holds it reads (%s)" % [name, r.message])
		t.eq(r.files, files, "%s: with every file in it" % name)
		var held := r.to_world()
		t.ok(held != null and held.errors.is_empty() and held.other_files.has("records/" + name), "%s: and opens as a world" % name)
		var again := root.get_base_dir() + "/again"
		t.eq(held.write_folder(again), OK, "%s: and is saved as the folder it was" % name)
		t.eq(FileAccess.get_file_as_bytes(again + "/" + SECRET), files[SECRET], "%s: its owner's own records in it" % name)
		P.remove_tree(again)
	_clear()
	t.done()
