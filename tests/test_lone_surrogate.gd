extends RefCounted
## An element file whose JSON holds half of a surrogate pair as an escape ("abc\ud800") is not JSON to Godot's parser
## (an unpaired surrogate), so the folder reader leaves it out and names it, and keeps its bytes: the folder format's
## rule for a file that is not JSON. The writer never holds such an id, so it never names a file from one, which is
## what the other packages' name check refuses in words ("is not well-formed Unicode: it holds half of a surrogate
## pair", folder spec section 4.7; the TypeScript SDK 4.227.1). These cases pin that behaviour at every reader door.

const WORLD_ID := "019a9200-0000-7000-8000-000000000001"
const REL := "elements/character/abc.json"

static func _files() -> Dictionary:
	return {
		"world.json": ("{\"id\": \"%s\", \"name\": \"W\"}" % WORLD_ID).to_utf8_buffer(),
		REL: "{\"id\": \"abc\\ud800\", \"name\": \"\"}\n".to_utf8_buffer(),
	}

func test_lone_surrogate_the_file_is_left_out_and_named_its_bytes_kept(t) -> void:
	var files := _files()
	for source in ["folder", "owworld"]:
		var w := OWWorld.from_files(files) if source == "folder" else \
			OWWorldArchive.read(OWWorldArchive.pack_files(files, "w").bytes).to_world()
		t.eq(w.elements.size(), 0, "%s: no element read" % source)
		t.ok(w.errors.size() == 1 and w.errors[0].begins_with(REL + ": not JSON")
			and w.errors[0].contains("unpaired lead surrogate"), "%s: named, with the parser's reason (%s)" % [source, str(w.errors)])
		t.eq(w.other_files.get(REL), files[REL], "%s: its bytes kept" % source)
	t.done()
