class_name OWWorld
extends RefCounted
## One world: world.json and its elements, typed, read from a world folder or an [code].owworld[/code].
##
## Writing: an element nobody edited is written back as the bytes it was read with; an edited one
## (and world.json, once edited) in the folder spec's section 5 form ([OWJson]). An edit to a file that is not UTF-8,
## or that holds a number too large for a double, is never written: the first is refused by name
## ([method write_refusal]), the second is not read as an element at all ([member errors]).
##
## [codeblock]
## var world := OWWorld.read_folder("res://worlds/moppetopia")
## for pin: OWPin in world.of_type("pin"):
##     print(pin.name, " at ", pin.x, ",", pin.y)
## [/codeblock]

const ELEMENT_FOLDERS := ["elements", "spatial"]   # spatial/: the format's dated layout, map, pin, zone, marker only
## The four types the dated spatial/ layout holds, the only type folders read under it (folder spec section 4.8).
const SPATIAL_TYPES := ["map", "pin", "zone", "marker"]

## The folder read from ("" for a world read from an archive).
var root := ""
## world.json's typed view; its dictionary is the parsed file.
var info: OWWorldInfo
## world.json as read.
var world_bytes: PackedByteArray
## Every element, in the order read.
var elements: Array[OWElement] = []
## Files of the world that are not elements (media/, records/, a file of no known kind), by path inside the world,
## kept as bytes when the world came from an archive, so it packs back whole.
var other_files: Dictionary = {}
## What could not be read, one line each, the file's path first (a file that is not JSON, not an object, holds a number
## too large for a double ([constant OWJson.NUMBER_OUT_OF_RANGE]), an id seen twice; a name the folder format does not
## read as an element file, [method _name_refusal]). A file skipped this way stays in [member other_files] as its bytes,
## so a write or a pack carries it whole and a new element never takes its name. Ids are compared as written: one UUID
## in capitals and in lower case is two ids.
var errors := PackedStringArray()

var _by_id: Dictionary = {}
## Where each id in [member _by_id] was read (a file's path, or a place inside an export), for the line a second one gets.
var _where: Dictionary = {}

## Read a world folder: world.json and every [code]elements/<type>/*.json[/code] (and the legacy
## [code]spatial/{map,pin,zone,marker}/[/code]), the names compared as written, never by the file system's case-blind match: a type
## folder is one of the 22 type words in lower case, an element file ends in [code].json[/code] in lower case. A file
## that misses either only by its spelling ([code]X.JSON[/code], [code]elements/Character/[/code], or a folder that is no
## type) is skipped with a line in [member errors]. Media and records are not read. [code]null[/code] when there is no
## world.json, and when the folder holds world.json, elements/ or spatial/ in another case and not as written
## ([code]Elements/[/code], [code]World.JSON[/code]): those three names are read as written, so the world would read as
## empty, and the error printed names the cause, [code]name_case[/code], and both spellings ([method fixed_name_fault]).
## Each element's type, and so its class, is the one its body declares when that is one of the 22 slugs exactly, else
## its type folder's ([method declared_type]).
##
## A link inside the folder (a symbolic link, and on Windows a junction) is not followed, whatever it
## leads to: one at [code]elements[/code], [code]spatial[/code], a type folder or an element file has a line in
## [member errors], its reason beginning [code]a link:[/code], and a world.json that is one is no world.json.
## [param path] itself may be a link or lie under one. The names are asked when they are listed: a link put in while
## the folder is being read is not guarded against.
static func read_folder(path: String) -> OWWorld:
	path = path.replace("\\", "/").trim_suffix("/")
	var why := folder_fault(path)
	if why != "":
		push_error("OnlyWorlds: the world folder %s is refused, %s" % [path, why])
		return null
	var links := _links_in(path, ["world.json"] + ELEMENT_FOLDERS)
	if links.has("world.json"):
		push_error("OnlyWorlds: no world.json in %s: the one there is a link, and a world folder is read through no link" % path)
		return null
	var wpath := path + "/world.json"
	if not FileAccess.file_exists(wpath):
		push_error("OnlyWorlds: no world.json in %s" % path)
		return null
	var w := OWWorld.new()
	w.root = path
	w._set_world_json(FileAccess.get_file_as_bytes(wpath))
	var json := JSON.new()
	for top in ELEMENT_FOLDERS:
		var base: String = path + "/" + top
		if links.has(top):
			w.errors.append("%s: %s" % [top, _A_LINK])
			continue
		if not DirAccess.dir_exists_absolute(base):
			continue
		var folders := DirAccess.get_directories_at(base)
		# A link to a folder that is gone is listed among the files on Linux and macOS.
		var types := Array(folders) + Array(DirAccess.get_files_at(base)).filter(func(n): return OWTypes.SCRIPTS.has(n))
		types.sort()
		var linked := _links_in(base, types)
		for type in types:
			if type.begins_with("."):
				continue
			if linked.has(type):
				w.errors.append("%s/%s: %s" % [top, type, _A_LINK])
				continue
			if not folders.has(type):
				continue
			var names := Array(DirAccess.get_files_at(base + "/" + type)).filter(
				func(n): return not n.begins_with(".") and n.to_lower().ends_with(".json"))
			names.sort()
			var linked_files := _links_in(base + "/" + type, names)
			for name in names:
				var rel: String = top + "/" + type + "/" + name
				if linked_files.has(name):
					w.errors.append("%s: %s" % [rel, _A_LINK])
					continue
				# Godot on Windows cannot open some names another engine writes: skipped with the engine's reason,
				# not as an empty file that is not JSON.
				var cannot := engine_name_fault(rel) if OS.get_name() == "Windows" else ""
				if cannot != "":
					w.errors.append("%s: not read: %s" % [rel, cannot])
					continue
				w._add_file(rel, type, name, FileAccess.get_file_as_bytes(path + "/" + rel), json)
	return w

## A world from files keyed by their path inside it (what [method OWWorldArchive.Result.to_world] passes).
## [code]null[/code], as [method read_folder] answers, when a first-level name is world.json, elements or spatial in
## another case and the name itself is absent; the error printed names the cause and both spellings.
static func from_files(files: Dictionary) -> OWWorld:
	var tops := PackedStringArray()
	for rel: String in files:
		tops.append(rel.get_slice("/", 0))
	var why := fixed_name_fault(tops)
	if why != "":
		push_error("OnlyWorlds: the world's files are refused, %s" % why)
		return null
	var w := OWWorld.new()
	var json := JSON.new()
	var rels := files.keys()
	rels.sort()
	for rel: String in rels:
		if rel == "world.json":
			w._set_world_json(files[rel])
			continue
		var segs := rel.split("/")
		if segs.size() == 3 and ELEMENT_FOLDERS.has(segs[0]) and segs[2].to_lower().ends_with(".json") \
				and not segs[1].begins_with(".") and not segs[2].begins_with("."):
			w._add_file(rel, segs[1], segs[2], files[rel], json)
		else:
			w.other_files[rel] = files[rel]
	if w.info == null:
		w._set_world_json(PackedByteArray())
	return w

## The three fixed names of a world, read as written (folder spec section 4.8, ruled 2026-11-25).
const FIXED_NAMES := ["world.json", "elements", "spatial"]

## Why a level of a world holding [param names] is refused, or [code]""[/code]: a name of [param wanted] (the three fixed
## names) absent as written while one or more of [param names] is it in another case, compared by OW-18's fold
## ([method OWUnicode.fold]: NFC, then simple case folding), so [code]\u017Fpatial[/code] is spatial in another case. The
## reason begins with the cause, [code]name_case[/code], and names both spellings. A level holding both (only a disk that
## keeps case can) has no fault: the name as written is read, the other left unread. One listing answers it for the
## folder reader, [method from_files], the archive reader, the pack and the writer, never the file system's lookup,
## which folds case on Windows and macOS.
static func fixed_name_fault(names: PackedStringArray, wanted: Array = FIXED_NAMES) -> String:
	for want: String in wanted:
		if names.has(want):
			continue
		var key := OWUnicode.fold(want)
		var others := PackedStringArray()
		for n in names:
			if OWUnicode.fold(n) == key:
				others.append(n)
		if others.is_empty():
			continue
		others.sort()
		return ("name_case: it holds '%s' and no '%s', and the name is read as written, so '%s' is not %s and the "
			+ "world would read without it (folder spec section 4.8); rename it '%s'") \
			% ["', '".join(others), want, others[0], want, want]
	return ""

## [method fixed_name_fault] for a folder on disk, from its root's listing (files and folders, as written);
## [code]""[/code] for a folder that is not there.
static func folder_fault(path: String) -> String:
	if not DirAccess.dir_exists_absolute(path):
		return ""
	var names := DirAccess.get_files_at(path)
	names.append_array(DirAccess.get_directories_at(path))
	return fixed_name_fault(names)

## Why a link inside a world folder is in [member errors].
const _A_LINK := "a link: not followed, so what it leads to was not read"

## Which of [param names], each directly in the folder [param dir], are links, as a set: a symbolic link, and on Windows
## a junction too, whether or not what it leads to is there. The reader, the pack, the writer and the
## remove ask it of every name inside a world they would open, never of the path the caller gave, which may be a link or
## lie under one. In an exported game's pack nothing is a link.
static func _links_in(dir: String, names: Array) -> Dictionary:
	var out := {}
	var d := DirAccess.open(dir + "/")
	if d == null:
		return out
	for name: String in names:
		if d.is_link(name) and (OS.get_name() != "Windows" or _leads_away(d, name)):
			out[name] = true
	return out

## On Windows [method DirAccess.is_link] answers true for every name with the attribute a link carries, whatever its tag
## (measured on an app alias, 4.7.2 and 4.8), and OneDrive's files carry it too, with a tag of their own: Windows hides it
## from Godot by default, and shows it when the process asks (measured on cloud placeholders, 4.7.2). So a name with the
## attribute is a link when it leads to another path than its own. Not told apart: a folder that leads to a volume with no
## drive letter, for which read_link has no path to answer and gives the folder's own.
static func _leads_away(d: DirAccess, name: String) -> bool:
	var here := _plain_path(d.read_link(".")).trim_suffix("/") + "/" + name
	if not _is_one_path(d.read_link(here), here):
		return true
	# read_link answers a name it cannot open with the name's own path: an app alias, and a link whose target is gone.
	if DirAccess.dir_exists_absolute(here):
		return DirAccess.open(here) == null
	return FileAccess.open(here, FileAccess.READ) == null and FileAccess.get_open_error() == ERR_FILE_NOT_FOUND

## Compared case-blind, as the disk finds a name: read_link answers the spelling the disk holds.
static func _is_one_path(a: String, b: String) -> bool:
	return _plain_path(a).nocasecmp_to(_plain_path(b)) == 0

## A path as [method DirAccess.read_link] answers it on Windows, in Godot's spelling: some come with the system's own
## prefix and backslashes, and a network folder's with [code]UNC/[/code] for its two slashes.
static func _plain_path(path: String) -> String:
	path = path.replace("\\", "/").trim_prefix("//?/")
	return "//" + path.substr(4) if path.begins_with("UNC/") else path

## The first link writing [param rels] (paths inside the world) into the folder [param path] would go through, by its
## path inside the world, or [code]""[/code]: a file's own name or a folder above it.
static func _link_on_the_way(path: String, rels: Array) -> String:
	var asked := {}   # each folder's path inside the world -> the names in it a write opens or makes
	for rel: String in rels:
		var dir := ""
		for seg in rel.split("/"):
			if not asked.has(dir):
				asked[dir] = {}
			asked[dir][seg] = true
			dir = seg if dir == "" else dir + "/" + seg
	var dirs := asked.keys()
	dirs.sort()                                # a folder before what lies in it, so nothing is asked through a link
	for dir: String in dirs:
		var links := _links_in(path if dir == "" else path + "/" + dir, asked[dir].keys()).keys()
		if not links.is_empty():
			links.sort()
			return links[0] if dir == "" else dir + "/" + links[0]
	return ""

## The names Godot's own file access on Windows will not open, for reading or for writing (Godot 4.7,
## [code]FileAccessWindows::is_path_invalid[/code]): a file whose stem before its first dot, lowercased, is one of these.
## Wider than the standard's twenty-two device names: com0, lpt0 and the superscript digits are allowed in a world
## and written by other engines, and Godot on Windows cannot create them.
const ENGINE_REFUSED_ON_WINDOWS := ["con", "prn", "aux", "nul",
	"com0", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "com¹", "com²", "com³",
	"lpt0", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9", "lpt¹", "lpt²", "lpt³"]

## Why Godot on Windows could not open the file [param rel] (a path inside the world), to read or to write, by the
## engine's own rule, or [code]""[/code]: its name ends in a dot or a space, or its stem is one of
## [constant ENGINE_REFUSED_ON_WINDOWS]. Only the file's own name is read, as the engine reads it. On Windows,
## [method write_folder] asks it of every file before the first write, and [method read_folder] of every element file,
## naming the cause in [member errors].
static func engine_name_fault(rel: String) -> String:
	var file := rel.get_file()
	var lower := file.to_lower()
	if lower.ends_with(".") or lower.ends_with(" "):
		return ("Godot on Windows cannot open the file \"%s\": the engine refuses a file name that ends in a dot or a "
			+ "space") % file
	var dot := lower.find(".")
	if ENGINE_REFUSED_ON_WINDOWS.has(lower if dot == -1 else lower.substr(0, dot)):
		return ("Godot on Windows cannot open the file \"%s\": the engine keeps its name for a device "
			+ "(con, prn, aux, nul, com0 to com9, lpt0 to lpt9, and com and lpt with ¹, ² or ³)") % file
	return ""

## Why writing [param rels] (paths inside the world) into the folder [param path] would put a file into a type folder
## that is held in another spelling, by the folder's own listing or by another of [param rels], or [code]""[/code]. Type
## folders are the second level under elements/ and spatial/, compared by OW-18's fold ([method OWUnicode.fold]); the
## reason names both spellings. A folder holding both spellings already (only a disk that keeps case can) is written as
## each is spelled.
static func type_folder_fault(path: String, rels: Array) -> String:
	for top in ELEMENT_FOLDERS:
		var held := {}                          # each type folder's spelling, by its fold
		var base: String = path + "/" + top
		if DirAccess.dir_exists_absolute(base):
			for d in DirAccess.get_directories_at(base):
				held[d] = true
		var written := {}
		for rel: String in rels:
			var segs := rel.split("/")
			if segs.size() >= 3 and segs[0] == top:
				written[segs[1]] = true
		for name: String in written:
			for other: String in held.keys() + written.keys():
				if other != name and OWUnicode.fold(other) == OWUnicode.fold(name) and not (held.has(name) and held.has(other)):
					var pair := [name, other]
					pair.sort()
					return ("%s/%s/ and %s/%s/ are one folder on a disk that ignores case, and a type folder is read as written "
						+ "(folder spec section 4.8), so a file written into %s/%s/ would be read by no one; rename the "
						+ "folder") % [top, pair[0], top, pair[1], top, name]
	return ""

func _set_world_json(bytes: PackedByteArray) -> void:
	world_bytes = bytes
	var data = OWJson.parse_bytes(bytes)
	if OWJson.holds_out_of_range(data):
		errors.append("world.json: " + OWJson.OUT_OF_RANGE_WHY)   # no world: no id served, nothing written over it
		data = {}
	elif not (data is Dictionary):
		errors.append("world.json: not a JSON object")
		data = {}
	info = OWWorldInfo.new(data)
	info.source_path = "world.json"
	info.source_bytes = bytes

## Why the folder format does not read [param name] in the folder [param type] under [param top] (elements or spatial)
## as an element file, or "" when it does. Each name is read as written (the folder format): the type folder's name is
## one of the 22 type words in lower case, so [code]Character[/code] or [code]vessel[/code] is no type folder; under
## spatial/ it is one of the four it held ([constant SPATIAL_TYPES]), so [code]spatial/character/[/code] holds no
## Character and [code]spatial/Pin/[/code] no Pin (ruled 2026-11-25); and the extension is [code].json[/code] in lower
## case, so [code]X.JSON[/code] is no element file. Only a name ending in [code].json[/code] in some spelling is asked;
## any other file in a type folder is no element file and is passed over without a line.
static func _name_refusal(top: String, type: String, name: String) -> String:
	if top == "spatial" and not SPATIAL_TYPES.has(type):
		return "not read: spatial/%s is no type folder (under spatial/ a type folder is map, pin, zone, marker, in lower case)" % type
	if not OWTypes.SCRIPTS.has(type):
		return "not read: %s is no type folder (a type folder is named by one of the 22 type words, in lower case)" % type
	if not name.ends_with(".json"):
		return "not read: an element file's extension is .json in lower case, as written"
	return ""

## One file directly in a folder under elements/ or spatial/, its name ending in .json in some spelling: read as an
## element, or skipped with its reason and kept as bytes.
func _add_file(rel: String, type: String, name: String, bytes: PackedByteArray, json: JSON) -> void:
	var why := _name_refusal(rel.get_slice("/", 0), type, name)
	if why != "":
		errors.append("%s: %s" % [rel, why])
		other_files[rel] = bytes
		return
	_add_parsed(rel, type, bytes, json)

## The type an element file's [param body] declares, else [param folder_type], the type folder it sits in. A declared
## type is a String exactly equal to one of the 22 type slugs (folder spec section 4.1, ruled 2026-11-22): anything else
## in [code]type[/code] (another case such as [code]"Location"[/code], a space around it, an unknown word, a number,
## [code]true[/code], a list, an object, [code]null[/code]) declares nothing, so the folder's type is served. The body
## keeps what it says either way. The element is made in the type's own class ([method OWTypes.make]).
static func declared_type(body: Dictionary, folder_type: String) -> String:
	var declared = body.get("type")
	return declared if declared is String and OWTypes.SCRIPTS.has(declared) else folder_type

func _add_parsed(rel: String, type: String, bytes: PackedByteArray, json: JSON) -> void:
	var text := bytes.get_string_from_utf8()   # a byte order mark is read past (measured)
	if OWJson.opens_past(text):   # OW-25: counted in the text before any parse, skipped by its name
		errors.append("%s: %s" % [rel, OWJson.TOO_DEEP_WHY])
		other_files[rel] = bytes
		return
	if json.parse(text) != OK:
		errors.append("%s: not JSON (%s, line %d)" % [rel, json.get_error_message(), json.get_error_line()])
		other_files[rel] = bytes
		return
	if not (json.data is Dictionary):
		errors.append("%s: not a JSON object" % rel)
		other_files[rel] = bytes
		return
	if OWJson.holds_out_of_range(json.data):
		errors.append("%s: %s" % [rel, OWJson.OUT_OF_RANGE_WHY])
		other_files[rel] = bytes
		return
	var e := _add_body(rel, type, json.data)
	e.source_path = rel
	e.source_bytes = bytes

## One body read as an element: made in its declared type's class, else [param type]'s, held in the order read. Of two
## with one id, the first is the one [method get_element] serves; the second's line in [member errors] names both
## ([param where] is each one's place: a file's path, or a place inside an export).
func _add_body(where: String, type: String, body: Dictionary) -> OWElement:
	var e := OWTypes.make(declared_type(body, type), body)
	elements.append(e)
	var id := e.id
	if id != "":
		if _by_id.has(id):
			errors.append("%s: id %s is also %s" % [where, id, _where.get(id, _by_id[id].source_path)])
		else:
			_by_id[id] = e
			_where[id] = where
	return e

## The world's id (world.json's [code]id[/code]).
func get_id() -> String:
	return info.id

## The element with this id, or [code]null[/code].
func get_element(id: String) -> OWElement:
	return _by_id.get(id)

## Every element of one type ([code]"pin"[/code]), in the order read.
func of_type(type: String) -> Array[OWElement]:
	var out: Array[OWElement] = []
	for e in elements:
		if e.get_type() == type:
			out.append(e)
	return out

## Add a new element; it is written at [code]elements/<type>/<slug>--<id tail>.json[/code] (the folder format's name,
## §3.2: the slug is [method OWUnicode.file_slug] of its name; a name with no slug gives [code]<full id>.json[/code]), or
## with its full id in place of the tail when that path is held by a file of this world or by another new element (see
## [method to_files]). An element the world read keeps the file it was read from.
##
## An id the world already holds in the same type is one element, and its last body is the one kept (folder spec §4):
## [param e] takes the held element's place in [member elements], moved to the end, and [method get_element] serves it.
## So a world handed one id twice writes one file for it, from the last body, and its names are made among the bodies
## left: a body dropped takes no name. When the element held was read from a file, [param e] keeps that file, as an
## edit of the element would.
func add_element(e: OWElement) -> void:
	e.edited = true
	if e.id != "":
		var held: OWElement = _by_id.get(e.id)
		if held != null and held.get_type() == e.get_type():
			if held != e and held.source_path != "":
				e.source_path = held.source_path
				e.source_bytes = held.source_bytes
			elements.erase(held)   # a scan only when the id is held
		_by_id[e.id] = e
	elements.append(e)

## Take the element with this id out of the world held in memory, under every type that holds it: [method get_element]
## and [method of_type] serve it no more, and [method to_files], [method write_folder] and [method pack] write it no
## more. True when one was taken out; false for an id the world does not hold, and for [code]""[/code]. Its file on disk
## stays: [method write_folder] adds and writes, never removes, so a world kept in a folder deletes the file too, with
## [method delete_element].
## [codeblock]
## world.remove_element(wolf_id)                        # the wolf that died, out of the world in memory
## OWWorld.delete_element(world.root, wolf_id)          # and out of the folder it was read from
## [/codeblock]
func remove_element(id: String) -> bool:
	if id == "":
		return false
	var left: Array[OWElement] = []
	for e in elements:
		if e.id != id:
			left.append(e)
	if left.size() == elements.size():
		return false
	elements = left
	_by_id.erase(id)
	_where.erase(id)
	return true

## Remove the element with this id from the world folder at [param path] on disk, wherever in it the element sits: every
## file holding [param id] as its body's [code]id[/code], compared as written, is removed. Every type folder is
## searched, because an element's type may have changed since it was written, and a delete that looked only where it
## expects the file would leave one behind that the reader serves as a live element. Only what [method read_folder]
## serves from is searched, so nothing else is ever removed: a type folder named by one of the 22 type words in lower
## case under [code]elements/[/code], one of map, pin, zone and marker under [code]spatial/[/code], and a file in it
## whose name ends in [code].json[/code] in lower case and does not start with a dot. The file name is not consulted
## for identity. world.json, [code]media/[/code] and every other file stay. No link inside the folder is followed, as
## [method read_folder] follows none, so no file outside the world is looked at or removed.
## [br][br]
## [constant OK] when a file was removed; [constant ERR_DOES_NOT_EXIST] when no file holds the id (a second delete of
## the same element), or there is no folder; [constant ERR_INVALID_PARAMETER] for an empty [param path] or
## [param id]; [constant ERR_INVALID_DATA], and nothing removed, when the folder holds world.json, elements/ or spatial/
## in another case and not as written (the error printed names both spellings, [method fixed_name_fault]); a
## file system error when a file could not be removed. The world in memory is [method remove_element]'s. Mirrors the
## Unity SDK's [code]OWFolderWriter.DeleteElement[/code].
static func delete_element(path: String, id: String) -> Error:
	if path == "" or id == "":
		return ERR_INVALID_PARAMETER
	path = path.replace("\\", "/").trim_suffix("/")
	var why := folder_fault(path)
	if why != "":
		push_error("OnlyWorlds: nothing removed from the world folder %s, %s" % [path, why])
		return ERR_INVALID_DATA
	var held := PackedStringArray()
	var json := JSON.new()
	var links := _links_in(path, ELEMENT_FOLDERS)
	for top in ELEMENT_FOLDERS:
		var base: String = path + "/" + top
		if links.has(top) or not DirAccess.dir_exists_absolute(base):
			continue
		var types := Array(DirAccess.get_directories_at(base))
		var linked := _links_in(base, types)
		for type in types:
			if type.begins_with(".") or linked.has(type) or _name_refusal(top, type, "x.json") != "":
				continue
			var names := Array(DirAccess.get_files_at(base + "/" + type)).filter(
				func(n): return not n.begins_with(".") and n.ends_with(".json"))
			var linked_files := _links_in(base + "/" + type, names)
			for name in names:
				if linked_files.has(name):
					continue
				var rel: String = top + "/" + type + "/" + name
				if OS.get_name() == "Windows" and engine_name_fault(rel) != "":
					continue   # a file Godot cannot open is one the reader never served
				var text := FileAccess.get_file_as_bytes(path + "/" + rel).get_string_from_utf8()
				if OWJson.opens_past(text) or json.parse(text) != OK or not (json.data is Dictionary):
					continue
				var held_id = json.data.get("id")
				if held_id is String and held_id == id:
					held.append(rel)
	if held.is_empty():
		return ERR_DOES_NOT_EXIST
	for rel in held:
		var err := DirAccess.remove_absolute(path + "/" + rel)
		if err != OK:
			return err
	return OK

## Why [method write_folder] and [method pack] would refuse to write this world, or [code]""[/code] when they would
## not: a world.json to be written whose id is no non-empty String, or a new or edited element with no id (a non-empty
## String). A writer mints no id (folder spec §4.1; §3.4, format 0.3.22: a draft world conforms as any other, its id
## the tool's own until a host gives one), so the caller sets it. A file read with no id and not edited is not an
## element; it is carried back as read.
##
## Also an edited element (or world.json) whose file is not UTF-8: it was read leniently, a replacement character
## (U+FFFD) where its bytes could not be read, and written in the spec's form that character would stand in place of
## the person's bytes. Left unedited, such a file is written as its bytes, at every door.
##
## Also a new element whose type is not one of the 22 type slugs as written ([code]"Character"[/code], an unknown word,
## [code]""[/code] for a plain [OWElement], a path such as [code]"../x"[/code]): its file would go to a folder no reader
## reads, or outside elements/.
##
## Also two elements of one type whose file names are one once case is folded (NFC, then simple case folding, the
## archive's own fold): two ids that are one once folded ([code]Ab1[/code] and [code]ab1[/code]) take names that fold
## alike whatever the collision rule picks, and on a disk that folds case one would be written over the other. The
## refusal names the type, both ids and their file names, in the TypeScript and Python packages' words
## ([method collision_fault]).
##
## Also a new element whose id cannot be one file name inside its type folder ([method _id_refusal]: holding
## [code]/[/code] or [code]\\[/code], a colon or a control character U+0000 to U+001F, or [code].[/code] or
## [code]..[/code]; or one whose [code]<id>.json[/code] the archive's name check refuses, such as U+007F, another
## character Windows refuses or a device name; in the TypeScript and Python packages' words), whatever its name. An
## empty id is the no-id refusal.
##
## Also one id held under two or more types when one of its elements is new or edited ([method _two_types_fault]): no
## file is written for that id under any type, and the id is named (folder spec section 4). Within one type an id is
## one element ([method add_element]).
func write_refusal(only_edited := false) -> String:
	if info.edited or not only_edited:
		var id = info.get_value("id")
		if not (id is String and OWUnicode.strip_ws(id) != ""):
			return "world.json has no id (a non-empty String), and a writer mints none: set info.id first"
	if info.edited and _read_not_utf8(info):
		return _not_utf8_refusal(info)
	for e in elements:
		if only_edited and not e.edited:
			continue
		var eid = e.get_value("id")
		if (e.edited or e.source_path == "") and not (eid is String and eid != ""):
			return "a new or edited %s has no id (a non-empty String), and a writer mints none: set its id first" % e.get_type()
		if e.edited and _read_not_utf8(e):
			return _not_utf8_refusal(e)
		if e.source_path == "":
			var why := _type_refusal(e)
			if why == "":
				why = _id_refusal(e)
			if why != "":
				return why
	var two := _two_types_fault()
	if two != "":
		return two
	var blockers := {}
	var fresh := _new_paths(blockers)
	for e in fresh:
		if fresh[e] == "" and blockers.has(e):
			return collision_fault(e.get_type(), blockers[e][1], blockers[e][0], e.id, _name_of(e, true))
		if fresh[e] == "":
			var short := _name_of(e, false)
			var full := _name_of(e, true)
			if short == full:
				return "a new %s's file name (%s) is held by a file of this world, and a writer never writes over one: rename it" \
					% [e.get_type(), short]
			return "a new %s's two file names (%s, %s) are both held by files of this world, and a writer never writes over one: rename it" \
				% [e.get_type(), short, full]
	return ""

## The refusal for one element id held under two or more types, or [code]""[/code] when there is none: an id given
## under two types is two elements, and a writer cannot pick one, so it writes the id under none of them and names it
## (folder spec section 4). Every element with an id counts, a read one too (its file is in the folder); an id all of whose
## elements were read and left unedited is the reader's report, not this refusal, so a folder written back as read is
## written as before. Of several such ids the lowest in code point order is named, with its types in code point order,
## in the words of [OWFolderExport]'s refusal: [code]Element id dup1 was given under both character and location;
## nothing was written.[/code] (three or more: [code]under character, location and pin[/code]).
func _two_types_fault() -> String:
	var types := {}     # id -> [type, ...]
	var fresh := {}     # id -> true when a new or edited element holds it
	for e in elements:
		var id := e.id
		if id == "":
			continue
		var type := String(e.get_type())
		if not types.has(id):
			types[id] = []
		if not types[id].has(type):
			types[id].append(type)
		if e.edited or e.source_path == "":
			fresh[id] = true
	var named := ""
	for id: String in types:
		if types[id].size() > 1 and fresh.has(id) and (named == "" or id < named):   # String order is code point order
			named = id
	if named == "":
		return ""
	var under: Array = types[named].duplicate()
	under.sort()
	var words: String = ", ".join(PackedStringArray(under.slice(0, -1))) + " and " + String(under[-1])
	if under.size() == 2:
		words = "both " + words
	return "Element id %s was given under %s; nothing was written." % [named, words]

## Why a new element cannot be written by its type, or [code]""[/code]. Its file goes in [code]elements/<type>/[/code], and
## a reader reads a type folder only when it is one of the 22 type slugs as written (folder spec section 4.8), so any
## other type (another case, an unknown word, [code]""[/code] or a path such as [code]"../x"[/code], which would put the
## file outside elements/) is refused, as the TypeScript SDK's and the Python package's writers refuse an unknown type.
static func _type_refusal(e: OWElementCore) -> String:
	var type := String(e.get_type())
	if OWTypes.SCRIPTS.has(type):
		return ""
	if type == "":
		return "a new element (%s) has no type, and a writer has no type folder to put it in: make it with OWTypes.make" \
			% e.get_value("id")
	return ("a new element (%s) has the type '%s', which is not one of the 22 type slugs as the standard spells them "
		+ "(%s): a reader reads no other type folder, so nothing is written") \
		% [e.get_value("id"), type, ", ".join(OWTypes.slugs())]

## The refusal for two elements of one type whose file names are one once folded (NFC, then simple case folding,
## [method OWUnicode.fold], the archive's own fold), in the TypeScript SDK's and the Python package's words (their
## shared cases, [code]case-collide.cases.json[/code]): the type, both ids in code point order and their file names,
## each as JSON text, as in [code]character element ids "Ab1" and "ab1" give the file names "Ab1.json" and "ab1.json",
## which are one name once folded (NFC, then simple case folding), so a case-insensitive disk (NTFS, APFS) may keep one
## file for both.[/code] The two pairs may come in either order; each rel may be a path inside the world or a file name,
## and only its file name is named.
static func collision_fault(type: String, first_id: String, first_rel: String, second_id: String, second_rel: String) -> String:
	var a := [first_id, first_rel.get_file()]
	var b := [second_id, second_rel.get_file()]
	if second_id < first_id:   # code point order
		var swap := a
		a = b
		b = swap
	return ("%s element ids %s and %s give the file names %s and %s, which are one name once folded (NFC, then simple "
		+ "case folding), so a case-insensitive disk (NTFS, APFS) may keep one file for both.") \
		% [type, OWJson.quote(a[0]), OWJson.quote(b[0]), OWJson.quote(a[1]), OWJson.quote(b[1])]

## Why a new element's id cannot name its file, or [code]""[/code] (folder spec section 3.2, and the dist's
## [code]fixtures/folder-writer/unsafe-ids.cases.json[/code]): the id is checked as [code]<id>.json[/code], whatever the
## element's name, so whether an element is written never hangs on its name or its neighbours. In the TypeScript SDK's
## order and words: empty, a [code]/[/code] or [code]\\[/code], a colon, a control character U+0000 to U+001F,
## [code].[/code] or [code]..[/code], as in [code]character element id "a/b" cannot be a file name: it holds a path
## separator, / or \\.[/code] Then whatever the archive's name check refuses for the one segment
## [code]<id>.json[/code] ([method OWWorldArchive.segment_fault], section 4.7's OW-22), so a folder that writes always
## packs: U+007F to U+009F, another character Windows refuses, a device name, as in [code]character element id "con"
## cannot be a file name: as "con.json" it is a Windows device name.[/code] A named file holds no character the id does
## not, ends in [code].json[/code] and has a stem holding [code]--[/code], so it passes whenever [code]<id>.json[/code]
## does. Then each of the element's two names must lie in its type folder (the second guard).
static func _id_refusal(e: OWElement) -> String:
	var id := e.id
	var type := String(e.get_type())
	var why := ""
	if id == "":
		why = "it is empty"
	elif id.contains("/") or id.contains("\\"):
		why = "it holds a path separator, / or \\"
	elif id.contains(":"):
		why = "it holds a colon"
	elif _holds_c0(id):
		why = "it holds a control character"
	elif id == "." or id == "..":
		why = "it is . or .."
	else:
		var fault := OWWorldArchive.segment_fault(id + ".json")
		if fault != "":
			why = "as %s it %s" % [OWJson.quote(id + ".json"), fault]
		else:
			var folder := "elements/%s/" % type
			for rel: String in [_name_of(e, false), _name_of(e, true)]:
				if rel.simplify_path() != rel or rel.get_base_dir() + "/" != folder:   # the second guard
					return "%s element id %s gives the file name %s, which does not lie inside its type folder." \
						% [type, OWJson.quote(id), OWJson.quote(rel.trim_prefix(folder))]
	if why == "":
		return ""
	return "%s element id %s cannot be a file name: %s." % [type, OWJson.quote(id), why]

## True when [param s] holds a control character from U+0000 to U+001F (a Godot String turns U+0000 itself into
## U+FFFD, so from U+0001 in practice).
static func _holds_c0(s: String) -> bool:
	for i in s.length():
		if s.unicode_at(i) < 0x20:
			return true
	return false

## True when [param e] was read from a file whose bytes are not well-formed UTF-8.
static func _read_not_utf8(e: OWElementCore) -> bool:
	return e.source_path != "" and not OWUnicode.is_utf8(e.source_bytes)

static func _not_utf8_refusal(e: OWElementCore) -> String:
	return ("%s is not UTF-8, so it was read with a replacement character where its bytes could not be read, and "
		+ "written edited that character would replace them: save the file as UTF-8 first, or leave it unedited") % e.source_path

## An element file's bytes: as read when unedited, else in the spec's section 5 form. These bytes are not checked:
## [method write_refusal] says whether they should be written, as [method write_folder] and [method pack] ask it.
static func element_bytes(e: OWElementCore) -> PackedByteArray:
	if not e.edited and e.source_path != "":
		return e.source_bytes
	return OWJson.to_bytes(e.to_dict())

## Every file of the world by its path inside it: world.json, each element, and [member other_files].
## [param only_edited] gives just the files an edit changed. A read element keeps the path it was read from; a new one
## takes its short name, or its full id in place of the tail when a file of this world (one it could not read among
## them) or another new element holds that path, compared after NFC and simple case folding (the archive's own fold,
## so [code]Ab1.json[/code] holds [code]ab1.json[/code]), so no file is written over by another. A new element left with no
## path is left out of the map: one whose two names are both held, and one whose type is not one of the 22 (it has no
## folder a reader reads, and a path from it could leave elements/). [method write_refusal] names either. A file of
## [member other_files] with a path segment the operating system writes (__MACOSX, .DS_Store, Thumbs.db) is never one of
## the world's (folder spec OW-4), so it is left out, and [method write_folder] and [method pack] never write it.
func to_files(only_edited := false) -> Dictionary:
	var out := {}
	if not only_edited:
		for rel: String in other_files:
			if not OWWorldArchive._is_junk(rel):
				out[rel] = other_files[rel]
	if info.edited or not only_edited:
		out["world.json"] = element_bytes(info)
	var fresh := _new_paths()
	for e in elements:
		if only_edited and not e.edited:
			continue
		var rel: String = e.source_path if e.source_path != "" else fresh[e]
		if rel != "":                    # "" only when write_refusal refuses the world
			out[rel] = element_bytes(e)
	return out

## Write the world as a folder at [param path]: world.json and every element file (and, for a world read from an
## archive, its other files). [param only_edited] writes just the edited files (writing back into the folder read).
## [constant ERR_INVALID_DATA], and nothing written, when [method write_refusal] says why it would not, and when the
## folder holds world.json, elements/ or spatial/ in another case and not as written: on a disk that folds case the
## files would land inside [code]Elements/[/code], where no reader reads them (the error printed says so,
## [method fixed_name_fault]). So too when a file would go into a type folder that the folder, or this write itself,
## holds in another spelling ([code]elements/character/[/code] beside [code]elements/Character/[/code]): on such a disk
## the two are one folder, and a type folder is read as written, so the file would be read by no one (the error printed
## names both folders, [method type_folder_fault]). And when any file's resolved path would not lie inside the folder,
## whatever made its name (the error printed names it). And when a file to be written, or a folder above it inside
## [param path], is a link (the error printed names the link): what it leads to is no part of the world. On Windows,
## too, when Godot itself could not make one of the files ([method engine_name_fault]: an element id such as
## [code]com0[/code] is allowed in a world, and the engine keeps the name for a device), so a refusal never leaves a
## half-written folder.
func write_folder(path: String, only_edited := false) -> Error:
	if write_refusal(only_edited) != "":
		return ERR_INVALID_DATA
	path = path.replace("\\", "/").trim_suffix("/")
	var why := folder_fault(path)
	if why != "":
		push_error("OnlyWorlds: nothing written to the world folder %s, %s" % [path, why])
		return ERR_INVALID_DATA
	var files := to_files(only_edited)
	var link := _link_on_the_way(path, files.keys())
	if link != "":
		push_error("OnlyWorlds: nothing written to the world folder %s: '%s' is a link, and a world is written through no link"
			% [path, link])
		return ERR_INVALID_DATA
	why = type_folder_fault(path, files.keys())
	if why != "":
		push_error("OnlyWorlds: nothing written to the world folder %s: %s" % [path, why])
		return ERR_INVALID_DATA
	# The second guard, whatever made a name: every file's resolved path lies inside the folder written.
	var inside := path.simplify_path() + "/"
	for rel: String in files:
		if not (path + "/" + rel).simplify_path().begins_with(inside):
			push_error("OnlyWorlds: nothing written to the world folder %s: the file %s would not lie inside it"
				% [path, OWJson.quote(rel)])
			return ERR_INVALID_DATA
	# The engine's own refusals, before the first write: Godot on Windows cannot open some names the standard allows,
	# and a refusal met halfway would leave a half-written folder.
	if OS.get_name() == "Windows":
		for rel: String in files:
			why = engine_name_fault(rel)
			if why != "":
				push_error("OnlyWorlds: nothing written to the world folder %s: %s" % [path, why])
				return ERR_INVALID_DATA
	for rel: String in files:
		var full := path + "/" + rel
		var err := DirAccess.make_dir_recursive_absolute(full.get_base_dir())
		if err != OK:
			return err
		var f := FileAccess.open(full, FileAccess.WRITE)
		if f == null:
			return FileAccess.get_open_error()
		f.store_buffer(files[rel])
		f.close()
	return OK

## Pack the world as an [code].owworld[/code]'s bytes, its top folder [param top]. The author fields are left out
## of every file under elements/ and spatial/ that is one JSON object ([method OWWorldArchive.strip_author_fields],
## counted in [member OWWorldArchive.Packed.author_fields_left_out]) unless [param include_author_fields]. world.json goes
## in without its [code]api[/code] block, which the world held keeps ([method OWWorldArchive.pack] has a keep_api for a
## private copy of a folder; this has none). Not ok,
## its message [method write_refusal]'s, when the world would not be written, and when an entry name would be one its
## reader refuses ([method OWWorldArchive.entry_names_fault], as [method OWWorldArchive.pack_folder] holds them).
## A copy by default: world.json, elements/, spatial/, media/ and records/, and a tool's own dot-folder
## ([code].atlas/[/code]). Any other file the world was opened with, an [code].env[/code] beside it, is left out and named
## in [member OWWorldArchive.Packed.outside_left_out]; [method write_folder] still writes it. With [param include_hidden] false a share, a file to hand to someone else
## ([method OWWorldArchive.leave_out_for_share]): what it leaves out is named in [member OWWorldArchive.Packed.hidden_left_out]
## and its three neighbours.
## A copy and a share both go without the records whose producer marked them private in records/RECORDS.json, as
## [method OWWorldArchive.pack] does, unless [param include_private]; the world held keeps them. Until asked for them, a
## manifest that cannot be read refuses the pack, and so does one whose name is RECORDS.json in another case
## ([code]records.json[/code]), the message naming [code]name_case[/code] and the file: nothing says which are private.
func pack(top: String, include_author_fields := false, include_hidden := true, include_private := false) -> OWWorldArchive.Packed:
	var why := write_refusal()
	if why != "":
		var refused := OWWorldArchive.Packed.new()
		refused.message = why
		return refused
	var files := to_files()
	# A path that leads out of the world refuses the pack, as in writeWorldFile, before any file is left out.
	for rel: String in files:
		var fault := OWWorldArchive.path_fault(rel)
		if fault != "":
			var refused := OWWorldArchive.Packed.new()
			refused.message = "the world's files are refused, unsafe_path: entry %s %s; nothing was written" % [
				(rel if top == "" else top + "/" + rel).c_escape(), fault]
			return refused
	why = OWWorldArchive._strip_api(files)
	if why == "" and not include_private:
		why = OWWorldArchive._leave_out_private(files)
	if why != "":
		var refused := OWWorldArchive.Packed.new()
		refused.message = why + "; nothing was written"
		return refused
	var left_out := OWWorldArchive._leave_out_of_copy(files) if include_hidden else OWWorldArchive.leave_out_for_share(files)
	# Section 4.7: a writer never emits a file its reader refuses for a name, so the names go through the reader's own
	# checks first, as OWWorldArchive.pack_folder holds them, and nothing is packed on a fault.
	var entry_names := PackedStringArray([OWWorldArchive.MARKER])
	for rel: String in files:
		entry_names.append(rel if top == "" else top + "/" + rel)
	var unwritable := OWWorldArchive.entry_names_fault(entry_names)
	if not unwritable.is_empty():
		var refused := OWWorldArchive.Packed.new()
		refused.message = "the world's files are refused, %s: %s; nothing was written" % [unwritable["reason"],
			unwritable["message"]]
		return refused
	var left := PackedStringArray() if include_author_fields else OWWorldArchive.strip_author_fields(files)
	var packed := OWWorldArchive.pack_files(files, top)
	packed.author_fields_left_out = left
	OWWorldArchive._say_left_out(packed, left_out)
	return packed

## Where each new element (no [member OWElementCore.source_path]) is written: its short name
## ([code]<slug>--<id tail>.json[/code], [method _name_of]), or, when that path is already held, its full id in place of
## the tail (a name with no slug has one name only, [code]<full id>.json[/code]). A path
## is held by a file the world read (an element's own, or one it could not read, kept in [member other_files]: a writer
## never writes over a file it could not read) and by a new element ahead of it. New elements go id-ascending by code
## point, so of two whose short names meet the lower id keeps the short form (folder spec §3.2, the writer collision
## rule). Paths are compared case-blind, as a case-blind disk would meet them. [code]""[/code] for an element whose
## two names are both held.
func _new_paths(blockers := {}) -> Dictionary:
	var held := {}                         # by the archive's fold (OW-18: NFC, then simple case folding): [rel, id or ""]
	for rel: String in other_files:
		held[OWUnicode.fold(rel)] = [rel, ""]
	var fresh: Array[OWElement] = []
	for e in elements:
		if e.source_path != "":
			held[OWUnicode.fold(e.source_path)] = [e.source_path, e.id]
		else:
			fresh.append(e)
	fresh.sort_custom(func(a: OWElement, b: OWElement) -> bool: return a.id < b.id)   # String order is code point order
	var out := {}
	for e in fresh:
		var pick := ""
		if _type_refusal(e) != "" or _id_refusal(e) != "":   # no file a reader reads: no path, no name taken from a sibling
			out[e] = pick
			continue
		var full := _name_of(e, true)
		for rel in [_name_of(e, false), full]:
			if not held.has(OWUnicode.fold(rel)):
				pick = rel
				break
		out[e] = pick
		if pick != "":
			held[OWUnicode.fold(pick)] = [pick, e.id]
		elif held[OWUnicode.fold(full)][1] != "":
			blockers[e] = held[OWUnicode.fold(full)]   # another element's file: two ids that are one once folded
	return out

## A new element's path by the folder format's RECOMMENDED profile (§3.2): [code]<slug>--<id tail>.json[/code], or
## with the full id in place of the tail when [param full_id]; [code]<full id>.json[/code] when the name gives no slug
## ([method OWUnicode.file_slug]). The same names as the TypeScript and Python packages' folder writers.
static func _name_of(e: OWElement, full_id: bool) -> String:
	var slug := OWUnicode.file_slug(e.name)
	if slug == "":
		return "elements/%s/%s.json" % [e.get_type(), e.id]
	return "elements/%s/%s--%s.json" % [e.get_type(), slug, e.id if full_id else _id_tail(e.id)]

## The id's last eight characters; when those would hold "--" or start with "-" (an id made by hand, never a uuid),
## the last eight of the id without its hyphens, so the separator stays readable.
static func _id_tail(id: String) -> String:
	if id.length() <= 8:
		return id
	var raw := id.right(8)
	if not raw.contains("--") and not raw.begins_with("-"):
		return raw
	return id.replace("-", "").right(8)
