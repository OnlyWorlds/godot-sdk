extends RefCounted
## Which keys of an element body are the world's own fields, as schema-dist publishes the rule's cases
## (codegen/schema-dist/fixtures/folder-reader/own-fields.cases.json, held to the vendored MANIFEST.json): each case's
## body, read in its order through OWTypes.is_own_field, gives exactly the case's own_fields. The lists the predicate
## reads (OWElement.SERVER_FIELDS, _MARKS, EXTENSION_PREFIXES and BASE_FIELDS) are generated from the vendored
## server_fields.json and schema.json, never typed.

const CASES := "res://codegen/schema-dist/fixtures/folder-reader/own-fields.cases.json"
const SERVER_FIELDS_FILE := "res://codegen/schema-dist/server_fields.json"
const SCHEMA := "res://codegen/schema-dist/schema.json"
const MANIFEST := "res://codegen/schema-dist/MANIFEST.json"

var _doc: Dictionary

func _fixture() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	return _doc

static func _names(list: Array) -> Array:
	var out := []
	for e in list:
		out.append(e["name"] if e is Dictionary else e)
	return out

func get_cases() -> Array:
	var out := []
	for c in _fixture()["cases"]:
		out.append(["own fields cases: %s" % c["name"], _own.bind(c)])
	return out

func test_the_cases_and_the_list_are_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["files"]
	t.eq(FileAccess.get_sha256(CASES), manifest["fixtures/folder-reader/own-fields.cases.json"], "the cases' bytes are the dist's")
	t.eq(FileAccess.get_sha256(SERVER_FIELDS_FILE), manifest["server_fields.json"], "server_fields.json's bytes are the dist's")
	t.eq(_fixture()["version"], 1.0, "the cases' version")
	t.eq(_fixture()["cases"].size(), 14, "the cases' count")
	t.done()

func test_the_generated_lists_are_the_files_in_their_order(t) -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SERVER_FIELDS_FILE))
	t.eq(file["version"], 1.0, "server_fields.json's version")
	t.eq(OWElement.SERVER_FIELDS, _names(file["server_fields"]), "server_fields")
	t.eq(OWElement._MARKS, _names(file["marks"]), "marks")
	t.eq(OWElement.EXTENSION_PREFIXES, _names(file["extension_prefixes"]), "extension_prefixes")
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA))
	t.eq(OWElement.BASE_FIELDS.keys(), _names(schema["base"]), "schema.json's base")
	t.done()

func test_a_type_not_one_of_the_22_has_only_its_prefixed_keys(t) -> void:
	var got := ["id", "name", "x_crew"].filter(func(k): return OWTypes.is_own_field("starship", k))
	t.eq(got, ["x_crew"], "a type the schema does not know has only its prefixed keys, as the TypeScript SDK's isOwnField")
	t.ok(not OWTypes.is_own_field("", "name"), "no type")
	t.ok(not OWTypes.is_own_field("Character", "physicality"), "the type as written")
	t.ok(OWTypes.is_own_field("character", "physicality"), "a field of the type")
	t.ok(not OWTypes.is_own_field("character", ""), "an empty key")
	t.done()

func _own(t, c: Dictionary) -> void:   # bound arguments come after the call's
	var got := []
	for key in c["body"]:
		if OWTypes.is_own_field(c["type"], key):
			got.append(key)
	t.eq(got, c["own_fields"], "%s: the body's own fields in its order" % c["name"])
	t.done()
