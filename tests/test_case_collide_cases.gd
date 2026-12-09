extends RefCounted
## The folder writer's case-collide cases, as schema-dist publishes them (codegen/schema-dist/fixtures/folder-writer/
## case-collide.cases.json, held to the vendored MANIFEST.json; the same bytes as the TypeScript SDK's and the Python
## package's), each run through OWWorld.write_refusal, write_folder and OWFolderExport.export: a refused pair is
## refused before any file lands, in the TypeScript SDK's words (the export's report adds its own "Nothing was
## written."); a written pair lands at the case's paths.

const P = preload("res://tests/paths.gd")

const CASES := "res://codegen/schema-dist/fixtures/folder-writer/case-collide.cases.json"
const MANIFEST := "res://codegen/schema-dist/MANIFEST.json"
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
	return ProjectSettings.globalize_path(P.TMP + "/case-collide-cases")

## Every file under a folder, relative to it (hidden ones too), in code point order.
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

static func _label(c: Dictionary) -> String:
	var parts := []
	for e in c["elements"]:
		parts.append("%s %s name '%s'" % [e["type"], OWJson.quote(e["id"]), e["name"]])
	return " / ".join(parts)

## One case's elements written to w/world and exported to e/world, inside a fresh temporary folder: [the refusal,
## write_folder's error, the files under w/, the export's report, the files under e/].
static func _run(c: Dictionary) -> Array:
	var w := OWWorld.from_files({"world.json": WORLD.to_utf8_buffer()})
	var bodies := {}
	for e in c["elements"]:
		w.add_element(OWTypes.make(e["type"], {"id": e["id"], "name": e["name"]}))
		if not bodies.has(e["type"]):
			bodies[e["type"]] = []
		bodies[e["type"]].append(JSON.stringify({"id": e["id"], "type": e["type"], "name": e["name"]}))
	var root := _root()
	P.remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root + "/w")
	DirAccess.make_dir_recursive_absolute(root + "/e")
	var why := w.write_refusal()
	var err := w.write_folder(root + "/w/world")
	var written := _files(root + "/w")
	var t := Routes.new()
	for type in bodies:
		t.pages[type] = "{\"data\":[" + ",".join(bodies[type]) + "],\"has_more\":false,\"next_cursor\":null}"
	var client := OWClient.new({"api_key": "ow_w_s3cr3tkeyvalue", "api_pin": "4242",
		"base_url": "https://example.test/api/v2", "transport": t})
	var report: OWFolderExport.Report = await OWFolderExport.export(client, root + "/e/world")
	var exported := _files(root + "/e")
	P.remove_tree(root)
	return [why, err, written, report, exported]

func get_cases() -> Array:
	var out := []
	for c in _fixture()["refused"]:
		out.append(["case collide cases: %s is refused" % _label(c), _refused.bind(c)])
	for c in _fixture()["written"]:
		out.append(["case collide cases: %s is written" % _label(c), _written.bind(c)])
	return out

func test_the_cases_file_is_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["files"]
	t.eq(FileAccess.get_sha256(CASES), manifest["fixtures/folder-writer/case-collide.cases.json"], "the cases' bytes are the dist's")
	t.eq(_fixture()["refused"].size(), 21, "the refused cases' count")
	t.eq(_fixture()["written"].size(), 12, "the written cases' count")
	t.done()

func _refused(t, c: Dictionary) -> void:   # bound arguments come after the call's
	var label := _label(c)
	var want: String = c["message"]
	var got: Array = await _run(c)
	t.eq(got[0], want, "%s: in the packages' words" % label)
	t.eq(got[1], ERR_INVALID_DATA, "%s: write_folder refuses" % label)
	t.eq(got[2], [], "%s: write_folder wrote nothing, inside the folder or beside it" % label)
	var report: OWFolderExport.Report = got[3]
	t.ok(not report.ok, "%s: the export refuses" % label)
	t.eq(report.message, want + " Nothing was written.", "%s: the export, in the packages' words" % label)
	t.eq(got[4], [], "%s: the export wrote nothing, nor left a build folder" % label)
	t.done()

func _written(t, c: Dictionary) -> void:
	var label := _label(c)
	var want := []
	for p in c["paths"]:
		want.append("world/" + p)
	want.append("world/world.json")
	want.sort()
	var got: Array = await _run(c)
	t.eq(got[0], "", "%s: no refusal" % label)
	t.eq(got[1], OK, "%s: write_folder writes" % label)
	t.eq(got[2], want, "%s: write_folder, at the packages' paths" % label)
	var report: OWFolderExport.Report = got[3]
	t.ok(report.ok, "%s: the export writes: %s" % [label, report.message])
	t.eq(got[4], want, "%s: the export, at the packages' paths" % label)
	t.done()
