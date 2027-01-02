extends RefCounted
## The map demo's root Map (demo/world_map.gd, root_map_of): a Map with no parent_map that is not a layout
## map. The map space profile's rule 8 marks a layout map by x_layout alone, a Dictionary whose method is a non-empty
## String; its Pins are placed by a method, so drawing them as the world's ground shows an arrangement as geography.
## Each case below names a layout map so it sorts first by name, the demo's last tie-break, or carries the world's
## image, its first: before the skip, each picked the layout. Then which picture the demo draws under that Map's Pins.

const DEMO := preload("res://demo/world_map.gd")

static func _world(image_url: String, maps: Array) -> OWWorld:
	var w := OWWorld.new()
	w.info = OWWorldInfo.new({"id": "w", "name": "w", "image_url": image_url})
	for m in maps:
		w.add_element(OWTypes.make("map", m))
	return w

static func _map(id: String, name: String, x_layout: Variant = null, has_layout := false, image_url := "") -> Dictionary:
	var m := {"id": id, "name": name, "parent_map": null, "image_url": image_url}
	if has_layout:
		m["x_layout"] = x_layout
	return m

static func _picked(w: OWWorld) -> String:
	var m: OWMap = DEMO.root_map_of(w)
	return m.id if m != null else "<null>"

func test_a_layout_map_first_by_name_is_not_the_root(t) -> void:
	var w := _world("", [_map("ground", "Sikelia"), _map("layout", "A layout", {"method": "hand"}, true)])
	t.eq(_picked(w), "ground", "a parentless layout map sorting first by name")
	t.done()

func test_a_layout_map_with_the_worlds_image_is_not_the_root(t) -> void:
	var img := "https://example.org/island.webp"
	var w := _world(img, [_map("ground", "A ground"), _map("layout", "Sikelia: layout", {"method": "grid"}, true, img)])
	t.eq(_picked(w), "ground", "a parentless layout map carrying the world's image")
	t.done()

func test_a_world_whose_only_map_is_a_layout_map_has_no_root(t) -> void:
	var w := _world("", [_map("layout", "A layout", {"method": "hand"}, true)])
	t.eq(_picked(w), "<null>", "a layout map is no ground, so there is no root Map")
	t.done()

func test_an_x_layout_that_is_no_mark_stays_a_candidate(t) -> void:
	var not_marks := [
		["no method", {}],
		["an empty method", {"method": ""}],
		["a null method", {"method": null}],
		["a number method", {"method": 3}],
		["a string", "hand"],
		["an array", ["hand"]],
		["null", null],
	]
	for c in not_marks:
		var w := _world("", [_map("ground", "Sikelia"), _map("other", "A map", c[1], true)])
		t.eq(_picked(w), "other", "x_layout as %s is no layout mark" % c[0])
	t.done()

# -- the Map's picture -------------------------------------------------------------------------------------------------

const P = preload("res://tests/paths.gd")

## A PNG one pixel high and [param width] wide, so the texture drawn says which picture it is.
static func _png(width: int) -> PackedByteArray:
	return Image.create_empty(width, 1, false, Image.FORMAT_RGB8).save_png_to_buffer()

## The picture a Map holds by its id comes first, by the rule a share follows (OWWorldArchive._noted_picture): its note,
## anywhere under media/, names it. Where the id names none, the file image_url names, else the first image under
## media/<the Map's id>/, as before. Each case from a folder on disk and from an archive's files.
func test_the_picture_the_map_holds_is_drawn_first(t) -> void:
	# One pixel wide for the older picture, two for the newer one, three for one in another folder.
	var media := {"media/m/base-image/a-old.png": _png(1), "media/m/base-image/b-new.png": _png(2), "media/other/c.png": _png(3),
		"media/m/base-image/old.meta.json": "{\"filename\": \"a-old.png\"}".to_utf8_buffer(),
		"media/m/base-image/new.meta.json": "{\"filename\": \"b-new.png\"}".to_utf8_buffer(),
		"media/other/far.meta.json": "{\"filename\": \"c.png\"}".to_utf8_buffer(),
		"media/other/up.meta.json": "{\"filename\": \"../m/base-image/b-new.png\"}".to_utf8_buffer(),
		"media/m/twice.meta.json": "{\"filename\": \"b-new.png\"}".to_utf8_buffer(),
		"media/m/base-image/twice.meta.json": "{\"filename\": \"b-new.png\"}".to_utf8_buffer(),
		"media/.x/dot.meta.json": "{\"filename\": \"d.png\"}".to_utf8_buffer(), "media/.x/d.png": _png(4),
		"media/m/base-image/text.meta.json": "{\"filename\": \"notes.txt\"}".to_utf8_buffer(),
		"media/m/base-image/notes.txt": "no image".to_utf8_buffer()}
	var old := "https://example.org/a-old.png"
	var new := "https://example.org/b-new.png"
	var root := ProjectSettings.globalize_path(P.TMP + "/map-picture")
	for rel: String in media:
		DirAccess.make_dir_recursive_absolute((root + "/" + rel).get_base_dir())
		var f := FileAccess.open(root + "/" + rel, FileAccess.WRITE)
		f.store_buffer(media[rel])
		f.close()
	for c in [["the newer one, with no image_url", "new", "", 2], ["the newer one, whatever image_url names", "new", old, 2],
			["the older one, when the Map holds it", "old", new, 1], ["one in another folder", "far", old, 3],
			["no id: image_url's", null, new, 2], ["no id, no image_url: the first", null, "", 1],
			["an id with no note: image_url's", "gone", new, 2], ["a filename that leads out of its folder", "up", "", 1],
			["two notes of one id", "twice", "", 1], ["a note in a dot-folder", "dot", "", 1],
			["a file that is no image", "text", new, 2], ["an id that is no text", 7, new, 2]]:
		var demo = DEMO.new()
		demo.map = OWTypes.make("map", {"id": "m", "name": "M", "image_url": c[2], "image_media_id": c[1]})
		for door in ["a folder", "an archive"]:
			var texture: Texture2D = demo._map_texture(root) if door == "a folder" else demo._map_texture_in(media)
			t.eq(texture.get_width() if texture != null else 0, c[3], "%s, from %s (%s)" % [c[0], door, demo.image_note])
		demo.free()
	P.remove_tree(root)
	t.done()
