extends RefCounted
## The folder writer's lone-surrogate id cases, as schema-dist publishes them (codegen/schema-dist/fixtures/folder-writer/
## lone-surrogate-ids.cases.json, held to the vendored MANIFEST.json; the same bytes as the TypeScript SDK's and the
## Python package's): two ids, each holding half of a surrogate pair written as a JSON escape ("abc\ud800",
## "abc\udc00"), refused by a writer in the file's words. The file keeps them apart from unsafe-ids.cases.json because
## not every JSON reader can hold such a string.
##
## Godot's cannot, and neither can a Godot String: JSON.parse refuses the whole file (an unpaired surrogate), and a
## String built with String.chr(0xD800) or chr(0xDC00) holds U+FFFD instead (Godot 4.7.2, measured). So no id holding
## half of a pair can reach the writer here, and the two rows cannot be posed. What this file pins is that: the bytes
## are the dist's, its two refused rows and no written one, and the reader's refusal, so a Godot that one day reads the
## file turns this red and the rows can be posed then. A file that is not JSON on a reader door is test_lone_surrogate.

const CASES := "res://codegen/schema-dist/fixtures/folder-writer/lone-surrogate-ids.cases.json"
const MANIFEST := "res://codegen/schema-dist/MANIFEST.json"

## The ids as the file spells them, in its order (JSON text, read from the bytes: no parser here can read them).
static func _spelled_ids(text: String) -> Array:
	var re := RegEx.new()
	re.compile("\"id\": \"((?:[^\"\\\\]|\\\\.)*)\"")
	var out := []
	for m in re.search_all(text):
		out.append(m.get_string(1))
	return out

func test_the_cases_file_is_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))["files"]
	t.eq(FileAccess.get_sha256(CASES), manifest["fixtures/folder-writer/lone-surrogate-ids.cases.json"],
		"the cases' bytes are the dist's")
	var text := FileAccess.get_file_as_string(CASES)
	t.eq(_spelled_ids(text), ["abc\\ud800", "abc\\udc00"], "the file's ids, as it spells them: two refused")
	t.ok(text.contains("\"written\": []"), "no written case")
	t.done()

func test_the_json_reader_refuses_the_file_so_its_rows_cannot_be_posed(t) -> void:
	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(CASES))
	t.eq(err, ERR_PARSE_ERROR, "a Godot String cannot hold half of a surrogate pair, so Godot's JSON reader refuses the "
		+ "whole file and neither row can be posed here; if it reads the file one day, pose the rows as the unsafe-id "
		+ "cases are")
	t.ok(json.get_error_message().contains("unpaired lead surrogate"),
		"the reader's reason names the first half it meets: %s (line %d)" % [json.get_error_message(), json.get_error_line()])
	t.done()
