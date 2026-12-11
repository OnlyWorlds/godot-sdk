extends RefCounted
## Which keys of an element body are the world's own fields, as schema-dist publishes the rule's cases
## (codegen/schema-dist/fixtures/folder-reader/own-fields.cases.json, held to the vendored MANIFEST.json): each case's
## body, read in its order through OWTypes.is_own_field, gives exactly the case's own_fields. The lists the predicate
## reads (OWElement.SERVER_FIELDS, _MARKS, EXTENSION_PREFIXES and BASE_FIELDS) are generated from the vendored
## server_fields.json and schema.json, never typed. Beside them, the folder reader's other cases,
## null-extension-key.cases.json: an extension key that holds null reads as the key left out.

const CASES := "res://codegen/schema-dist/fixtures/folder-reader/own-fields.cases.json"
const NULL_CASES := "res://codegen/schema-dist/fixtures/folder-reader/null-extension-key.cases.json"
const READER_FIXTURES := "res://codegen/schema-dist/fixtures/folder-reader/"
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
	t.eq(_fixture()["cases"].size(), 16, "the cases' count")
	t.done()

func test_the_generated_lists_are_the_files_in_their_order(t) -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SERVER_FIELDS_FILE))
	t.eq(file["version"], 1.0, "server_fields.json's version")
	t.eq(OWElement.SERVER_FIELDS, _names(file["server_fields"]), "server_fields")
	t.eq(OWElement._MARKS, _names(file["marks"]), "marks")
	t.eq(OWElement.EXTENSION_PREFIXES, _names(file["extension_prefixes"]), "extension_prefixes")
	t.eq(OWElementCore._EXTENSION_PREFIXES, OWElement.EXTENSION_PREFIXES, "get_value's prefixes, typed in its base")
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

# -- An extension key that holds null (rulings.yaml extension-null-is-unset) ----------------------------------------

static func _is_extension_key(key: String) -> bool:
	for prefix: String in OWElement.EXTENSION_PREFIXES:
		if key.begins_with(prefix):
			return true
	return false

## What a caller sees of an element's extension keys: get_value for each extension key either body names, with a
## default of its own, so a key read as left out shows as absent. [[key, value as text]] in key order.
static func _extension_view(e: OWElementCore, keys: Array) -> Array:
	var absent := {}
	var view := []
	for key: String in keys:
		var v: Variant = e.get_value(key, absent)
		if not is_same(v, absent):
			view.append([key, var_to_str(v)])
	return view

static func _extension_keys(bodies: Array) -> Array:
	var keys := []
	for body: Dictionary in bodies:
		for key: String in body:
			if _is_extension_key(key) and not keys.has(key):
				keys.append(key)
	keys.sort()
	return keys

func test_the_null_extension_key_cases_are_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["files"]
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NULL_CASES))
	t.eq(doc["version"], 1.0, "the cases' version")
	var rels := ["null-extension-key.cases.json"]
	for row: Dictionary in doc["folders"]:
		for side in ["a", "b"]:
			rels.append(row[side] + "/world.json")
			var dir: String = READER_FIXTURES + row[side] + "/elements/character"
			for name in DirAccess.get_files_at(dir):
				rels.append(row[side] + "/elements/character/" + name)
	t.eq(rels.size(), 5, "the cases and the four files of their two folders")
	for rel: String in rels:
		t.eq(FileAccess.get_sha256(READER_FIXTURES + rel), manifest.get("fixtures/folder-reader/" + rel, ""),
			"%s's bytes are the dist's" % rel)
	t.done()

func test_an_extension_key_that_holds_null_reads_as_the_key_left_out_and_a_write_keeps_it(t) -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NULL_CASES))
	var rows := 0
	for row: Dictionary in doc["folders"]:
		rows += 1
		var a := OWWorld.read_folder(READER_FIXTURES + row["a"])
		var b := OWWorld.read_folder(READER_FIXTURES + row["b"])
		t.ok(a != null and b != null, "%s: both folders read" % row["name"])
		if a == null or b == null:
			continue
		var same := a.elements.size() == b.elements.size()
		var seen := []
		for ea: OWElement in a.elements:
			var eb := b.get_element(ea.get_value("id"))
			if eb == null or eb.get_type() != ea.get_type():
				same = false
				seen.append("%s: not in b" % ea.get_value("id"))
				continue
			var keys := _extension_keys([ea.to_dict(), eb.to_dict()])
			var va := _extension_view(ea, keys)
			var vb := _extension_view(eb, keys)
			if va != vb:
				same = false
			seen.append("%s reads %s and %s" % [ea.get_value("id"), va, vb])
		t.eq(same, row["equal"], "folders: %s (%s)" % [row["name"], "; ".join(seen)])
		# The reader keeps each body as its file holds it, and a write sends each null back as read, unedited (its bytes)
		# and edited (the section 5 form) alike: the ruling lets a writer keep it, and a body is kept byte for byte.
		for w: OWWorld in [a, b]:
			for e: OWElement in w.elements:
				t.eq(OWWorld.element_bytes(e), FileAccess.get_file_as_bytes(w.root + "/" + e.source_path),
					"%s: an unedited element writes its bytes as read" % e.source_path)
				var nulls := []
				for key: String in e.to_dict():
					if _is_extension_key(key) and e.to_dict()[key] == null:
						nulls.append(key)
				e.mark_edited()
				var written: Dictionary = JSON.parse_string(OWWorld.element_bytes(e).get_string_from_utf8())
				for key: String in nulls:
					t.ok(written.has(key) and written[key] == null, "%s: an edited write keeps %s: null" % [e.source_path, key])
	for row: Dictionary in doc["bodies"]:
		rows += 1
		var a := OWTypes.make(row["a"]["type"], row["a"].duplicate(true))
		var b := OWTypes.make(row["b"]["type"], row["b"].duplicate(true))
		var keys := _extension_keys([row["a"], row["b"]])
		var va := _extension_view(a, keys)
		var vb := _extension_view(b, keys)
		t.eq(va == vb, row["equal"], "bodies: %s: reads %s and %s" % [row["name"], va, vb])
	t.eq(rows, 5, "one pair of folders and four pairs of bodies")
	t.done()

func _own(t, c: Dictionary) -> void:   # bound arguments come after the call's
	var got := []
	for key in c["body"]:
		if OWTypes.is_own_field(c["type"], key):
			got.append(key)
	t.eq(got, c["own_fields"], "%s: the body's own fields in its order" % c["name"])
	t.done()
