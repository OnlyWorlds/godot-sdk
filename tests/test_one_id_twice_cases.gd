extends RefCounted
## The folder writer's one-id-twice cases: one element id handed to a world more than once. Twice in one type, the
## writer writes one file for that id, from the last body handed in, and refuses nothing (folder spec section 4); the
## file names are made after that, among the bodies left (section 3.2). Under two or more types, the writer writes no
## file for that id and names it: the world is refused, nothing written. Each case's elements are added in the order
## listed, since the order decides the answer, then run through OWWorld.write_refusal, write_folder and get_element,
## and through OWFolderExport.export with the bodies served in that order.
##
## The cases are a copy of schema-dist's codegen/fixtures/folder-writer/one-id-twice.cases.json, written for serial 156
## and not yet in the vendored tree: tests/data/one-id-twice.cases.json, sha256
## 3d1b6af84ca0314dedf217a0ef70126f1310789248967ee263c26529eaff4f98. The serial's repin points CASES at
## res://codegen/schema-dist/fixtures/folder-writer/one-id-twice.cases.json, holds it to the MANIFEST and drops the copy.

const P = preload("res://tests/paths.gd")

const CASES := "res://tests/data/one-id-twice.cases.json"
const SHA256 := "3d1b6af84ca0314dedf217a0ef70126f1310789248967ee263c26529eaff4f98"
const WORLD := "{\"id\": \"w-1\", \"name\": \"W\"}"
const EMPTY_PAGE := "{\"data\":[],\"has_more\":false,\"next_cursor\":null}"

var _doc: Dictionary

## One page per type route, then empty pages.
class Routes extends OWTransport:
	var pages := {}
	func send(request: OWTransport.Request) -> OWTransport.Response:
		var path := request.url.get_slice("?", 0)
		var route := path.substr(path.find("/v2/") + 4).trim_suffix("/")
		var r := OWTransport.Response.new()
		r.status = 200
		r.body = EMPTY_PAGE
		if route == "world":
			r.body = WORLD
		elif pages.has(route):
			r.body = pages[route]
			pages.erase(route)
		return r

func _fixture() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	return _doc

static func _root() -> String:
	return ProjectSettings.globalize_path(P.TMP + "/one-id-twice-cases")

## Every file under a folder, relative to it, in code point order.
static func _files(root: String, rel := "") -> Array:
	var out := []
	var here := root if rel == "" else root + "/" + rel
	var d := DirAccess.open(here)
	if d == null:
		return out
	d.include_hidden = true
	for f in d.get_files():
		out.append(f if rel == "" else rel + "/" + f)
	for sub in d.get_directories():
		out.append_array(_files(root, sub if rel == "" else rel + "/" + sub))
	out.sort()
	return out

## Each element file's id and name ([code]"dup1 Bob"[/code]) under a folder, by its [code]elements/...[/code] path.
static func _names(root: String) -> Dictionary:
	var out := {}
	for rel: String in _files(root):
		if rel.begins_with("elements/"):
			var body: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root + "/" + rel))
			out[rel] = "%s %s" % [body.get("id"), body.get("name")]
	return out

static func _label(c: Dictionary) -> String:
	var parts := []
	for e in c["elements"]:
		parts.append("%s %s name '%s'" % [e["type"], OWJson.quote(e["id"]), e["name"]])
	return " / ".join(parts)

## The last name handed in for each id.
static func _last_names(c: Dictionary) -> Dictionary:
	var out := {}
	for e in c["elements"]:
		out[e["id"]] = e["name"]
	return out

## One case's elements added in order and written to w/world and exported to e/world, inside a fresh temporary
## folder: [the refusal, write_folder's error, the files under w/world, the names in them, the export's report, the
## files under e/world, the names in them, the name get_element serves for each id].
static func _run(c: Dictionary) -> Array:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	var bodies := {}
	for e in c["elements"]:
		w.add_element(OWTypes.make(e["type"], {"id": e["id"], "name": e["name"]}))
		if not bodies.has(e["type"]):
			bodies[e["type"]] = []
		bodies[e["type"]].append(JSON.stringify({"id": e["id"], "type": e["type"], "name": e["name"]}))
	var served := {}
	for id in _last_names(c):
		var got := w.get_element(id)
		served[id] = got.name if got != null else null
	var root := _root()
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root + "/w")
	DirAccess.make_dir_recursive_absolute(root + "/e")
	var why := w.write_refusal()
	var err := w.write_folder(root + "/w/world")
	var written := _files(root + "/w/world")
	var written_names := _names(root + "/w/world")
	var t := Routes.new()
	for type in bodies:
		t.pages[type] = "{\"data\":[" + ",".join(bodies[type]) + "],\"has_more\":false,\"next_cursor\":null}"
	var client := OWClient.new({"api_key": "ow_w_s3cr3tkeyvalue", "api_pin": "4242",
		"base_url": "https://example.test/api/v2", "transport": t})
	var report: OWFolderExport.Report = await OWFolderExport.export(client, root + "/e/world")
	var exported := _files(root + "/e/world")
	var exported_names := _names(root + "/e/world")
	P.remove_tree(root)
	return [why, err, written, written_names, report, exported, exported_names, served]

func get_cases() -> Array:
	var out := []
	for c in _fixture()["refused"]:
		out.append(["one id twice cases: %s is refused" % _label(c), _refused.bind(c)])
	for c in _fixture()["written"]:
		out.append(["one id twice cases: %s is written" % _label(c), _written.bind(c)])
	return out

func test_the_cases_file_is_the_copy_named(t) -> void:
	t.eq(FileAccess.get_sha256(CASES), SHA256, "the cases' bytes are the copy this file names")
	t.eq(_fixture()["refused"].size(), 3, "the refused cases' count")
	t.eq(_fixture()["written"].size(), 5, "the written cases' count")
	t.done()

func _written(t, c: Dictionary) -> void:   # bound arguments come after the call's
	var label := _label(c)
	var want := ["world.json"]
	want.append_array(c["paths"])
	want.sort()
	# Each path wanted holds the last body of the id it ends in (a short name ends in the id's tail).
	var last := _last_names(c)
	var want_names := {}
	for p: String in c["paths"]:
		var stem := p.get_file().get_basename()
		for id: String in last:
			if stem.ends_with("--" + id) or stem.ends_with("--" + id.right(8)) or stem == id:
				if OWUnicode.file_slug(last[id]) == stem.get_slice("--", 0):
					want_names[p] = "%s %s" % [id, last[id]]
	var got: Array = await _run(c)
	t.eq(got[0], "", "%s: no refusal" % label)
	t.eq(got[1], OK, "%s: write_folder writes" % label)
	t.eq(got[2], want, "%s: write_folder, at the cases' paths" % label)
	t.eq(got[3], want_names, "%s: write_folder, each file the last body of its id" % label)
	t.eq(got[7], last, "%s: get_element serves the last body of each id" % label)
	var report: OWFolderExport.Report = got[4]
	t.ok(report.ok, "%s: the export writes: %s" % [label, report.message])
	t.eq(got[5], want, "%s: the export, at the cases' paths" % label)
	t.eq(got[6], want_names, "%s: the export, each file the last body of its id" % label)
	t.done()

## An id the world read, handed in again in its type, is that element: the last body is written once, in the file it
## was read from, and the reader's own copy is gone.
func test_an_id_read_and_handed_again_keeps_its_file(t) -> void:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer(),
		"elements/character/ann--dup1.json": "{\"id\": \"dup1\", \"name\": \"Ann\"}".to_utf8_buffer()})
	w.add_element(OWTypes.make("character", {"id": "dup1", "name": "Bob"}))
	t.eq(w.elements.size(), 1, "one element for the id")
	t.eq(w.get_element("dup1").name, "Bob", "get_element serves the last body")
	var root := _root()
	P.remove_tree(root)
	t.eq(w.write_refusal(), "", "no refusal")
	t.eq(w.write_folder(root), OK, "write_folder writes")
	t.eq(_names(root), {"elements/character/ann--dup1.json": "dup1 Bob"}, "one file, the read one, holding the last body")
	P.remove_tree(root)
	t.done()

## One id in two types is two elements in the world (only a repeat within a type is one element), and the writer
## writes neither: write_folder and pack refuse, naming the id; three types are named in code point order.
func test_one_id_in_two_types_is_two_elements_and_refused(t) -> void:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	w.add_element(OWTypes.make("pin", {"id": "dup1", "name": "Ann"}))
	w.add_element(OWTypes.make("character", {"id": "dup1", "name": "Bob"}))
	t.eq(w.elements.size(), 2, "two elements")
	t.eq(w.write_refusal(), "Element id dup1 was given under both character and pin; nothing was written.", "named")
	t.eq(w.pack("w").message, w.write_refusal(), "pack refuses in the same words")
	w.add_element(OWTypes.make("location", {"id": "dup1", "name": "Cid"}))
	t.eq(w.write_refusal(), "Element id dup1 was given under character, location and pin; nothing was written.",
		"three types")
	t.done()

## A new element whose id the world read under another type is refused too: the read file is in the folder.
func test_a_new_element_on_an_id_read_under_another_type_is_refused(t) -> void:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer(),
		"elements/character/ann--dup1.json": "{\"id\": \"dup1\", \"name\": \"Ann\"}".to_utf8_buffer()})
	w.add_element(OWTypes.make("location", {"id": "dup1", "name": "Bob"}))
	t.eq(w.write_refusal(), "Element id dup1 was given under both character and location; nothing was written.", "named")
	t.eq(w.write_refusal(true), w.write_refusal(), "and on a write of the edited files only")
	t.done()

## A folder read holding one id under two types, written back unedited, is written as read: that fork is the reader's
## report (its errors line), not this refusal.
func test_a_folder_read_with_one_id_under_two_types_writes_back_as_read(t) -> void:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer(),
		"elements/character/ann--dup1.json": "{\"id\": \"dup1\", \"name\": \"Ann\"}".to_utf8_buffer(),
		"elements/location/bob--dup1.json": "{\"id\": \"dup1\", \"name\": \"Bob\"}".to_utf8_buffer()})
	t.eq(w.errors.size(), 1, "the reader reports the second file")
	t.eq(w.write_refusal(), "", "no refusal")
	t.done()

## The writer's words for a case's one id given under two or more types: the id, then its types in code point order.
static func _two_types_words(c: Dictionary) -> String:
	var id: String = c["ids"][0]
	var types := []
	for e in c["elements"]:
		if e["id"] == id and not types.has(e["type"]):
			types.append(e["type"])
	types.sort()
	var under: String = "both %s and %s" % types if types.size() == 2 else ", ".join(types.slice(0, -1)) + " and " + types[-1]
	return "Element id %s was given under %s; nothing was written." % [id, under]

func _refused(t, c: Dictionary) -> void:   # bound arguments come after the call's
	var label := _label(c)
	t.eq(c["ids"].size(), 1, "%s: one id named" % label)
	var got: Array = await _run(c)
	t.eq(got[0], _two_types_words(c), "%s: write_refusal names the id" % label)
	t.eq(got[1], ERR_INVALID_DATA, "%s: write_folder refuses" % label)
	t.eq(got[2], [], "%s: write_folder wrote nothing" % label)
	var report: OWFolderExport.Report = got[4]
	t.ok(not report.ok, "%s: the export refuses" % label)
	t.ok(report.message.begins_with("Element id %s came back under both " % c["ids"][0]), "%s: the export names the id: %s" % [label, report.message])
	t.eq(got[5], [], "%s: the export wrote nothing" % label)
	t.done()
