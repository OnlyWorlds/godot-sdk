extends RefCounted
## What a world file made for somebody else carries: schema-dist's shared cases
## (codegen/schema-dist/fixtures/folder-writer/share-carries.cases.json, serial 181, the dist README's "Handing a world
## on"), 40 small folders, each with the files a share of it carries and the files it leaves out. Every case runs from
## the folder on disk ([method OWWorldArchive.pack_folder]) and from a world held in memory ([method OWWorld.pack]): the
## share's files and their bytes, and every file left out named. Then each case's folder packed as a copy, which
## leaves out nothing of the world. Below the cases, what they leave open.

const P = preload("res://tests/paths.gd")
const CASES := "res://codegen/schema-dist/fixtures/folder-writer/share-carries.cases.json"

var _doc: Dictionary

func _fixture() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	return _doc

## A case's folder as bytes: a file's value is the JSON in it, or its text under "raw" alone.
static func _files_of(c: Dictionary) -> Dictionary:
	var out := {}
	for rel: String in c["files"]:
		var v: Variant = c["files"][rel]
		out[rel] = (v["raw"] as String).to_utf8_buffer() if v is Dictionary and v.keys() == ["raw"] else OWJson.to_bytes(v)
	return out

static func _write_tree(root: String, files: Dictionary) -> void:
	for rel: String in files:
		DirAccess.make_dir_recursive_absolute((root + "/" + rel).get_base_dir())
		var f := FileAccess.open(root + "/" + rel, FileAccess.WRITE)
		f.store_buffer(files[rel])
		f.close()

static func _sorted(list: Variant) -> Array:
	var out := Array(list)
	out.sort()
	return out

func get_cases() -> Array:
	var out := []
	var i := 0
	for c in _fixture()["cases"]:
		i += 1
		out.append(["share %d: %s" % [i, c["name"]], _share.bind(c, i)])
	return out

func test_the_cases_are_the_pinned_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://codegen/schema-dist/MANIFEST.json"))["files"]
	t.eq(FileAccess.get_sha256(CASES), manifest["fixtures/folder-writer/share-carries.cases.json"], "the cases' bytes are the dist's")
	t.eq(_fixture()["cases"].size(), 40, "40 cases (serial 181)")
	t.done()

func _share(t, c: Dictionary, i: int) -> void:   # bound arguments come after the call's
	var files := _files_of(c)
	var root := ProjectSettings.globalize_path(P.TMP + "/share-%d/w" % i)
	_write_tree(root, files)
	var outside: Array = c.get("outside", [])
	for door in ["pack_folder", "OWWorld.pack"]:
		var p := OWWorldArchive.pack_folder(root, false, false, false, false) if door == "pack_folder" \
			else OWWorld.from_files(files).pack("w", false, false)
		t.ok(p.ok, "%s: packed (%s)" % [door, p.message])
		var r := OWWorldArchive.read(p.bytes)
		t.ok(r.ok, "%s: the share reads (%s)" % [door, r.message])
		t.eq(_sorted(r.files.keys()), _sorted(c["carries"]), "%s: what it carries (%s)" % [door, c["rule"]])
		for rel: String in r.files:
			t.ok(r.files[rel] == files[rel], "%s: %s, byte for byte" % [door, rel])
		t.eq(Array(p.hidden_left_out), _sorted(c["hidden"]), "%s: the hidden, named" % door)
		t.eq(_sorted(Array(p.unread_left_out) + Array(p.media_left_out)),
			_sorted(c["left_out"]), "%s: every other file left out, named" % door)
		# pack_folder never picks up a file that is no part of a world; a world held in memory was handed it, so it is named.
		t.eq(Array(p.outside_left_out), _sorted(outside) if door == "OWWorld.pack" else [], "%s: the files outside, named" % door)
	# A copy, for oneself: all of the world, byte for byte, hidden elements included. No file that is no part of a world;
	# a world held in memory carries a tool's own dot-folder on, which pack_folder never picks up.
	for door in ["pack_folder", "OWWorld.pack"]:
		var p := OWWorldArchive.pack_folder(root) if door == "pack_folder" else OWWorld.from_files(files).pack("w")
		var want := files.duplicate()
		var named := []
		for rel: String in outside:
			if door == "pack_folder" or not (rel.begins_with(".") and rel.contains("/")):
				want.erase(rel)
				named.append(rel)
		var got := OWWorldArchive.read(p.bytes).files
		t.eq(_sorted(got.keys()), _sorted(want.keys()), "a copy by %s carries every file" % door)
		for rel: String in got:
			t.ok(got[rel] == want.get(rel), "a copy by %s: %s, byte for byte" % [door, rel])
		t.ok(p.hidden_left_out.is_empty() and p.unread_left_out.is_empty() and p.media_left_out.is_empty(),
			"a copy by %s leaves out nothing of the world" % door)
		t.eq(Array(p.outside_left_out), _sorted(named) if door == "OWWorld.pack" else [],
			"a copy by %s: the files outside, named" % door)
	P.remove_tree(ProjectSettings.globalize_path(P.TMP + "/share-%d" % i))
	t.done()

# -- what the cases leave open ------------------------------------------------------------------------------------------

const WORLD := "{\"id\": \"w1\", \"name\": \"W\"}"

## A share of files given as texts, by both doors: [carried paths, the Packed] of each.
func _shares(t, texts: Dictionary, name: String) -> Array:
	var files := {}
	for rel: String in texts:
		files[rel] = (texts[rel] as String).to_utf8_buffer()
	var root := ProjectSettings.globalize_path(P.TMP + "/share-%s/w" % name)
	_write_tree(root, files)
	var out := []
	for p: OWWorldArchive.Packed in [OWWorldArchive.pack_folder(root, false, false, false, false),
			OWWorld.from_files(files).pack("w", false, false)]:
		t.ok(p.ok, "%s: packed (%s)" % [name, p.message])
		out.append([_sorted(OWWorldArchive.read(p.bytes).files.keys()), p])
	P.remove_tree(ProjectSettings.globalize_path(P.TMP + "/share-%s" % name))
	return out

## Rule 2 asks for one JSON object. Godot's parser forgives a trailing comma, so the folder reader serves such a file; a
## stricter reader would not, and a share leaves it out. What is JSON and only hard to rewrite (a number
## Godot reads as its neighbour, half a surrogate pair's escape) travels as it is.
func test_an_element_is_read_strictly_on_a_share(t) -> void:
	var at := "elements/character/a.json"
	for c in [["a trailing comma", "{\"id\": \"a\", \"name\": \"A\",}", false],
			["a comment", "{\"id\": \"a\", /* x */ \"name\": \"A\"}", false],
			["a number Godot misreads", "{\"id\": \"a\", \"x_n\": 123.80196114964559}", true],
			["an integer past 2^53", "{\"id\": \"a\", \"x_n\": 9007199254740993}", true],
			["a byte order mark", "\uFEFF{\"id\": \"a\"}", true]]:
		for got in _shares(t, {"world.json": WORLD, at: c[1]}, "strict"):
			t.eq(got[0].has(at), c[2], c[0])
			t.eq(Array(got[1].unread_left_out), [] if c[2] else [at], c[0] + ": named when it stays out")
	t.done()

## Rule 3 counts the files a reader serves: one it cannot read holds no id, so its twin travels.
func test_a_file_holding_a_number_no_double_holds_is_no_twin(t) -> void:
	for got in _shares(t, {"world.json": WORLD, "elements/character/a.json": "{\"id\": \"x\"}",
			"elements/character/b.json": "{\"id\": \"x\", \"hidden\": true, \"x_n\": 1e400}"}, "range"):
		t.eq(got[0], ["elements/character/a.json", "world.json"], "the readable one travels")
		t.eq(Array(got[1].unread_left_out), ["elements/character/b.json"], "the other is named")
	t.done()

## A Map is what its body declares (folder spec section 4.1), whatever folder it sits in.
func test_a_map_by_its_declared_type_names_its_picture(t) -> void:
	for c in [["elements/object/m.json", "map", true], ["elements/map/m.json", "object", false]]:
		for got in _shares(t, {"world.json": WORLD, "media/p.png": "PNG", "media/p.meta.json": "{\"filename\": \"p.png\"}",
				c[0]: "{\"id\": \"m\", \"type\": \"%s\", \"image_media_id\": \"p\"}" % c[1]}, "declared"):
			t.eq(got[0].has("media/p.png") and got[0].has("media/p.meta.json"), c[2], "%s declaring %s" % [c[0], c[1]])
	t.done()

## How a text is read: decoded once, as UTF-8, a plus sign a plus sign, and bytes that are no UTF-8 naming nothing while the
## text around them is read on.
func test_a_text_is_percent_decoded_once_and_never_fails(t) -> void:
	for c in [["media/a+b.png", "see media/a+b.png%20", true], ["media/a b.png", "media/a+b.png%20", false],
			["media/a b.png", "media/a%2520b.png", false], ["media/caf\u00e9.png", "media/caf%E9.png", false],
			["media/caf\u00e9.png", "media/caf%c3%A9.png", true], ["media/b.png", "%E9%6Dedia/b.png", true],
			["media/b.png", "%00%FF%F0%9F media%2Fb.png", true], ["media/b.png", "50% of media/b.png %2", true],
			["media/b.png", "media/b.pn%", false], ["media/b.png", "Media/b.png", false],
			["media/\U01F33F.png", "media/%F0%9F%8C%BF.png", true]]:
		for got in _shares(t, {"world.json": WORLD, c[0]: "PNG",
				"elements/character/a.json": JSON.stringify({"id": "a", "description": c[1]})}, "text"):
			t.eq(got[0].has(c[0]), c[2], "'%s' names %s: %s" % [c[1], c[0], c[2]])
			t.eq(Array(got[1].media_left_out), [] if c[2] else [c[0]], "named when it stays out")
	t.done()

## The search among the sorted paths answers what asking every path at every place answers: 400 texts of a small alphabet
## over 60 paths that begin like one another.
func test_the_search_finds_what_asking_every_path_finds(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 183
	var word := func(letters: String, most: int) -> String:
		var s := ""
		for i in rng.randi_range(1, most):
			s += letters[rng.randi_range(0, letters.length() - 1)]
		return s
	var paths := {}
	while paths.size() < 60:
		paths["media/" + word.call("ab.", 5)] = true
	var wrong := 0
	var found := 0
	for n in 400:
		var text := ""
		for i in 3:
			text += "media/" + word.call("ab. ", 7)
		var want := {}
		var at := text.find("media/")
		while at >= 0:
			var best := ""
			for path: String in paths:
				if path.length() > best.length() and text.substr(at).begins_with(path):
					best = path
			if best != "":
				want[best] = true
			at = text.find("media/", at + 1)
		var got := {}
		OWWorldArchive._add_named([{"x": [text]}], paths.keys(), got)
		found += want.size()
		if _sorted(got.keys()) != _sorted(want.keys()):
			wrong += 1
	t.eq(wrong, 0, "texts answered otherwise")
	t.ok(found > 400, "the texts name paths (%d)" % found)
	t.done()

## world.json goes into a share without its api block, asked to be kept or not, by both doors, and what only the block names
## stays home.
func test_a_share_never_carries_the_api_block(t) -> void:
	var world := "{\"id\": \"w1\", \"name\": \"W\", \"api\": {\"key\": \"media/k.png\"}}"
	var files := {"world.json": world.to_utf8_buffer(), "media/k.png": "PNG".to_utf8_buffer()}
	var root := ProjectSettings.globalize_path(P.TMP + "/share-api/w")
	_write_tree(root, files)
	for pair in [["pack_folder, keep_api", OWWorldArchive.pack_folder(root, true, false, false, false)],
			["OWWorld.pack", OWWorld.from_files(files).pack("w", false, false)],
			["OWWorld.read_folder", OWWorld.read_folder(root).pack("w", false, false)]]:
		var r := OWWorldArchive.read(pair[1].bytes)
		t.ok(r.ok and not r.held_world_json.get_string_from_utf8().contains("api"), pair[0] + ": no api block in the file")
		t.ok(not r.files.has("media/k.png"), pair[0] + ": and it names nothing")
	t.ok(OWWorldArchive.read(OWWorldArchive.pack_folder(root, true).bytes).held_world_json == files["world.json"],
		"a copy asked to keep it does")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP + "/share-api"))
	t.done()

## The records a producer marked private stay out of a world held in memory when it is packed, a copy and a share alike, as
## out of a folder's, and a manifest that cannot say which refuses it; asked for, they go along whole.
func test_a_pack_of_a_world_leaves_private_records_out(t) -> void:
	var files := {"world.json": WORLD.to_utf8_buffer(), "records/Fold/a.json": "{}".to_utf8_buffer(),
		"records/lab/b.json": "{}".to_utf8_buffer(),
		"records/RECORDS.json": "[{\"producer\": \"fold\", \"private\": true}, {\"producer\": \"lab\"}]".to_utf8_buffer()}
	# A copy carried it until the folder spec was read whole: section 4.5 rule 11 and section 4.8 say it of every world file.
	for copy in [true, false]:
		var side := "a copy" if copy else "a share"
		var w := OWWorld.from_files(files)
		var by_default := OWWorldArchive.read(w.pack("w", false, copy).bytes)
		t.eq(_sorted(by_default.files.keys()), ["records/RECORDS.json", "records/lab/b.json", "world.json"],
			side + ": the private one stays home")
		t.eq(by_default.files["records/RECORDS.json"], files["records/RECORDS.json"], side + ": the manifest byte for byte")
		t.eq(OWWorldArchive.read(w.pack("w", false, copy, true).bytes).files, files, side + ", asked: every file, byte for byte")
		t.ok(w.other_files.has("records/Fold/a.json"), side + ": and the world held keeps it")
	files["records/RECORDS.json"] = "{}".to_utf8_buffer()
	for copy in [true, false]:
		var side := "a copy" if copy else "a share"
		var refused := OWWorld.from_files(files).pack("w", false, copy)
		t.ok(not refused.ok and refused.bytes.is_empty(), side + ": a manifest that is no list: refused")
		t.ok(refused.message.contains("RECORDS.json is not a JSON array") and refused.message.ends_with("nothing was written"),
			"%s: in words (%s)" % [side, refused.message])
		# A copy can no longer pass it by: it leaves the private records out now, and this list cannot say which they are.
		t.ok(OWWorld.from_files(files).pack("w", false, copy, true).ok, side + ": and no matter when they are asked for")
	t.done()
