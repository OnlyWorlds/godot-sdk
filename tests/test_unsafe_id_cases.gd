extends RefCounted
## The folder writer's unsafe-id cases, as schema-dist publishes them (codegen/schema-dist/fixtures/folder-writer/
## unsafe-ids.cases.json, held to the vendored MANIFEST.json; the same bytes as the TypeScript SDK's and the Python
## package's), each run through OWWorld.write_refusal and write_folder: a refused id is refused before any file lands,
## in the TypeScript SDK's words; a written id lands at its path. An id is checked as <id>.json, whatever the
## element's name, so "con" named Bob is refused though its file would be bob--con.json.
##
## Two cases part from the packages on purpose. An empty id meets the writer's own no-id refusal first, which tells a
## maker what to do (set an id; a writer mints none): the dist's page binds no writer's words, and the packages'
## "it is empty" is their guard's word for the same refusal. And "a\u0000b" cannot be posed in Godot: its String
## turns U+0000 into U+FFFD before any reader sees it (Godot 4.7.2 prints "Unicode parsing error, some characters were
## replaced with � (U+FFFD): Unexpected NUL character"), so that case is skipped. The two other cases holding
## U+0000 are held, since their first rule (a separator, a colon) comes before it.

const P = preload("res://tests/paths.gd")

const CASES := "res://codegen/schema-dist/fixtures/folder-writer/unsafe-ids.cases.json"
const MANIFEST := "res://codegen/schema-dist/MANIFEST.json"
const WORLD := "{\"id\": \"0191f3a2-7c4e-7b1a-9d2e-3f4a5b6c7d8e\", \"name\": \"W\"}"
## The one case a Godot String cannot hold, as the cases file spells it.
const NOT_POSED := "\"a\\u0000b\""

var _doc: Dictionary

func _fixture() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	return _doc

## Each id as the cases file spells it (JSON text, quoted), refused then written, in the file's order: read from the
## bytes, since the parsed id cannot tell them apart (Godot turns the U+0000 of "a\u0000b" into U+FFFD, and the file
## also writes an id holding U+FFFD of its own).
static func _spelled_ids() -> Array:
	var re := RegEx.new()
	re.compile("\"id\": (\"(?:[^\"\\\\]|\\\\.)*\")")
	var out := []
	for m in re.search_all(FileAccess.get_file_as_string(CASES)):
		out.append(m.get_string(1))
	return out

static func _root() -> String:
	return ProjectSettings.globalize_path(P.TMP + "/unsafe-id-cases")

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

## Writes one case's element into a fresh box/world two levels inside the temporary folder: [the refusal, the error,
## every file under the temporary folder].
static func _write(c: Dictionary) -> Array:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	w.add_element(OWTypes.make("character", {"id": c["id"], "name": c["name"]}))
	var why := w.write_refusal()
	var root := _root()
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root + "/box")
	var err := w.write_folder(root + "/box/world")
	var files := _files(root)
	P.remove_tree(root)
	return [why, err, files]

func get_cases() -> Array:
	var out := []
	var spelled := _spelled_ids()
	var i := 0
	for c in _fixture()["refused"]:
		out.append(["unsafe id cases: %s, name '%s' is refused" % [spelled[i], c["name"]], _refused.bind(c, spelled[i])])
		i += 1
	for c in _fixture()["written"]:
		out.append(["unsafe id cases: %s, name '%s' is written" % [spelled[i], c["name"]], _written.bind(c, spelled[i])])
		i += 1
	return out

func test_the_cases_file_is_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["files"]
	t.eq(FileAccess.get_sha256(CASES), manifest["fixtures/folder-writer/unsafe-ids.cases.json"], "the cases' bytes are the dist's")
	t.eq(_fixture()["refused"].size(), 24, "the refused cases' count")
	t.eq(_fixture()["written"].size(), 7, "the written cases' count")
	t.eq(_spelled_ids().size(), 31, "every case's id is read from the bytes, for its label")
	t.done()

func _refused(t, c: Dictionary, spelled: String) -> void:   # bound arguments come after the call's
	if spelled == NOT_POSED:
		t.skip("a Godot String cannot hold U+0000 (it becomes U+FFFD), so this id cannot be posed")
		return
	var got := _write(c)
	var why: String = got[0]
	if c["id"] == "":
		# By design: an empty id keeps the writer's no-id refusal, which runs first and tells a maker what to do (set an
		# id; a writer mints none). The dist's page binds no writer's words; the packages' "it is empty" is their
		# guard's word for the same refusal.
		t.ok(why.begins_with("a new or edited character has no id"), "%s: the no-id refusal: %s" % [spelled, why])
	else:
		t.eq(why, "character element id %s cannot be a file name: %s." % [OWJson.quote(c["id"]), c["why"]],
			"%s: in the TypeScript SDK's words" % spelled)
	t.eq(got[1], ERR_INVALID_DATA, "%s: write_folder refuses" % spelled)
	t.eq(got[2], [], "%s: nothing written, inside the folder or beside it" % spelled)
	t.done()

func _written(t, c: Dictionary, spelled: String) -> void:
	var got := _write(c)
	t.eq(got[0], "", "%s: no refusal" % spelled)
	t.eq(got[1], OK, "%s: written" % spelled)
	t.eq(got[2], ["box/world/" + String(c["path"]), "box/world/world.json"], "%s: at the case's path" % spelled)
	t.done()
