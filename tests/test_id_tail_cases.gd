extends RefCounted
## The id tail in a new element's file name, as schema-dist publishes its cases (codegen/schema-dist/fixtures/
## folder-writer/id-tail.cases.json, held to the vendored MANIFEST.json): each id, one character named Bob, written
## alone by write_folder into an empty folder, lands at exactly the case's path. The tail is the id's last eight code
## points; when that cut begins with "-" or holds "--", it is cut instead from the id with every "-" removed.

const P = preload("res://tests/paths.gd")

const CASES := "res://codegen/schema-dist/fixtures/folder-writer/id-tail.cases.json"
const MANIFEST := "res://codegen/schema-dist/MANIFEST.json"
const WORLD := "{\"id\": \"0191f3a2-7c4e-7b1a-9d2e-3f4a5b6c7d8e\", \"name\": \"W\"}"

var _doc: Dictionary

func _fixture() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	return _doc

static func _root() -> String:
	return ProjectSettings.globalize_path(P.TMP + "/id-tail-cases")

## Every file under a folder, relative to it (hidden ones too).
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

func get_cases() -> Array:
	var out := []
	for c in _fixture()["written"]:
		out.append(["id tail cases: %s, name '%s' is written at %s" % [OWJson.quote(c["id"]), c["name"], c["path"]],
			_written.bind(c)])
	return out

func test_the_cases_file_is_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["files"]
	t.eq(FileAccess.get_sha256(CASES), manifest["fixtures/folder-writer/id-tail.cases.json"], "the cases' bytes are the dist's")
	t.eq(_fixture()["version"], 1.0, "the cases' version")
	t.eq(_fixture()["written"].size(), 9, "the written cases' count")
	t.done()

func _written(t, c: Dictionary) -> void:   # bound arguments come after the call's
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	w.add_element(OWTypes.make("character", {"id": c["id"], "name": c["name"]}))
	var root := _root()
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root)
	t.eq(w.write_refusal(), "", "%s: no refusal" % c["id"])
	t.eq(w.write_folder(root + "/world"), OK, "%s: written" % c["id"])
	t.eq(_files(root), ["world/" + String(c["path"]), "world/world.json"], "%s: at the case's path" % c["id"])
	P.remove_tree(root)
	t.done()
