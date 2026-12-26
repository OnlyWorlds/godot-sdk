extends RefCounted
## A world folder is read, packed, written and removed from through no link: a symbolic link, and on Windows a junction
## or mount point. The path a caller gives may be one. Each test makes its links itself, in the run's own scratch
## folder, and takes each away by the link's own path before it ends. A link to a folder is a junction on Windows,
## which needs no rights; a link to a file needs them there, and a test of one skips where the system will not make it.

const P := preload("res://tests/paths.gd")
const LINK := "a link: not followed, so what it leads to was not read"

var _made := PackedStringArray()   # the links this test made, absolute

# -- A world, one outside it, and the links ------------------------------------------------------------------------------

static func _put(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

static func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)

static func _body(id: String, name: String) -> String:
	return JSON.stringify({"id": id, "name": name})

## A folder of its own for one test, absolute: world/ (world.json, one Character) and outside/ (one file for each case).
func _base(name: String) -> String:
	var base := ProjectSettings.globalize_path(P.TMP + "/links-" + name)
	_put(base + "/world/world.json", _body("w-in", "Inside"))
	_put(base + "/world/elements/character/in.json", _body("in", "Inside"))
	_put(base + "/outside/world.json", _body("w-out", "Outside"))
	_put(base + "/outside/character/out.json", _body("out", "Outside"))
	_put(base + "/outside/elements/character/out.json", _body("out", "Outside"))
	_put(base + "/outside/notes/secret.md", "Outside")
	return base

## Makes [param at] a link to [param to]; false when the system will not.
func _link(to: String, at: String) -> bool:
	DirAccess.make_dir_recursive_absolute(at.get_base_dir())
	var code: int
	if OS.get_name() == "Windows":
		var args := ["/c", "mklink"]
		if DirAccess.dir_exists_absolute(to):
			args.append("/J")
		code = OS.execute("cmd", args + [at.replace("/", "\\"), to.replace("/", "\\")], [], true)
	else:
		code = OS.execute("ln", ["-s", to, at])
	if code == 0:
		_made.append(at)
	return code == 0

## Takes the links away, each by its own path, never by what it leads to.
func _unlink_all() -> void:
	for at in _made:
		if OS.get_name() == "Windows":
			DirAccess.remove_absolute(at)
		else:
			OS.execute("rm", [at])
	_made.clear()

func _clear(base: String) -> void:
	_unlink_all()
	P.remove_tree(base)

static func _names(w: OWWorld) -> Array:
	return w.elements.map(func(e): return e.name) if w != null else ["refused"]

static func _is_link(dir: String, name: String) -> bool:
	return OWWorld._links_in(dir, [name]).has(name)

const NO_FILE_LINK := "this account may not make a link to a file"

# -- Reading and packing -------------------------------------------------------------------------------------------------

# Each case: [label, the link's path in the world, what it leads to outside, whether that is a file, what the reader says].
const CASES := [
	["a type folder", "elements/location", "character", false, ["Inside"], ["elements/location: " + LINK]],
	["a folder under spatial", "spatial/map", "character", false, ["Inside"], ["spatial/map: " + LINK]],
	["a folder that is no type", "elements/vessel", "character", false, ["Inside"], ["elements/vessel: " + LINK]],
	["spatial whole", "spatial", "elements", false, ["Inside"], ["spatial: " + LINK]],
	["an element's file", "elements/object/out.json", "character/out.json", true, ["Inside"], ["elements/object/out.json: " + LINK]],
	["a folder in records", "records/notes", "notes", false, ["Inside"], []],
	["records whole", "records", "notes", false, ["Inside"], []],
	["media whole", "media", "notes", false, ["Inside"], []],
	["a file in media", "media/maps/m.png", "notes/secret.md", true, ["Inside"], []],
]

func get_cases() -> Array:
	var out := []
	for i in CASES.size():
		out.append(["passes over and never packs " + CASES[i][0], _case.bind(i)])
	return out

func _case(t, i: int) -> void:
	var c: Array = CASES[i]
	var base := _base("case-%d" % i)
	if not _link(base + "/outside/" + c[2], base + "/world/" + c[1]):
		_clear(base)
		if c[3]:
			t.skip(NO_FILE_LINK)
		else:
			t.fail("the link was not made")
		return
	var w := OWWorld.read_folder(base + "/world")
	t.eq(_names(w), c[4], "what is read")
	t.eq(Array(w.errors), c[5], "each link named, once")
	_never_packs(t, base, c[1])
	_clear(base)
	t.done()

func _never_packs(t, base: String, rel: String) -> void:
	for whole in [false, true]:   # a share, and a byte copy with every record
		var p := OWWorldArchive.pack(base + "/world", base + "/out.owworld", whole, whole, whole, whole)
		t.ok(not p.ok, "no pack")
		t.ok(p.message.contains("refused, link: ") and p.message.contains("'%s'" % rel), "the reason and the path: " + p.message)
		t.ok(p.bytes.is_empty() and not FileAccess.file_exists(base + "/out.owworld"), "nothing is written")

func test_elements_as_a_link_is_passed_over(t) -> void:
	var base := _base("elements")
	P.remove_tree(base + "/world/elements")
	t.ok(_link(base + "/outside/elements", base + "/world/elements"), "the link is made")
	var w := OWWorld.read_folder(base + "/world")
	t.eq(_names(w), [], "nothing outside is read")
	t.eq(Array(w.errors), ["elements: " + LINK], "named")
	_never_packs(t, base, "elements")
	_clear(base)
	t.done()

func test_world_json_as_a_link_is_no_world_json(t) -> void:
	var base := _base("world-json")
	DirAccess.remove_absolute(base + "/world/world.json")
	if not _link(base + "/outside/world.json", base + "/world/world.json"):
		_clear(base)
		t.skip(NO_FILE_LINK)
		return
	t.eq(OWWorld.read_folder(base + "/world"), null, "refused, as a folder with none")
	_never_packs(t, base, "world.json")
	_clear(base)
	t.done()

func test_the_path_given_may_be_a_link_or_lie_under_one(t) -> void:
	var base := _base("given")
	t.ok(_link(base + "/world", base + "/short"), "a link to the world")
	t.ok(_link(base, base + "/round"), "a link to the folder it lies in")
	for given in [base + "/short", base + "/round/world", base + "/short/"]:
		var w := OWWorld.read_folder(given)
		t.eq(_names(w), ["Inside"], given.get_file())
		t.eq(Array(w.errors), [], "nothing to say")
		t.ok(OWWorldArchive.pack_folder(given).ok, "packs")
		t.eq(w.write_folder(given), OK, "writes")
	# What stands inside is still asked, by whichever path the caller came.
	t.ok(_link(base + "/outside/character", base + "/world/elements/location"), "a link inside")
	t.eq(Array(OWWorld.read_folder(base + "/short").errors), ["elements/location: " + LINK], "named")
	t.eq(OWWorld.delete_element(base + "/short", "in"), OK, "an element inside is removed")
	_clear(base)
	t.done()

func test_a_link_whose_target_is_gone_is_a_link(t) -> void:
	var base := _base("gone")
	_put(base + "/away/location/x.json", "{}")
	t.ok(_link(base + "/away/location", base + "/world/elements/location"), "the folder link is made")
	var file := _link(base + "/outside/character/out.json", base + "/world/elements/object/new.json")
	P.remove_tree(base + "/away")
	DirAccess.remove_absolute(base + "/outside/character/out.json")
	var w := OWWorld.read_folder(base + "/world")
	var want := ["elements/location: " + LINK]
	if file:
		want.append("elements/object/new.json: " + LINK)
	t.eq(Array(w.errors), want, "named")
	t.ok(not OWWorldArchive.pack_folder(base + "/world").ok, "no pack")
	if file:
		# A write would make the file the link names, outside the world.
		w.elements.clear()
		w.other_files["elements/object/new.json"] = "{}".to_utf8_buffer()
		t.eq(w.write_folder(base + "/world"), ERR_INVALID_DATA, "no write")
		t.ok(not FileAccess.file_exists(base + "/outside/character/out.json"), "nothing is made outside")
	_clear(base)
	t.done()

func test_a_link_with_a_name_a_pack_leaves_out_refuses_nothing(t) -> void:
	var base := _base("left-out")
	var world := base + "/world"
	_put(world + "/records/RECORDS.json", "[{\"producer\": \"mine\", \"private\": true}]")
	for at in ["media/.cache", "elements/character/.trash", "media/__MACOSX", "records/__MACOSX", "records/mine"]:
		t.ok(_link(base + "/outside/notes", world + "/" + at), at)
	_link(base + "/outside/notes/secret.md", world + "/media/m.png.meta")
	_link(base + "/outside/notes/secret.md", world + "/records/.DS_Store")
	var p := OWWorldArchive.pack_folder(world)
	t.ok(p.ok, p.message)
	t.eq(Array(p.names), ["mimetype", "world/elements/character/in.json", "world/records/RECORDS.json", "world/world.json"], "the pack")
	p = OWWorldArchive.pack_folder(world, false, true)
	t.ok(not p.ok and p.message.contains("'records/mine'"), "asked for with the private records, it refuses: " + p.message)
	_clear(base)
	t.done()

func test_the_records_manifest_is_read_through_no_link(t) -> void:
	var base := _base("manifest")
	_put(base + "/outside/RECORDS.json", "not a manifest")
	if not _link(base + "/outside/RECORDS.json", base + "/world/records/RECORDS.json"):
		_clear(base)
		t.skip(NO_FILE_LINK)
		return
	_never_packs(t, base, "records/RECORDS.json")
	_clear(base)
	t.done()

# -- Removing and writing ------------------------------------------------------------------------------------------------

func test_nothing_is_removed_through_a_link(t) -> void:
	var base := _base("remove")
	var world := base + "/world"
	t.ok(_link(base + "/outside/character", world + "/elements/location"), "a type folder")
	t.ok(_link(base + "/outside/character", world + "/spatial/map"), "one under spatial")
	_link(base + "/outside/character/out.json", world + "/elements/object/out.json")
	t.eq(OWWorld.delete_element(world, "out"), ERR_DOES_NOT_EXIST, "no file of the world holds the id")
	t.ok(FileAccess.file_exists(base + "/outside/character/out.json"), "the file outside is there")
	t.eq(OWWorld.delete_element(world, "in"), OK, "an element of the world still goes")
	t.ok(not FileAccess.file_exists(world + "/elements/character/in.json"), "its file is gone")
	_unlink_all()
	P.remove_tree(world + "/elements")
	t.ok(_link(base + "/outside/elements", world + "/elements"), "elements whole")
	t.eq(OWWorld.delete_element(world, "out"), ERR_DOES_NOT_EXIST, "nor there")
	t.ok(FileAccess.file_exists(base + "/outside/elements/character/out.json"), "the file outside is there")
	_clear(base)
	t.done()

func test_nothing_is_written_through_a_link(t) -> void:
	for c in [["elements/location", "character"], ["elements", "elements"], ["elements/character/in.json", "character/out.json"],
			["world.json", "world.json"], ["records", "notes"], ["records/notes", "notes"]]:
		var base := _base("write")
		var world := base + "/world"
		var w := OWWorld.read_folder(world)
		w.info.set_value("description", "changed")
		w.get_element("in").set_value("description", "changed")
		w.add_element(OWTypes.make("location", {"id": "new", "name": "New"}))
		w.other_files["records/notes/secret.md"] = "changed".to_utf8_buffer()
		var at: String = world + "/" + c[0]
		if FileAccess.file_exists(at):
			DirAccess.remove_absolute(at)
		else:
			P.remove_tree(at)
		if not _link(base + "/outside/" + c[1], at):
			t.ok(c[0].ends_with(".json"), "only a link to a file may be refused by the system")
			_clear(base)
			continue
		var before := _all_under(base + "/outside")
		var inside := _text(world + "/world.json")
		t.eq(w.write_folder(world), ERR_INVALID_DATA, "refused: " + c[0])
		t.eq(_all_under(base + "/outside"), before, "nothing outside changed: " + c[0])
		t.eq(_text(world + "/world.json"), inside, "nothing inside changed: " + c[0])
		t.ok(not FileAccess.file_exists(world + "/elements/location/new--new.json"), "nor made: " + c[0])
		_clear(base)
	# A link the write goes nowhere near stops nothing.
	var base := _base("write")
	t.ok(_link(base + "/outside/character", base + "/world/elements/object"), "a link beside it")
	var w := OWWorld.read_folder(base + "/world")
	w.get_element("in").name = "Changed"
	t.eq(w.write_folder(base + "/world"), OK, "written")
	t.eq(_names(OWWorld.read_folder(base + "/world")), ["Changed"], "and read back")
	_clear(base)
	t.done()

static func _all_under(dir: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir):
		out[dir + "/" + f] = _text(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.merge(_all_under(dir + "/" + d))
	return out

# -- What is no link -----------------------------------------------------------------------------------------------------

func test_a_file_with_two_names_is_no_link(t) -> void:
	var base := _base("hard")
	var to := base + "/outside/character/out.json"
	var at := base + "/world/elements/character/two.json"
	var code := OS.execute("cmd", ["/c", "mklink", "/H", at.replace("/", "\\"), to.replace("/", "\\")]) \
		if OS.get_name() == "Windows" else OS.execute("ln", [to, at])
	t.eq(code, 0, "the second name is made")
	t.eq(_names(OWWorld.read_folder(base + "/world")), ["Inside", "Outside"], "read")
	_clear(base)
	t.done()

## OneDrive's files, among others, carry the attribute a link carries on Windows, with another tag, and
## DirAccess.is_link goes by the attribute. A tag of the test's own stands in for theirs.
func test_the_attribute_with_another_tag_is_no_link(t) -> void:
	if OS.get_name() != "Windows":
		t.skip("the attribute is Windows' own")
		return
	var base := _base("tag")
	var world := base + "/world"
	_put(world + "/elements/object/tagged.json", _body("tagged", "Tagged"))
	_put(base + "/tag.ps1", TAG)
	OS.execute("powershell", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", base + "/tag.ps1",
		(world + "/elements/object/tagged.json").replace("/", "\\")])
	if not DirAccess.open(world + "/elements/object").is_link("tagged.json"):
		_clear(base)
		t.skip("the tag was not set")
		return
	t.ok(not _is_link(world + "/elements/object", "tagged.json"), "no link")
	t.ok(not _is_link(world + "/elements/object", "TAGGED.json"), "nor asked for in another case")
	t.ok(_link(world, base + "/short"), "a link to the world")
	t.ok(not _is_link(base + "/short/elements/object", "tagged.json"), "nor by a path that is one")
	for line in OWWorld.read_folder(world).errors:
		t.ok(not line.contains("a link"), "never said to be one: " + line)
	t.ok(OWWorldArchive.pack_folder(world).ok, "a pack is not refused for it")
	_clear(base)
	t.done()

const TAG := """param($p)
Add-Type -Namespace T -Name N -MemberDefinition @'
[DllImport("kernel32", CharSet=CharSet.Unicode)] public static extern IntPtr CreateFileW(string f, uint a, uint s, IntPtr x, uint d, uint g, IntPtr t);
[DllImport("kernel32")] public static extern bool DeviceIoControl(IntPtr h, uint c, byte[] i, int n, IntPtr o, int m, out int r, IntPtr v);
[DllImport("kernel32")] public static extern bool CloseHandle(IntPtr h);
'@
$b = [BitConverter]::GetBytes([uint32]0x123) + [BitConverter]::GetBytes([uint32]2) + [Guid]::NewGuid().ToByteArray() + [byte[]](1, 2)
$h = [T.N]::CreateFileW($p, 0x40000000, 0, [IntPtr]::Zero, 3, 0x02200000, [IntPtr]::Zero)
$r = 0
[void][T.N]::DeviceIoControl($h, 0x900A4, $b, $b.Length, [IntPtr]::Zero, 0, [ref]$r, [IntPtr]::Zero)
[void][T.N]::CloseHandle($h)
"""

func test_a_path_is_one_however_read_link_spells_it(t) -> void:
	for c in [["C:/w/elements/a.json", true], ["C:/w/elements/A.json", true], ["\\\\?\\C:\\w\\elements\\a.json", true],
			["C:/w/elements/b.json", false], ["C:/outside/a.json", false], ["\\\\?\\D:\\w\\elements\\a.json", false]]:
		t.eq(OWWorld._is_one_path(c[0], "C:/w/elements/a.json"), c[1], c[0])
	t.ok(OWWorld._is_one_path("UNC/server/share/w/a.json", "//server/share/w/a.json"), "a network folder's")
	t.done()

## The app aliases Windows itself keeps in this folder carry the attribute and are no links.
func test_an_app_alias_is_no_link(t) -> void:
	var dir := OS.get_environment("LOCALAPPDATA").replace("\\", "/") + "/Microsoft/WindowsApps"
	var aliases := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".exe") and DirAccess.open(dir).is_link(f)) \
		if DirAccess.dir_exists_absolute(dir) else []
	if aliases.is_empty():
		t.skip("no app alias on this machine")
		return
	t.eq(OWWorld._links_in(dir, aliases), {}, "%d aliases, no link" % aliases.size())
	t.done()

func test_a_world_in_the_project_and_in_the_user_folder_reads_as_ever(t) -> void:
	var w := OWWorld.read_folder(P.EXAMPLE)
	t.ok(w.elements.size() > 0 and w.errors.is_empty(), "res://")
	var copy := P.TMP + "/links-user"
	t.eq(w.write_folder(copy), OK, "written to user://")
	var back := OWWorld.read_folder(copy)
	t.eq(back.elements.size(), w.elements.size(), "user://")
	t.eq(Array(back.errors), [], "nothing to say")
	P.remove_tree(copy)
	t.done()
