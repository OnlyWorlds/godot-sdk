extends RefCounted
## Two elements of one type whose file names are one once case is folded (NFC, then simple case folding, the archive's
## own fold, folder spec section 4.7 OW-18) are refused by write_folder and by OWFolderExport, before anything is
## written, in the TypeScript SDK's and the Python package's words (their shared cases: test_case_collide_cases.gd). For ids like these the collision rule's full-id form folds like the short one, so it cannot settle them.
## Pairs the fold keeps apart (ß and ss, İ and i) are both written: before this, String.to_lower joined İ and i, and
## the pair was refused though no disk merges them (measured on NTFS 2026-11-28).

const P = preload("res://tests/paths.gd")

const WORLD := "{\"id\": \"w-1\", \"name\": \"W\"}"
const EMPTY_PAGE := "{\"data\":[],\"has_more\":false,\"next_cursor\":null}"
## Joined by the fold: ASCII, Latin-1, a titlecase letter, the Kelvin sign, three sigmas.
const JOINED := [["Ab1", "ab1"], ["Ä1", "ä1"], ["ǅ1", "ǆ1"], ["K1", "k1"],
	["Σ1", "σ1", "ς1"]]
## Kept apart: ß is not ss (that is full folding), İ is not i (simple folding has no row for it).
const APART := [["ß1", "ss1"], ["İ1", "i1"]]

## The character pages, then empty pages for every other route.
class Routes extends OWTransport:
	var page := ""
	func send(request: OWTransport.Request) -> OWTransport.Response:
		var path := request.url.get_slice("?", 0)
		var route := path.substr(path.find("/v2/") + 4).trim_suffix("/")
		var r := OWTransport.Response.new()
		r.status = 200
		r.body = EMPTY_PAGE
		if route == "world":
			r.body = WORLD
		elif route == "character" and page != "":
			r.body = page
			page = ""
		return r

static func _root() -> String:
	var root := ProjectSettings.globalize_path(P.TMP + "/case-fold")
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root)
	return root

static func _world(ids: Array, name: String) -> OWWorld:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	for id: String in ids:
		w.add_element(OWTypes.make("character", {"id": id, "name": name}))
	return w

static func _export(folder: String, ids: Array, name: String) -> OWFolderExport.Report:
	var t := Routes.new()
	var bodies := []
	for id: String in ids:
		bodies.append(JSON.stringify({"id": id, "type": "character", "name": name}))
	t.page = "{\"data\":[" + ",".join(bodies) + "],\"has_more\":false,\"next_cursor\":null}"
	var client := OWClient.new({"api_key": "ow_w_s3cr3tkeyvalue", "api_pin": "4242",
		"base_url": "https://example.test/api/v2", "transport": t})
	return await OWFolderExport.export(client, folder)

## The ids the character folder's files hold.
static func _ids_on_disk(folder: String) -> Array:
	var dir := folder + "/elements/character"
	var out := []
	for f in DirAccess.get_files_at(dir):
		out.append(JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f))["id"])
	out.sort()
	return out

static func _sorted(ids: Array) -> Array:
	var out := ids.duplicate()
	out.sort()
	return out

static func _label(ids: Array, name: String) -> String:
	return "%s, %s" % ["/".join(ids), "unnamed" if name == "" else name]

func get_cases() -> Array:
	var cases := []
	for name in ["", "Bob"]:
		for ids in JOINED:
			var label := _label(ids, name)
			cases.append(["case fold: written %s is refused, nothing written" % label, _joined_written.bind(ids, name)])
			cases.append(["case fold: exported %s is refused, nothing written" % label, _joined_exported.bind(ids, name)])
		for ids in APART:
			var label := _label(ids, name)
			cases.append(["case fold: written %s lands as two files" % label, _apart_written.bind(ids, name)])
			cases.append(["case fold: exported %s lands as two files" % label, _apart_exported.bind(ids, name)])
	return cases

func _joined_written(t, ids: Array, name: String) -> void:
	var w := _world(ids, name)
	t.ok(w.write_refusal().begins_with("character element ids "), "refused as a collision: " + w.write_refusal())
	var root := _root()
	t.eq(w.write_folder(root + "/w"), ERR_INVALID_DATA, "write_folder refuses")
	t.eq(Array(DirAccess.get_directories_at(root)) + Array(DirAccess.get_files_at(root)), [], "nothing written")
	P.remove_tree(root)
	t.done()

func _joined_exported(t, ids: Array, name: String) -> void:
	var root := _root()
	var report: OWFolderExport.Report = await _export(root + "/e", ids, name)
	t.ok(not report.ok, "refused")
	t.ok(report.message.begins_with("character element ids ") and report.message.ends_with(" Nothing was written."),
		"as a collision: " + report.message)
	t.eq(Array(DirAccess.get_directories_at(root)) + Array(DirAccess.get_files_at(root)), [], "nothing written, nor a build folder left")
	P.remove_tree(root)
	t.done()

func _apart_written(t, ids: Array, name: String) -> void:
	var root := _root()
	t.eq(_world(ids, name).write_folder(root + "/w"), OK, "written")
	t.eq(_ids_on_disk(root + "/w"), _sorted(ids), "both on disk")
	P.remove_tree(root)
	t.done()

func _apart_exported(t, ids: Array, name: String) -> void:
	var root := _root()
	var report: OWFolderExport.Report = await _export(root + "/e", ids, name)
	t.ok(report.ok, "written: " + report.message)
	t.eq(_ids_on_disk(root + "/e"), _sorted(ids), "both on disk")
	P.remove_tree(root)
	t.done()

## The TypeScript SDK's and the Python package's words after the file names (the dist's fixtures/folder-writer/case-collide.cases.json).
const TAIL := (", which are one name once folded (NFC, then simple case folding), so a case-insensitive disk (NTFS, "
	+ "APFS) may keep one file for both.")

func test_the_refusal_names_the_type_both_ids_and_both_file_names(t) -> void:
	t.eq(_world(["ab1", "Ab1"], "Bob").write_refusal(),
		"character element ids \"Ab1\" and \"ab1\" give the file names \"bob--Ab1.json\" and \"bob--ab1.json\"" + TAIL,
		"the words")
	t.done()

func test_the_export_refusal_says_nothing_was_written(t) -> void:
	var root := _root()
	var report: OWFolderExport.Report = await _export(root + "/e", ["σ1", "Σ1"], "")
	t.eq(report.message,
		"character element ids \"Σ1\" and \"σ1\" give the file names \"Σ1.json\" and \"σ1.json\"" + TAIL
		+ " Nothing was written.", "the words")
	P.remove_tree(root)
	t.done()

## A new element that folds like a file the world read is refused too, the two ids in code point order whichever was
## read.
func test_a_new_element_folding_like_a_read_one_is_refused(t) -> void:
	var want := "character element ids \"Ab1\" and \"ab1\" give the file names \"Ab1.json\" and \"ab1.json\"" + TAIL
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer(),
		"elements/character/Ab1.json": "{\"id\": \"Ab1\", \"type\": \"character\"}".to_utf8_buffer()})
	w.add_element(OWTypes.make("character", {"id": "ab1", "name": ""}))
	t.eq(w.write_refusal(), want, "the read element the lower id")
	w = OWWorld.from_files({"world.json": WORLD.to_utf8_buffer(),
		"elements/character/ab1.json": "{\"id\": \"ab1\", \"type\": \"character\"}".to_utf8_buffer()})
	w.add_element(OWTypes.make("character", {"id": "Ab1", "name": ""}))
	t.eq(w.write_refusal(), want, "the new element the lower id")
	t.done()

## The ordinary collision rule is unchanged: two ids that differ beyond case keep both files.
func test_two_uuids_sharing_a_tail_still_take_the_full_id_form(t) -> void:
	var a := "0191f3a2-7c4e-7b1a-9d2e-aaaa00000001"
	var b := "0191f3a2-7c4e-7b1a-9d2e-bbbb00000001"
	var rels := _world([b, a], "Bob").to_files().keys()
	rels.sort()
	t.eq(rels, ["elements/character/bob--00000001.json", "elements/character/bob--%s.json" % b, "world.json"], "the names")
	t.done()
