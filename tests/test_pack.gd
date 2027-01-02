extends RefCounted
## OWWorldArchive.pack: its own zip bytes, held to the writer's MUST rules (the marker stored first and bare, only the
## folder's parts, UTF-8 byte order, 1980 stamps, methods 0 and 8), read back by the reader, and the folder rules
## (records/ whole, private producers left out unless asked, tool litter dropped). The reference checker's own
## check_writer runs on its output from a shell: tools/check_writer.py.

const P = preload("res://tests/paths.gd")

func _doc() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(P.FIXTURES + "/verdicts.json"))

func _tmp(name: String) -> String:
	return ProjectSettings.globalize_path(P.TMP + "/" + name)

func _write_tree(root: String, files: Dictionary) -> void:
	for rel: String in files:
		DirAccess.make_dir_recursive_absolute((root + "/" + rel).get_base_dir())
		var f := FileAccess.open(root + "/" + rel, FileAccess.WRITE)
		f.store_buffer(files[rel])
		f.close()

## The writer's MUST rules on an archive's bytes; returns the faults found.
func _writer_faults(bytes: PackedByteArray, source: Dictionary, prefix: String) -> PackedStringArray:
	var faults := PackedStringArray()
	var w := OWZip.walk(bytes)
	if w.error != "":
		return PackedStringArray(["does not walk: " + w.message])
	var first: OWZip.Entry = w.entries[0]
	if first.name != OWWorldArchive.MARKER or first.offset != 0:
		faults.append("OW-6: the marker is not the first entry")
	if first.method != 0 or first.extra.size() != 0 or bytes.decode_u16(28) != 0:
		faults.append("OW-6: the marker is compressed or carries an extra field")
	var prev := PackedByteArray()
	for i in w.entries.size():
		var e: OWZip.Entry = w.entries[i]
		var lo := e.offset
		if bytes.decode_u16(lo + 10) != 0 or bytes.decode_u16(lo + 12) != 0x21:
			faults.append("OW-12: %s's local header is not stamped 1980-01-01 00:00" % e.name)
		if e.method != 0 and e.method != 8:
			faults.append("OW-21: %s uses method %d" % [e.name, e.method])
		if e.usize > 0 and e.method != 8 and i > 0:
			faults.append("%s is stored, not deflated" % e.name)
		if i > 0:
			if i > 1 and not _bytes_less(prev, e.raw_name):
				faults.append("OW-12/13: %s is out of UTF-8 byte order" % e.name)
			prev = e.raw_name
			if (e.flags & OWZip.FLAG_UTF8 != 0) != (e.raw_name.size() != e.name.length()):
				faults.append("OW-22: %s's UTF-8 flag is wrong" % e.name)
	var cd: int = bytes.decode_u32(bytes.size() - 22 + 16)
	for k in w.entries.size():
		var p := cd
		if bytes.decode_u16(p + 12) != 0 or bytes.decode_u16(p + 14) != 0x21:
			faults.append("OW-12: a directory record is not stamped 1980-01-01 00:00")
		cd += 46 + bytes.decode_u16(p + 28) + bytes.decode_u16(p + 30) + bytes.decode_u16(p + 32)
	var r := OWWorldArchive.read(bytes)
	if not r.ok:
		faults.append("the reader refuses it: %s" % r.message)
		return faults
	for rel: String in source["files"]:
		if not r.files.has(rel):
			faults.append("OW-8/9: %s from the source is missing" % rel)
		else:
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(r.files[rel])
			if ctx.finish().hex_encode() != source["files"][rel]:
				faults.append("OW-8/11: %s differs from the source's bytes" % rel)
	if r.files.size() != source["files"].size():
		faults.append("%d files, the source has %d" % [r.files.size(), source["files"].size()])
	return faults

func _bytes_less(a: PackedByteArray, b: PackedByteArray) -> bool:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return a[i] < b[i]
	return a.size() < b.size()

func test_base_world_packs_to_a_conforming_file(t) -> void:
	var doc := _doc()
	var r := OWWorldArchive.read_file(P.FIXTURES + "/pass-good.owworld")
	var packed := OWWorldArchive.pack_files(r.files, "abbey")
	t.ok(packed.ok, "packed")
	t.eq(packed.names[0], "mimetype", "the marker first")
	var faults := _writer_faults(packed.bytes, doc["source"], "abbey/")
	t.eq(faults, PackedStringArray(), "writer faults")
	var again := OWWorldArchive.pack_files(r.files, "abbey")
	t.eq(again.bytes, packed.bytes, "same input, same bytes (OW-12)")
	t.done()

func test_folder_on_disk_packs_the_parts_only(t) -> void:
	var doc := _doc()
	var root := _tmp("abbey")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	var r := OWWorldArchive.read_file(P.FIXTURES + "/pass-good.owworld")
	_write_tree(root, r.files)
	# what a folder in a repository carries that is not the world
	_write_tree(root, {"README.md": "# abbey".to_utf8_buffer(), ".git/HEAD": "ref".to_utf8_buffer(),
		".atlas/charts.json": "{}".to_utf8_buffer(), "elements/character/.DS_Store": PackedByteArray([0]),
		"elements/character/ana--0000ab01.json.meta": "fileFormatVersion: 2\nguid: 0123456789abcdef0123456789abcdef\n".to_utf8_buffer()})
	var packed := OWWorldArchive.pack_folder(root)
	t.ok(packed.ok, "packed (%s)" % packed.message)
	t.eq(_writer_faults(packed.bytes, doc["source"], "abbey/"), PackedStringArray(), "writer faults")
	t.ok("records/lab/ledger.bin.meta" in OWWorldArchive.read(packed.bytes).files, "a producer's own .meta travels")
	t.ok("records/lab/.cursor" in OWWorldArchive.read(packed.bytes).files, "a producer's dot-file travels")
	var out := _tmp("abbey.owworld")
	var written := OWWorldArchive.pack(root, out)
	t.ok(written.ok, "written to disk")
	t.eq(FileAccess.get_file_as_bytes(out), packed.bytes, "the file is the bytes")
	t.ok(not OWWorldArchive.pack(root, root + "/self.owworld").ok, "refuses to write inside the folder it packs")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

func test_private_records_left_out_unless_asked(t) -> void:
	var doc := _doc()
	var asked := OWWorldArchive.read_file(P.FIXTURES + "/pass-OW-8-private-asked.owworld")
	var left := OWWorldArchive.read_file(P.FIXTURES + "/pass-OW-8-private-left-out.owworld")
	var root := _tmp("abbey")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	_write_tree(root, asked.files)
	var by_default := OWWorldArchive.read(OWWorldArchive.pack_folder(root).bytes)
	t.eq(by_default.files, left.files, "the default side: records/fold/ out whole, RECORDS.json byte-exact")
	var when_asked := OWWorldArchive.read(OWWorldArchive.pack_folder(root, false, true).bytes)
	t.eq(when_asked.files, asked.files, "the asked side: records/fold/ whole")
	t.eq(_writer_faults(OWWorldArchive.pack_folder(root, false, true).bytes, doc["sources"]["private"], "abbey/"), PackedStringArray(), "writer faults, asked")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

## The share (folder spec section 4.8, OW-23): the copy side's world packed again as a share gives the share side's
## files and names what the side's left_out names, the hidden, the unread and the unnamed picture apart; packed as a
## copy, the copy side's.
func test_share_leaves_hidden_and_unread_out(t) -> void:
	var doc := _doc()
	var copy := OWWorldArchive.read_file(P.FIXTURES + "/pass-OW-23-copy-carries-unread.owworld")
	var share := OWWorldArchive.read_file(P.FIXTURES + "/pass-OW-23-share-leaves-unread-out.owworld")
	t.ok(copy.ok and share.ok, "both sides read")
	var left: Dictionary = {}
	for f in doc["fixtures"]:
		if f["file"] == "pass-OW-23-share-leaves-unread-out.owworld":
			left = f.get("left_out", {})
	t.ok(not left.is_empty(), "the share side names what it leaves out")
	var root := _tmp("abbey")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	_write_tree(root, copy.files)
	var as_share := OWWorldArchive.pack_folder(root, false, false, false, false)
	t.ok(as_share.ok, "packed as a share (%s)" % as_share.message)
	t.eq(OWWorldArchive.read(as_share.bytes).files, share.files, "the share side's files, byte for byte")
	t.eq(as_share.hidden_left_out, PackedStringArray(left.get("hidden", [])), "the hidden left out, by path")
	t.eq(as_share.unread_left_out, PackedStringArray(left.get("unread", [])), "the unread left out, apart from the hidden")
	t.eq(as_share.media_left_out, PackedStringArray(left.get("media", [])), "the picture nothing names, apart from both")
	# The set's seven ways to get it wrong, each a share that carries one file (the twin's: of two) this one leaves out.
	var wrong := []
	for f in doc["fixtures"]:
		if (f["file"] as String).begins_with("fail-OW-23-"):
			var extra := OWWorldArchive.read_file(P.FIXTURES + "/" + f["file"]).files
			for rel: String in share.files:
				t.ok(extra.get(rel) == share.files[rel], "%s: carries the share's %s" % [f["file"], rel])
				extra.erase(rel)
			t.eq(extra.size(), 1, "%s: and one file more" % f["file"])
			wrong.append_array(extra.keys())
	wrong.sort()
	var named := Array(as_share.hidden_left_out) + Array(as_share.unread_left_out) + Array(as_share.media_left_out)
	named.erase("elements/character/pair-b--0000ab08.json")   # the hidden one of the two: no file of the set carries it alone
	named.sort()
	t.eq(wrong, named, "each of them one this share leaves out and names")
	var as_copy := OWWorldArchive.pack_folder(root)
	t.eq(OWWorldArchive.read(as_copy.bytes).files, copy.files, "by default a copy: every file byte for byte")
	t.ok(as_copy.hidden_left_out.is_empty() and as_copy.unread_left_out.is_empty(), "and a copy names nothing left out")
	t.eq(_writer_faults(as_copy.bytes, doc["sources"]["hidden"], "abbey/"), PackedStringArray(), "writer faults, copy")
	var w := OWWorld.from_files(copy.files)
	t.eq(OWWorldArchive.read(w.pack("abbey", false, false).bytes).files, share.files, "a world's pack as a share")
	t.eq(OWWorldArchive.read(w.pack("abbey").bytes).files, copy.files, "a world's pack, a copy by default")
	t.ok(OWWorldArchive.pack(root, _tmp("abbey-share.owworld"), false, false, false, false).ok, "pack writes a share to disk")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

## The mark's values: absent, null and false travel in a share; any other value (true, 0, "", {}) is the mark. And the
## two cases the folder reader serves but a share must not: a file not UTF-8, and a body whose id is empty.
func test_share_reads_the_mark_and_reads_strictly(t) -> void:
	var world := '{"id": "019a9200-0000-7000-8000-000000000001", "name": "W"}'.to_utf8_buffer()
	var rel := "elements/character/bo--000000c1.json"
	for mark in [["", false], [', "hidden": null', false], [', "hidden": false', false], [', "hidden": true', true],
			[', "hidden": 0', true], [', "hidden": ""', true], [', "hidden": {}', true]]:
		var body := ('{"id": "019a9300-0000-7000-8000-0000000000c1", "name": "Bo"%s}' % mark[0]).to_utf8_buffer()
		var files := {"world.json": world, rel: body}
		var out := OWWorldArchive.leave_out_for_share(files)
		var label: String = "no mark" if mark[0] == "" else mark[0].substr(2)
		t.eq(files.has(rel), not mark[1], label + (": left out" if mark[1] else ": travels"))
		t.eq(out["hidden"].size(), 1 if mark[1] else 0, label + ": counted hidden")
		t.eq(out["unread"].size(), 0, label + ": nothing unread")
	var latin := '{"id": "019a9300-0000-7000-8000-0000000000c1", "name": "caf'.to_utf8_buffer()
	latin.append(0xE9)
	latin.append_array('"}'.to_utf8_buffer())
	var bad := {"world.json": world, rel: latin}
	t.eq(OWWorldArchive.leave_out_for_share(bad)["unread"], PackedStringArray([rel]), "not UTF-8: unread")
	var empty := {"world.json": world, rel: '{"id": "", "name": "Bo"}'.to_utf8_buffer()}
	t.eq(OWWorldArchive.leave_out_for_share(empty)["unread"], PackedStringArray([rel]), "an empty id: unread")
	t.done()

func test_api_block_stripped_unless_kept(t) -> void:
	var r := OWWorldArchive.read_file(P.FIXTURES + "/pass-OW-10-api.owworld")
	var root := _tmp("abbey")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	_write_tree(root, {"world.json": r.held_world_json})
	var stripped := OWWorldArchive.read(OWWorldArchive.pack_folder(root).bytes)
	t.ok(not stripped.held_world_json.get_string_from_utf8().contains("\"api\""), "a portable file has no api block")
	var kept := OWWorldArchive.read(OWWorldArchive.pack_folder(root, true).bytes)
	t.eq(kept.held_world_json, r.held_world_json, "keep_api: world.json byte for byte")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

## A world held in memory packs without the api block too, as a copy and as a share: read from a linked folder, its
## world.json holds one. The world itself keeps it, and OWWorld.pack has no keep_api: OWWorldArchive.pack does.
func test_a_worlds_pack_has_no_api_block(t) -> void:
	var held := OWWorldArchive.read_file(P.FIXTURES + "/pass-OW-10-api.owworld").held_world_json
	t.ok(held.get_string_from_utf8().contains("\"api\""), "the fixture's world.json holds one")
	var root := _tmp("abbey")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	_write_tree(root, {"world.json": held})
	var folder := OWWorldArchive.read(OWWorldArchive.pack_folder(root).bytes).held_world_json
	var w := OWWorld.read_folder(root)
	for c in [["a copy", w.pack("abbey")], ["a copy with the author fields", w.pack("abbey", true)],
			["a share", w.pack("abbey", false, false)]]:
		t.ok(c[1].ok, "%s: packed (%s)" % [c[0], c[1].message])
		t.eq(OWWorldArchive.read(c[1].bytes).held_world_json.get_string_from_utf8(), folder.get_string_from_utf8(),
			"%s: world.json as pack_folder writes it, no api block" % c[0])
	t.eq(w.to_files()["world.json"], held, "the world's own world.json is untouched")
	# One that is not UTF-8 cannot be rewritten without changing it: refused, as pack_folder refuses it.
	var latin := '{"id": "w1", "api": {}, "name": "caf'.to_utf8_buffer()
	latin.append(0xE9)
	latin.append_array('"}'.to_utf8_buffer())
	var refused := OWWorld.from_files({"world.json": latin}).pack("w")
	t.ok(not refused.ok and refused.bytes.is_empty() and refused.message.contains("api block cannot be stripped"),
		"not UTF-8: refused in words (%s)" % refused.message)
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

## A copy of a world held in memory holds what the TypeScript SDK's writeWorldFile carries into one: world.json, the
## three content folders without dot-names and .meta files, records/ whole, and a tool's dot-folder at the top. Anything
## else the world was opened with (an .env beside it, above all) is left out and named. The world keeps every file.
func test_a_worlds_copy_leaves_out_what_is_no_part_of_it(t) -> void:
	var kept := [".atlas/.state", ".atlas/charts.json", "elements/character/a.json", "elements/character/notes.txt",
		"media/p.png", "media/p.meta.json", "records/lab/.cursor", "records/lab/b.meta", "world.json"]
	var out := [".env", "drafts/one.json", "elements/.env", "elements/character/.env", "elements/character/a.json.meta",
		"media/.env", "media/.x/p.png", "media/p.png.meta", "notes.md", "spatial/.old/p.json"]
	var files := {}
	for rel: String in kept + out:
		files[rel] = '{"id": "x", "name": "X"}'.to_utf8_buffer()
	# A world folder zipped whole by hand, opened and packed again: the way an .env got into one.
	var opened := OWWorldArchive.read(OWWorldArchive.pack_files(files, "w").bytes)
	t.ok(opened.ok and opened.files.has(".env"), "the reader keeps every file of the archive it opened (%s)" % opened.message)
	kept.sort()
	out.sort()
	for c in [["a copy", false], ["a copy with the author fields", true]]:
		var w := opened.to_world()
		var p := w.pack("w", c[1])
		t.ok(p.ok, "%s: packed (%s)" % [c[0], p.message])
		var got := OWWorldArchive.read(p.bytes).files.keys()
		got.sort()
		t.eq(got, kept, "%s: what it carries" % c[0])
		t.eq(Array(p.outside_left_out), out, "%s: what it leaves out, named" % c[0])
		t.ok(w.to_files().has(".env"), "%s: the world held keeps its files" % c[0])
	t.eq(OWWorldArchive.pack_files(files, "w").names.size(), files.size() + 1, "pack_files writes what it is handed, as before")
	t.done()

func _pack_real(t, root: String, label: String) -> void:
	var t0 := Time.get_ticks_msec()
	var packed := OWWorldArchive.pack_folder(root)
	var ms_pack := Time.get_ticks_msec() - t0
	t.ok(packed.ok, "%s packs (%s)" % [label, packed.message])
	t0 = Time.get_ticks_msec()
	var r := OWWorldArchive.read(packed.bytes)
	var ms_read := Time.get_ticks_msec() - t0
	t.ok(r.ok, "%s reads back (%s)" % [label, r.message])
	# By default the author fields are left out: a file the pack lists has lost them and is the same object otherwise;
	# every other file is the folder's bytes. A file that holds one and keeps it was not one the pack may rewrite
	# (OWWorldArchive.without_author_fields: a number Godot reads or writes otherwise, mostly).
	var left := {}
	for rel in packed.author_fields_left_out:
		left[rel] = true
	var same := 0
	var stripped := 0
	var holding := 0
	for rel: String in r.files:
		var src := FileAccess.get_file_as_bytes(root + "/" + rel)
		if not left.has(rel):
			if r.files[rel] == src:
				same += 1
			if rel.begins_with("elements/") or rel.begins_with("spatial/"):
				var ascii := src.get_string_from_ascii()
				for field: String in OWWorldArchive.AUTHOR_FIELDS:
					if ascii.contains("\"" + field + "\""):
						holding += 1
						break
			continue
		var was = JSON.parse_string(src.get_string_from_utf8())
		var now = JSON.parse_string((r.files[rel] as PackedByteArray).get_string_from_utf8())
		for field: String in OWWorldArchive.AUTHOR_FIELDS:
			was.erase(field)
		if now == was and r.files[rel] != src:
			stripped += 1
	t.eq(same + stripped, r.files.size(), "%s: every packed file is the folder's bytes, or its object without the author fields" % label)
	t.eq(stripped, packed.author_fields_left_out.size(), "%s: every file listed lost them" % label)
	print("       %s: %d files without their author fields, %d kept with them (a number Godot reads or writes otherwise)" % [label, stripped, holding])
	var copy := OWWorldArchive.pack_folder(root, false, false, true)
	t.ok(copy.author_fields_left_out.is_empty(), "%s: asked, nothing left out" % label)
	var back := OWWorldArchive.read(copy.bytes)
	var copied := 0
	for rel: String in back.files:
		if back.files[rel] == FileAccess.get_file_as_bytes(root + "/" + rel):
			copied += 1
	t.eq(copied, back.files.size(), "%s: asked, every packed file is the folder's bytes" % label)
	var w := r.to_world()
	t.eq(w.elements.size(), P.count_element_files(root), "%s: every element in the archive" % label)
	print("       %s: %d entries, %.1f MB, packed in %d ms, read back (every rule, every CRC) in %d ms" % [label, packed.names.size(), packed.bytes.size() / 1e6, ms_pack, ms_read])

func test_moppetopia_round_trip(t) -> void:
	if not FileAccess.file_exists(P.moppetopia() + "/world.json"):
		t.skip("no Moppetopia folder at OW_MOPPETOPIA ('%s')" % P.moppetopia())
		return
	_pack_real(t, P.moppetopia(), "Moppetopia")
	t.done()

func test_sikelia_round_trip(t) -> void:
	if not FileAccess.file_exists(P.sikelia() + "/world.json"):
		t.skip("no Sikelia folder at OW_SIKELIA ('%s')" % P.sikelia())
		return
	_pack_real(t, P.sikelia(), "Sikelia")
	t.done()

func test_zip64_from_65535_entries(t) -> void:
	var files := {"world.json": "{\n  \"id\": \"w\"\n}\n".to_utf8_buffer()}
	for i in 65534:
		files["media/%05d.txt" % i] = PackedByteArray([i & 0xFF])
	var packed := OWWorldArchive.pack_files(files, "big")
	var w := OWZip.walk(packed.bytes)
	t.ok(w.zip64, "the zip64 end record is written")
	t.eq(w.entries.size(), 65536, "every entry in the directory (the marker too)")
	var r := OWWorldArchive.read(packed.bytes)
	t.ok(r.ok, "reads (%s)" % r.message)
	t.eq(r.files.size(), 65535, "every file back")
	t.done()

# -- The writer refuses a name its reader refuses (folder spec section 4.7's writer rules) -----------------------------

func test_entry_names_fault_refuses_what_the_reader_refuses_by_the_writers_cause(t) -> void:
	# The TypeScript SDK's writeWorldFile vectors as the names a pack would write (the marker, then each file under its
	# top folder), with its causes: the fixture marks every such file writer: refuse.
	var cases := [
		["a .. segment", "unsafe_path", ["w/world.json", "w/../x"]],
		["a top of ..", "unsafe_path", ["../w/world.json"]],
		["a backslash", "unsafe_path", ["w/world.json", "w/media\\a.png"]],
		["listed twice", "unsafe_path", ["w/world.json", "w/world.json"]],
		["a Windows device name", "name", ["w/world.json", "w/media/aux.png"]],
		["a top ending in a dot", "name", ["w./world.json"]],
		["a reserved character", "name", ["w/world.json", "w/media/a?.png"]],
		["two names one by the fold", "collision", ["w/world.json", "w/media/A.png", "w/media/a.png"]],
		["a file and a folder", "unsafe_path", ["w/world.json", "w/media/a", "w/media/a/b.png"]],
		["a top named mimetype", "unsafe_path", ["mimetype/world.json"]],
		["a top named MimeType", "collision", ["MimeType/world.json"]],
	]
	for c in cases:
		var names := PackedStringArray([OWWorldArchive.MARKER])
		names.append_array(PackedStringArray(c[2]))
		var fault := OWWorldArchive.entry_names_fault(names)
		t.eq(fault.get("reason", ""), c[1], "%s: the cause (%s)" % [c[0], fault.get("message", "")])
		t.ok(str(fault.get("message", "")) != "", "%s: in words" % c[0])
	var fine := OWWorldArchive.entry_names_fault(PackedStringArray(
		[OWWorldArchive.MARKER, "w/elements/character/a.json", "w/media/a.png", "w/world.json"]))
	t.eq(fine, {}, "a world as written passes")
	t.done()

func test_pack_of_a_folder_named_mimetype_or_MimeType_is_refused_nothing_written(t) -> void:
	# The door calls the check: a top folder named as the marker is a file and a folder beside it, and one in another
	# case is one name with it, as writeWorldFile refuses both (npm's vectors for topDir), as a copy and as a share.
	var world := '{\n  "id": "0192a000-aaaa-7bbb-8ccc-000000000001",\n  "name": "W"\n}\n'.to_utf8_buffer()
	for pair in [["mimetype", "unsafe_path", "lower"], ["MimeType", "collision", "upper"]]:
		for hidden in [true, false]:
			var root := _tmp("names-%s-%s/%s" % [pair[2], "copy" if hidden else "share", pair[0]])
			_write_tree(root, {"world.json": world})
			var p := OWWorldArchive.pack_folder(root, false, false, false, hidden)
			t.ok(not p.ok and p.bytes.is_empty(), "%s: refused, nothing packed" % pair[0])
			t.ok(p.message.contains(", %s: " % pair[1]) and p.message.ends_with("nothing was written"),
				"%s: the cause in the words (%s)" % [pair[0], p.message])
	var control := _tmp("names-control/w")
	_write_tree(control, {"world.json": world, "media/a.png": "PNG".to_utf8_buffer()})
	var c := OWWorldArchive.pack_folder(control)
	t.eq(c.names, PackedStringArray(["mimetype", "w/media/a.png", "w/world.json"]), "the control packs")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

## Folder spec OW-4: a path segment exactly __MACOSX, .DS_Store or Thumbs.db, as written, is the operating system's and
## never the world's: no writer emits one, records/ and media/ included, whatever it is handed. Any other name keeps
## what it had (thumbs.db is a producer's own file).
const _OS_JUNK := ["__MACOSX", ".DS_Store", "Thumbs.db"]

func _junk_in(names: Array) -> PackedStringArray:
	var found := PackedStringArray()
	for name: String in names:
		for seg in name.split("/"):
			if seg in _OS_JUNK:
				found.append(name)
				break
	return found

func _files_under(root: String, rel := "") -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(root + ("/" + rel if rel != "" else ""))
	d.include_hidden = true
	for f in d.get_files():
		out.append(rel + "/" + f if rel != "" else f)
	for sub in d.get_directories():
		out.append_array(_files_under(root, rel + "/" + sub if rel != "" else sub))
	return out

func test_the_three_os_names_are_never_written_at_any_depth(t) -> void:
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	var base := OWWorldArchive.read_file(P.FIXTURES + "/pass-good.owworld")
	var junk := {"records/test-producer/a.json": "{}".to_utf8_buffer(),
		"records/test-producer/Thumbs.db": PackedByteArray([1]), "records/test-producer/.DS_Store": PackedByteArray([1]),
		"records/test-producer/__MACOSX/._a.json": PackedByteArray([1]), "records/Thumbs.db": PackedByteArray([1]),
		"media/Thumbs.db": PackedByteArray([1]), "media/.DS_Store": PackedByteArray([1]),
		"media/__MACOSX/._a.png": PackedByteArray([1]), "__MACOSX/._world.json": PackedByteArray([1]),
		"elements/Thumbs.db": PackedByteArray([1]), "elements/character/Thumbs.db": PackedByteArray([1]),
		"elements/__MACOSX/x.json": "{\"id\":\"mac\"}".to_utf8_buffer(),
		"records/other-producer/thumbs.db": "kept".to_utf8_buffer()}
	var root := _tmp("abbey")
	_write_tree(root, base.files)
	_write_tree(root, junk)
	var kept := ["abbey/records/test-producer/a.json", "abbey/media/a.png", "abbey/records/other-producer/thumbs.db"]
	# pack and pack_folder, from the folder on disk
	var packed := OWWorldArchive.pack_folder(root)
	t.ok(packed.ok, "packed (%s)" % packed.message)
	t.eq(_junk_in(packed.names), PackedStringArray(), "pack_folder emits none of the three")
	for name in kept:
		t.ok(name in packed.names, "pack_folder keeps %s" % name)
	var on_disk := OWWorldArchive.pack(root, _tmp("abbey.owworld"))
	t.eq(_junk_in(on_disk.names), PackedStringArray(), "pack emits none of the three")
	# pack_files, handed them
	var files: Dictionary = base.files.duplicate()
	files.merge(junk)
	var handed := OWWorldArchive.pack_files(files, "abbey")
	t.eq(_junk_in(handed.names), PackedStringArray(), "pack_files emits none of the three it is handed")
	for name in kept:
		t.ok(name in handed.names, "pack_files keeps %s" % name)
	# OWWorld: a world holding them among its other files writes and packs none of them
	var w := OWWorld.from_files(files)
	t.eq(_junk_in(w.to_files().keys()), PackedStringArray(), "to_files holds none of the three")
	var wp := w.pack("abbey")
	t.ok(wp.ok, "the world packs (%s)" % wp.message)
	t.eq(_junk_in(wp.names), PackedStringArray(), "OWWorld.pack emits none of the three")
	for name in kept:
		t.ok(name in wp.names, "OWWorld.pack keeps %s" % name)
	var out := _tmp("written")
	t.eq(w.write_folder(out), OK, "written")
	var written := _files_under(out)
	t.eq(_junk_in(written), PackedStringArray(), "write_folder writes none of the three")
	for name: String in kept:
		t.ok(name.trim_prefix("abbey/") in written, "write_folder keeps %s" % name)
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()

## The judge of a writer's file on the junk source, as the set judges its writer cases: the reader accepts it, every
## file the writer keeps is there byte for byte and nothing else is held, and no entry has one of OW-4's names (the
## reader drops them, so only the entries show one). The archive's own MUST rules are _writer_faults' (above), which
## the set's files, made by its generator, need not meet: this addon's own output is held to both.
func _ow4_faults(bytes: PackedByteArray, kept: Dictionary) -> PackedStringArray:
	var faults := PackedStringArray()
	var r := OWWorldArchive.read(bytes)
	if not r.ok:
		return PackedStringArray(["the reader refuses it: %s" % r.message])
	for rel: String in kept:
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(r.files.get(rel, PackedByteArray()))
		if not r.files.has(rel) or ctx.finish().hex_encode() != kept[rel]:
			faults.append("OW-8/11: %s is not the source's bytes" % rel)
	if r.files.size() != kept.size():
		faults.append("%d files, the writer keeps %d" % [r.files.size(), kept.size()])
	for e: OWZip.Entry in OWZip.walk(bytes).entries:
		if not _junk_in([e.name]).is_empty():
			faults.append("OW-4: %s is the operating system's" % e.name)
	return faults

## The junk source's two writer cases (OW-4, serial 169): the source (records/lab/ and media/ each holding a Thumbs.db
## and a .DS_Store), every file taken from the reader case's own entries and held to the source's sha256, written to a
## folder and packed. The judge accepts the -written case and what pack_folder, pack_files and a world's pack emit, each
## with the -written case's files byte for byte, and refuses the fail- case, which carries records/lab/Thumbs.db.
func test_the_junk_source_packs_as_its_two_writer_cases_say(t) -> void:
	var src: Dictionary = _doc()["sources"]["junk"]
	var top: String = src["top"] + "/"
	var raw := FileAccess.get_file_as_bytes(P.FIXTURES + "/pass-OW-4-junk-inside-records.owworld")
	var files := {}
	for e: OWZip.Entry in OWZip.walk(raw).entries:
		if e.name.begins_with(top) and not e.name.ends_with("/"):
			files[e.name.substr(top.length())] = OWZip.inflate(raw, e, {})
	var names := files.keys()
	names.sort()
	var want: Array = src["files"].keys()
	want.sort()
	t.eq(names, want, "the source's files, from the reader case's entries")
	for rel: String in src["files"]:
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(files.get(rel, PackedByteArray()))
		t.eq(ctx.finish().hex_encode(), src["files"][rel], "%s is the source's bytes" % rel)
	var kept := {}
	for rel: String in src["files"]:
		if not rel in src["junk"]:
			kept[rel] = src["files"][rel]
	var written_path := P.FIXTURES + "/pass-OW-4-junk-inside-records-written.owworld"
	t.eq(_ow4_faults(FileAccess.get_file_as_bytes(written_path), kept), PackedStringArray(), "the judge accepts the -written case")
	t.eq(_ow4_faults(FileAccess.get_file_as_bytes(P.FIXTURES + "/fail-OW-4-junk-written.owworld"), kept),
		PackedStringArray(["OW-4: abbey/records/lab/Thumbs.db is the operating system's"]), "the judge refuses the fail- case, for its one name")
	var written := OWWorldArchive.read_file(written_path).files
	var root := _tmp("abbey")
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	_write_tree(root, files)
	var from_folder := OWWorldArchive.pack_folder(root)
	t.ok(from_folder.ok, "pack_folder packs the source (%s)" % from_folder.message)
	var handed := OWWorldArchive.pack_files(files, "abbey")
	var world := OWWorld.from_files(files).pack("abbey")
	for pair in [["pack_folder", from_folder], ["pack_files", handed], ["OWWorld.pack", world]]:
		var p: OWWorldArchive.Packed = pair[1]
		t.eq(_ow4_faults(p.bytes, kept), PackedStringArray(), "%s: the judge accepts it, as the -written case says" % pair[0])
		t.eq(_writer_faults(p.bytes, {"files": kept}, "abbey/"), PackedStringArray(), "%s: writer faults" % pair[0])
		t.eq(OWWorldArchive.read(p.bytes).files, written, "%s: the -written case's files, byte for byte" % pair[0])
	P.remove_tree(ProjectSettings.globalize_path(P.TMP))
	t.done()
