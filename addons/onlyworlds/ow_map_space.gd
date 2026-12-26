class_name OWMapSpace
extends RefCounted
## The map space profile (schema-dist [code]profiles/map-space.md[/code], serial 106): how a reader turns a world's
## Maps, Zones, Markers and Pins into geometry, a Map's frame, a Zone's outline from its Markers, a Pin's point. It
## adds nothing to the world: structure and coordinates in the Map's own pixels; looks, cameras, walls, doors and units
## are a drawing tool's. The npm SDK's [code]mapSpace[/code] and the Python package's [code]map_space[/code], ported;
## the fixture beside the profile is this file's test. Since serial 110 also the profile's second, small reading,
## [method layout_of]: one Map's layout keys ([code]x_layout[/code] on the Map, [code]x_hand[/code] on its Pins),
## the fixture's [code]layout_cases[/code] its test; and its third, [method carry_of]: where a point on a child Map
## lies on its parent and on each Map above it ([code]x_parent_frame[/code]), the fixture's [code]frame_cases[/code]
## its test; and its fourth, [method down_of], the same walk reversed: a point on a Map in the pixels of a Map below it,
## the fixture's [code]down_cases[/code] its test. Beside them, the npm SDK's [method pins_known_to] (4.200.0): which of a map's Pins one reader knows.

## The reasons [member MapSpace.out] counts, in the order it lists them.
const OUT_REASONS := ["no_point", "no_markers", "dangling", "no_map"]

## What [method map_space] answers: the four parts, always all there. [member error] names a caller's mistake (nothing
## read), "" otherwise.
class MapSpace:
	## One [code]{id, width, height, depth, z_max, scale, location, parent_map}[/code] per Map, by id in code point
	## order, with [code]extent: "points"[/code] last when [code]width[/code] or [code]height[/code] was measured.
	var maps := []
	## One [code]{zone, map, shape, points}[/code] per Zone and Map it has placed Markers on, by zone id, then map id;
	## each point [code][x, y, z][/code].
	var zones := []
	## One [code]{pin, map, element_type, element_id, x, y, z}[/code] per Pin read, by id in code point order.
	var pins := []
	## What the reading left aside, by reason, in [constant OUT_REASONS]'s order; a reason with nothing counted is
	## absent.
	var out := {}
	var error := ""

	## The answer in the fixture's shape: the four keys in order.
	func to_dict() -> Dictionary:
		return {"maps": maps, "zones": zones, "pins": pins, "out": out}

## The map space of [param elements] (an Array of element Dictionaries, each with its [code]type[/code] and
## [code]id[/code], as the reader is served them: a folder's rows or the API's), the profile's [code]mapSpace[/code].
## Visibility is already applied, so a Zone the reader may not see is not in the input and never brought back. Pure:
## the elements are never changed and every part of the answer is the caller's own.
##
## Coordinates count from the bottom left of the Map in its pixels; [code]z[/code] is an elevation, never a height,
## and reads 0 when absent or not whole. A whole number is read by value ([method _whole]: [code]2.0[/code] is 2, as
## Godot's JSON reads every number as a float; a bool, a fraction or a string is not one). A Zone's outline is the
## Markers that name it and one Map, by [code]order[/code] ascending; a Marker without a whole [code]order[/code]
## sorts after every ordered one, then by id. A Marker whose Zone or Map is not served is counted
## [code]dangling[/code] (checked first), one without a whole [code]x[/code] and [code]y[/code]
## [code]no_point[/code]; a Zone without a placed Marker [code]no_markers[/code]; a Pin whose Map is not served
## [code]no_map[/code], one without a point [code]no_point[/code]. A Pin's element is its two keys,
## [code]element_type[/code] and [code]element_id[/code], or both null when it has only one. A Map's
## [code]width[/code] or [code]height[/code] that is not whole is the largest x or y among its own outline and Pin
## points ([code]extent: "points"[/code]); [code]z_max[/code] is their largest z, kept past [code]depth[/code];
## [code]scale[/code] is [code]x_metres_per_pixel[/code] when a positive number, as given. A row without a non-empty
## String id or a String type is no element: ignored, never counted; two rows of one type with one id read as the last
## one served, even when it reads less. [code]type[/code] and [code]shape[/code] are read as written
## ([code]Map[/code] is no Map, [code]Line[/code] a polygon). Ids compare by code point (Godot's String order), so
## the same elements give the same answer.
static func map_space(elements: Variant) -> MapSpace:
	var a := MapSpace.new()
	if not elements is Array:
		a.error = "map_space: elements is an Array of element Dictionaries; got %s" % var_to_str(elements)
		return a
	# One row per id within a type, the last served (reading I): an element is its id. The type is read as written
	# (reading K: "Map" is no Map).
	var by_type := {}   # type -> {id -> row}
	for e in elements:
		# A row without a non-empty String id is no element: ignored, never counted.
		if not (e is Dictionary and e.get("type") is String and _id_of(e.get("id")) != null):
			continue
		if not by_type.has(e["type"]):
			by_type[e["type"]] = {}
		by_type[e["type"]][_id_of(e["id"])] = e
	var maps: Dictionary = by_type.get("map", {})
	var zones: Dictionary = by_type.get("zone", {})
	var out := {"no_point": 0, "no_markers": 0, "dangling": 0, "no_map": 0}

	# Markers: dangling first, then no_point; a Marker counts once.
	var placed := {}   # JSON of [zone, map] -> {zone, map, markers}
	for mk in by_type.get("marker", {}).values():
		var z: Variant = _id_of(mk.get("zone"))
		var m: Variant = _id_of(mk.get("map"))
		if z == null or m == null or not zones.has(z) or not maps.has(m):
			out["dangling"] += 1
			continue
		if _whole(mk.get("x")) == null or _whole(mk.get("y")) == null:
			out["no_point"] += 1
			continue
		var key := JSON.stringify([z, m])
		if not placed.has(key):
			placed[key] = {"zone": z, "map": m, "markers": []}
		placed[key]["markers"].append(mk)

	var zone_ids: Array = zones.keys()
	zone_ids.sort()
	for zid in zone_ids:
		var groups: Array = placed.values().filter(func(g): return g["zone"] == zid)
		if groups.is_empty():
			out["no_markers"] += 1
			continue
		groups.sort_custom(func(x, y) -> bool: return x["map"] < y["map"])
		var shape := "line" if zones[zid].get("shape") is String and zones[zid]["shape"] == "line" else "polygon"
		for g in groups:
			var markers: Array = g["markers"].duplicate()
			markers.sort_custom(func(x, y) -> bool: return _marker_before(x, y))
			var points := markers.map(func(mk): return _point(mk))
			a.zones.append({"zone": zid, "map": g["map"], "shape": shape, "points": points})

	var pin_rows: Array = by_type.get("pin", {}).values()
	pin_rows.sort_custom(func(x, y) -> bool: return _id_of(x["id"]) < _id_of(y["id"]))
	for p in pin_rows:
		var m: Variant = _id_of(p.get("map"))
		if m == null or not maps.has(m):
			out["no_map"] += 1
			continue
		if _whole(p.get("x")) == null or _whole(p.get("y")) == null:
			out["no_point"] += 1
			continue
		var et: Variant = _id_of(p.get("element_type"))
		var ei: Variant = _id_of(p.get("element_id"))
		if et == null or ei == null:   # a link needs both keys; one alone reads as neither
			et = null
			ei = null
		var pt := _point(p)
		a.pins.append({"pin": _id_of(p["id"]), "map": m, "element_type": et, "element_id": ei,
			"x": pt[0], "y": pt[1], "z": pt[2]})

	var map_ids: Array = maps.keys()
	map_ids.sort()
	for mid in map_ids:
		var mp: Dictionary = maps[mid]
		var own := []
		for o in a.zones:
			if o["map"] == mid:
				own.append_array(o["points"])
		for q in a.pins:
			if q["map"] == mid:
				own.append([q["x"], q["y"], q["z"]])
		var measured := false
		var size := []
		for slot in [["width", 0], ["height", 1]]:
			var v: Variant = _whole(mp.get(slot[0]))
			if v == null:
				measured = true
				v = _largest(own, slot[1])
			size.append(v)
		var row := {"id": mid, "width": size[0], "height": size[1], "depth": _whole(mp.get("depth")),
			"z_max": _largest(own, 2), "scale": _scale(mp.get("x_metres_per_pixel")),
			"location": _id_of(mp.get("location")), "parent_map": _id_of(mp.get("parent_map"))}
		if measured:
			row["extent"] = "points"
		a.maps.append(row)

	for k in OUT_REASONS:
		if out[k] > 0:
			a.out[k] = out[k]
	return a

## What [method layout_of] answers: the layout reading's three parts, always all there. [member error] names a
## caller's mistake (nothing read), "" otherwise.
class MapLayout:
	## The Map's [code]x_layout.method[/code] when the Map is a layout map ([code]"hand"[/code] for a board, a method
	## no page names answering itself), else null.
	var layout: Variant = null
	## When [member layout] is not null, the id in [code]x_layout.settings.ground.map[/code] when it names a served Map
	## other than this one, else null. Its size is not returned: the served Map's own wins, and the caller holds it.
	var ground: Variant = null
	## The ids of this Map's Pins a new lay-out keeps where they are, by id in code point order.
	var hand := []
	var error := ""

	## The answer in the fixture's shape: the three keys in order.
	func to_dict() -> Dictionary:
		return {"layout": layout, "ground": ground, "hand": hand}

## One Map's layout keys, the map space profile's layout reading (rules 8 to 10, serial 110; the npm SDK's
## [code]layoutOf[/code] and the Python package's [code]layout_of[/code], ported): [param map] the Map read,
## [param maps] the Maps the reader is served, [param pins] every Pin the caller holds, of any Map, as served. The
## reader keeps the Pins whose [code]map[/code] names this Map's id, so a caller passes every Pin it has. Rows are read
## as [method map_space] reads them: a row without a non-empty String id is no element (a Map row without one is no
## layout map), and of two Pin rows with one id the last served is read. Pure: nothing in the input is changed and the
## answer is the caller's own.
##
## The Map is a layout map when its [code]x_layout[/code] is a Dictionary whose [code]method[/code] is a non-empty
## String; anything else (absent, null, a string, no [code]method[/code], [code]""[/code], a number) is no layout, and
## its ground and Pins are not read. On a board ([code]method[/code] [code]"hand"[/code]) every Pin of the Map is
## kept, marked or not; on any other layout map only the Pins whose [code]x_hand[/code] is exactly [code]true[/code]
## (a bool: [code]1[/code], [code]1.0[/code] and [code]"true"[/code] are not); on a Map that is not a layout map none,
## whatever its Pins carry. A Pin whose element the reader cannot see is still a Pin. How a method places Pins, and
## its own settings, are a layout tool's: a tool that cannot run one draws the Pins where they are.
static func layout_of(map: Variant, maps: Variant, pins: Variant) -> MapLayout:
	var a := MapLayout.new()
	if not map is Dictionary:
		a.error = "layout_of: map is one Map element Dictionary; got %s" % var_to_str(map)
		return a
	if not maps is Array:
		a.error = "layout_of: maps is an Array of Map elements; got %s" % var_to_str(maps)
		return a
	if not pins is Array:
		a.error = "layout_of: pins is an Array of Pin elements; got %s" % var_to_str(pins)
		return a
	var id: Variant = _id_of(map.get("id"))
	if id == null:
		return a

	# Rule 8: the mark is x_layout alone, a Dictionary with a non-empty String method.
	var recipe: Variant = map.get("x_layout")
	if not recipe is Dictionary:
		return a
	var method: Variant = _id_of(recipe.get("method"))
	if method == null:
		return a

	# Rule 9: the ground is a served Map other than this one, named by settings.ground.map.
	var settings: Variant = recipe.get("settings")
	if settings is Dictionary and settings.get("ground") is Dictionary:
		var g: Variant = _id_of(settings["ground"].get("map"))
		if g != null and g != id and maps.any(func(m): return m is Dictionary and _id_of(m.get("id")) == g):
			a.ground = g

	# Rule 10: one row per Pin id, the last served; this Map's Pins, every one on a board, else the marked ones.
	var held := {}
	for p in pins:
		if p is Dictionary and _id_of(p.get("id")) != null:
			held[_id_of(p["id"])] = p
	var board: bool = method == "hand"
	for pid in held:
		var p: Dictionary = held[pid]
		if _id_of(p.get("map")) != id:
			continue
		var mark: Variant = p.get("x_hand")
		if board or (typeof(mark) == TYPE_BOOL and mark):
			a.hand.append(pid)
	a.hand.sort()
	a.layout = method
	return a

## Why the frame reading's walk up [code]parent_map[/code] ended (rule 14), in the page's order.
const CARRY_STOPS := ["top", "dangling", "cycle", "no_frame", "no_carry"]
## What can be wrong with a Map's own [code]x_parent_frame[/code] (rule 13).
const CARRY_LINTS := ["no_parent", "not_four_numbers", "not_a_box"]

## What [method carry_of] and [method down_of] answer: the frame reading's four parts, always all there. [member error] names a caller's
## mistake (nothing read), "" otherwise.
class Carry:
	## The Map's [code]x_parent_frame[/code] as written (a copy) when it is a parent frame, else null. The Map's own:
	## it does not depend on the point, and it is reported also when the walk ends at once ([code]dangling[/code],
	## [code]cycle[/code], [code]no_carry[/code]).
	var parent_frame: Variant = null
	## [code]no_parent[/code], [code]not_four_numbers[/code] or [code]not_a_box[/code] when this Map's own key is one
	## ([constant CARRY_LINTS]), else null.
	var lint: Variant = null
	## Each [code]{map, x, y}[/code]: first the point as given, then the point on each Map it is carried to, in order up
	## the chain ([method carry_of]) or down it ([method down_of]); [code]x[/code] and [code]y[/code] are 64-bit floats.
	var points := []
	## One of [constant CARRY_STOPS]. From [method carry_of], why the last point is carried no further, null only when the
	## row read is no Map; from [method down_of], null when there is a way down, else why there is none.
	var stop: Variant = null
	var error := ""

	## The answer in the fixture's shape: the four keys in order.
	func to_dict() -> Dictionary:
		return {"parent_frame": parent_frame, "lint": lint, "points": points, "stop": stop}

## One Map's frame reading, the map space profile's third small reading (rules 13 and 14, serial 139; the npm SDK's
## [code]carryOf[/code] and the Python package's [code]carry_of[/code], ported): where a point on a child Map lies on
## its parent, and on each Map above it. [param map] is the Map read, [param point] [code][x, y][/code] on it (two
## finite numbers in its pixels from its bottom left, as a Pin's [code]x[/code] and [code]y[/code] or a tap gives
## them; an int or a float, never a bool), and [param maps] the Maps the reader is served. A row is a Map when its
## [code]type[/code] is exactly [code]map[/code] and its [code]id[/code] a non-empty String; other rows are passed
## over, and of two Map rows with one id the last served is read. A [param map] that is no Map answers no parent
## frame, no lint, no points and no stop. The walk starts from the row passed as [param map], never from a row of
## [param maps] with its id. Pure: nothing in the input is changed and the answer is the caller's own.
##
## A child says where it lies on the Map its [code]parent_map[/code] names with [code]x_parent_frame[/code], a box
## [code][x0, y0, x1, y1][/code] in the parent's pixels. The key is read only on a Map whose [code]parent_map[/code]
## is a link (a non-empty String); on one with none, a key present and not null is linted [code]no_parent[/code]. It
## is a parent frame when it is an Array of exactly four finite numbers with x0 less than x1 and y0 less than y1;
## anything else is linted [code]not_four_numbers[/code] (another length, an entry that is no number, no Array) or
## [code]not_a_box[/code] (mirrored, or no width or no height), and never normalised. The point is carried one level
## at a time up [code]parent_map[/code], by each level's own parent frame and its own written [code]width[/code] and
## [code]height[/code], as [code]x0 + ((x * (x1 - x0)) / width)[/code] and [code]y0 + ((y * (y1 - y0)) / height)[/code]
## in 64-bit floats, in that order, never through one product of the levels' ratios. The walk ends, the first of
## these that holds, at a Map with no [code]parent_map[/code] ([code]top[/code]), one whose parent is not served
## ([code]dangling[/code]), one whose parent the walk has already reached, itself included ([code]cycle[/code]), one
## with no parent frame ([code]no_frame[/code]), or one whose written [code]width[/code] or [code]height[/code] is not
## a whole number above 0, by value ([code]no_carry[/code]; [code]100.0[/code] is 100, and unlike [method _whole] no
## magnitude is bounded, as the npm SDK's [code]Number.isInteger[/code] bounds none). A point outside the child is
## carried as written, never clipped; [code]z[/code] is not carried; no scale is read or reported, and a layout map is
## read as any Map. [method map_space] and [method layout_of] read no frame key.
static func carry_of(map: Variant, point: Variant, maps: Variant) -> Carry:
	var a := Carry.new()
	a.error = _carry_mistake("carry_of", map, point, maps)
	if a.error != "":
		return a
	var id: Variant = _map_id(map)
	if id == null:
		return a
	var walk := _walk_up(map, id, maps)
	var x := float(point[0])
	var y := float(point[1])
	a.points.append({"map": id, "x": x, "y": y})
	for l in walk["levels"]:
		var f: Array = l["frame"]
		# Rule 14's order: the difference, then the product, then the quotient, then the sum.
		x = f[0] + ((x * (f[2] - f[0])) / l["width"])
		y = f[1] + ((y * (f[3] - f[1])) / l["height"])
		a.points.append({"map": l["parent"], "x": x, "y": y})
	a.parent_frame = walk["own"][2]
	a.lint = walk["own"][1]
	a.stop = walk["stop"]
	return a

## The reading down (the map space profile's rule 15; the npm SDK's [code]downOf[/code], ported): a point on a Map, said
## in the pixels of a Map below it, the other way from [method carry_of]. For a tap on a region that lands in a town, or a
## road drawn on the wide Map that a closer one shows. [param map] is the Map the point lands on, [param from] the id of
## the Map it is given on, [param point] [code][x, y][/code] on that Map, and [param maps] the Maps the reader is served,
## each row read as [method carry_of] reads one.
##
## [member Carry.parent_frame] and [member Carry.lint] are [param map]'s own. [member Carry.points] is the point on
## [param from] as given, then the point on each Map down the chain, the last on [param map]; [member Carry.stop] is null
## when there is a way down. The way is [method carry_of]'s walk up from [param map], followed until it reaches
## [param from] and then reversed, one level at a time, as [code]((X - x0) * width) / (x1 - x0)[/code] and
## [code]((Y - y0) * height) / (y1 - y0)[/code] in 64-bit floats, in that order. When the walk ends without reaching
## [param from] there is no way down: the stop is the word it ended on and the point on [param from] stands alone, never
## brought part of the way. When [param from] is [param map] the point stands alone too, with no stop. A [param from]
## that is no non-empty String is no Map's id and is never reached. A [param map] that is no Map answers no points and no
## stop. A point outside the parent frame is brought down as written, never clipped; [code]z[/code] is not brought down;
## a point carried up and brought down again is not on every point the same to the last bit. Pure.
static func down_of(map: Variant, from: Variant, point: Variant, maps: Variant) -> Carry:
	var a := Carry.new()
	a.error = _carry_mistake("down_of", map, point, maps)
	if a.error != "":
		return a
	var id: Variant = _map_id(map)
	if id == null:
		return a
	var walk := _walk_up(map, id, maps)
	var x := float(point[0])
	var y := float(point[1])
	a.points.append({"map": from, "x": x, "y": y})
	a.parent_frame = walk["own"][2]
	a.lint = walk["own"][1]
	var from_id: Variant = _id_of(from)
	if from_id == null:
		a.stop = walk["stop"]
		return a
	if from_id == id:
		return a
	# The level that carries a point onto from: the way down starts there.
	var top := -1
	for i in walk["levels"].size():
		if walk["levels"][i]["parent"] == from_id:
			top = i
			break
	if top < 0:
		a.stop = walk["stop"]
		return a
	for i in range(top, -1, -1):
		var l: Dictionary = walk["levels"][i]
		var f: Array = l["frame"]
		# Rule 15's order: the difference, then the product, then the quotient.
		x = ((x - f[0]) * l["width"]) / (f[2] - f[0])
		y = ((y - f[1]) * l["height"]) / (f[3] - f[1])
		a.points.append({"map": l["id"], "x": x, "y": y})
	return a

## What [method carry_of] and [method down_of] both refuse, [param who] the one called; "" for no mistake.
static func _carry_mistake(who: String, map: Variant, point: Variant, maps: Variant) -> String:
	if not map is Dictionary:
		return "%s: map is one Map element Dictionary; got %s" % [who, var_to_str(map)]
	if not (point is Array and point.size() == 2 and _finite(point[0]) and _finite(point[1])):
		return "%s: point is [x, y], two finite numbers; got %s" % [who, var_to_str(point)]
	if not maps is Array:
		return "%s: maps is an Array of Map elements; got %s" % [who, var_to_str(maps)]
	return ""

## Rule 14's walk up [code]parent_map[/code] from [param map]: [code]own[/code], its own frame, lint and key as
## [method _frame_of] reads them; [code]levels[/code], each Map a point can be carried from, with its frame, its written
## size and its parent's id; and [code]stop[/code], why the walk ends. It depends on no point.
static func _walk_up(map: Dictionary, id: String, maps: Array) -> Dictionary:
	var served := {}
	for m in maps:
		var mid: Variant = _map_id(m)
		if mid != null:
			served[mid] = m
	var own := _frame_of(map)
	var levels: Array[Dictionary] = []
	var reached := {id: true}
	var at: Dictionary = map
	var here := id
	var frame: Variant = own[0]
	var stop := ""
	while true:
		var parent_id: Variant = _id_of(at.get("parent_map"))
		if parent_id == null:
			stop = "top"
			break
		if not served.has(parent_id):
			stop = "dangling"
			break
		if reached.has(parent_id):
			stop = "cycle"
			break
		if frame == null:
			stop = "no_frame"
			break
		var width: Variant = _carry_size(at.get("width"))
		var height: Variant = _carry_size(at.get("height"))
		if width == null or height == null:
			stop = "no_carry"
			break
		levels.append({"id": here, "frame": frame, "width": width, "height": height, "parent": parent_id})
		reached[parent_id] = true
		at = served[parent_id]
		here = parent_id
		frame = _frame_of(at)[0]
	return {"own": own, "levels": levels, "stop": stop}

## How the element a known Pin places reached the reader: whole.
const HOW_WHOLE := "whole"
## How the element a known Pin places reached the reader: as a stub it only knows of ([code]known_of: true[/code]).
const HOW_KNOWN_OF := "known_of"
## The reason [member PinsKnownTo.out] counts: a Pin that places nothing.
const NO_LINK := "no_link"

## What [method pins_known_to] answers: the three parts, always all there. [member error] names a caller's mistake
## (nothing read), "" otherwise.
class PinsKnownTo:
	## One [code]{pin, map, element_type, element_id, how}[/code] per known Pin, by Pin id in code point order:
	## [code]map[/code] the Pin's [code]map[/code] as written when it is a non-empty String, else null (not checked
	## against any Map); [code]how[/code] [constant HOW_WHOLE] or [constant HOW_KNOWN_OF].
	var known := []
	## How many Pins place an element the reader was not served. A count, never ids.
	var unknown := 0
	## The Pins left aside, by reason: [constant NO_LINK] for a Pin that places nothing. A reason with nothing counted
	## is absent.
	var out := {}
	var error := ""

	## The answer in the shared cases' shape: the three keys in order.
	func to_dict() -> Dictionary:
		return {"known": known, "unknown": unknown, "out": out}

## Which of [param pins] one reader knows, for a map drawn as one Character sees it: a Pin is known when the element
## it places is among [param served], the elements as that reader was served them, stubs included (a list read with
## the reader's own key, or the owner's read as that Character). The npm SDK's [code]pinsKnownTo[/code] (4.200.0) and
## the Python package's [code]pins_known_to[/code], ported: a rule of those packages, not of the standard. It reads
## nothing else, so it cannot show a reader more than the world told them, and it does not ask whether a Pin has a
## point or its Map exists: that is [method map_space]'s reading, and a drawing keeps the Pins both name.
##
## [param pins] is an Array of element Dictionaries, of which the rows of type [code]pin[/code] are read (so a whole
## world's list can be passed); [param served] an Array of element Dictionaries. A Pin is known when a row of
## [param served] has the Pin's [code]element_type[/code] as its [code]type[/code] and the Pin's
## [code]element_id[/code] as its [code]id[/code], both as written ([code]Location[/code] is no [code]location[/code],
## and the same id under another type is another element). [code]how[/code] is [constant HOW_KNOWN_OF] when that row
## is a stub ([code]known_of[/code] the bool [code]true[/code]), else [constant HOW_WHOLE]; of two served rows with one
## type and id, the last decides. A Pin with only one of [code]element_type[/code] and [code]element_id[/code] places
## nothing: counted in [constant NO_LINK], never known. A row without a String [code]type[/code] and a non-empty
## String [code]id[/code] is no element and is not counted; of two Pin rows with one id, the last is read. The answer
## carries ids and the two words only, never an element's name or body. Pure: the input is never changed and every
## part of the answer is the caller's own. Every case of the packages' shared file
## ([code]tests/data/pins-known-to.cases.json[/code]).
static func pins_known_to(pins: Variant, served: Variant) -> PinsKnownTo:
	var a := PinsKnownTo.new()
	if not pins is Array:
		a.error = "pins_known_to: pins is a list of elements, an Array; got %s" % var_to_str(pins)
		return a
	if not served is Array:
		a.error = "pins_known_to: served is a list of elements, an Array; got %s" % var_to_str(served)
		return a
	var served_how := {}   # type -> {id -> how}
	for e in served:
		if not (e is Dictionary and (e.get("type") is String or e.get("type") is StringName)):
			continue
		var id: Variant = _id_of(e.get("id"))
		if id == null:
			continue
		var type := String(e["type"])
		if not served_how.has(type):
			served_how[type] = {}
		served_how[type][id] = HOW_KNOWN_OF if (e.get("known_of") is bool and e["known_of"]) else HOW_WHOLE
	var rows := {}   # pin id -> row, the last one served
	for p in pins:
		if not (p is Dictionary and (p.get("type") is String or p.get("type") is StringName) and String(p["type"]) == "pin"):
			continue
		var id: Variant = _id_of(p.get("id"))
		if id != null:
			rows[id] = p
	var ids := rows.keys()
	ids.sort()   # a Godot String's order is code point order
	var no_link := 0
	for id in ids:
		var p: Dictionary = rows[id]
		var type: Variant = _id_of(p.get("element_type"))
		var element: Variant = _id_of(p.get("element_id"))
		if type == null or element == null:
			no_link += 1
			continue
		var how: Variant = served_how.get(type, {}).get(element)
		if how == null:
			a.unknown += 1
			continue
		a.known.append({"pin": id, "map": _id_of(p.get("map")), "element_type": type, "element_id": element, "how": how})
	if no_link > 0:
		a.out[NO_LINK] = no_link
	return a

## A Map row's id: [code]type[/code] exactly [code]map[/code] (reading K) and a non-empty String id (reading H); else
## null.
static func _map_id(row: Variant) -> Variant:
	if not row is Dictionary:
		return null
	var type: Variant = row.get("type")
	if not ((type is String or type is StringName) and String(type) == "map"):
		return null
	return _id_of(row.get("id"))

## A Map's own parent frame (rule 13): [code][frame, lint, as_written][/code], the frame four floats or null, the lint
## a word or null, and the key as written (a copy) when it is a parent frame, else null.
static func _frame_of(map: Dictionary) -> Array:
	var key: Variant = map.get("x_parent_frame")
	var present := key != null
	if _id_of(map.get("parent_map")) == null:
		return [null, "no_parent" if present else null, null]
	if not present:
		return [null, null, null]
	if not (key is Array and key.size() == 4):
		return [null, "not_four_numbers", null]
	for v in key:
		if not _finite(v):
			return [null, "not_four_numbers", null]
	var f := [float(key[0]), float(key[1]), float(key[2]), float(key[3])]
	if not (f[0] < f[2]) or not (f[1] < f[3]):
		return [null, "not_a_box", null]
	return [f, null, key.duplicate(true)]

## A number as rule 13 reads one: an int, or a float that is neither NaN nor an infinity (Godot's JSON reads a number
## too large for a double as an infinity). A bool, a String, null, an Array and a Dictionary are none.
static func _finite(v: Variant) -> bool:
	match typeof(v):
		TYPE_INT:
			return true
		TYPE_FLOAT:
			return not (is_nan(v) or is_inf(v))
	return false

## A size a carry divides by (rule 13), as a float: a whole number above 0 by value ([code]100.0[/code] is 100), with
## no bound on its magnitude; else null.
static func _carry_size(v: Variant) -> Variant:
	if not _finite(v):
		return null
	var f := float(v)
	return f if floor(f) == f and f > 0.0 else null

## A whole number by value, or null: an int, or a float with no fraction within 2^53 - 1, the range a double holds
## exactly ([method OWLens.whole]: [code]2.0[/code] is 2, as Godot's JSON reads every number as a float). A float past
## it may be a value the parse had to round, so it is past this reader's integer range and reads as not whole, as the
## page says (the fixture keeps every number within 2^53).
## A bool, NaN, an infinity, a fraction or a string is not one.
static func _whole(v: Variant) -> Variant:
	return OWLens.whole(v)

## An id: a non-empty String (a StringName read as its String); anything else reads as none.
static func _id_of(v: Variant) -> Variant:
	if (v is String or v is StringName) and String(v) != "":
		return String(v)
	return null

## A scale: a positive number as given (never a bool), else null.
static func _scale(v: Variant) -> Variant:
	if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and v > 0:
		return v
	return null

## [code][x, y, z][/code] of a Marker or Pin whose x and y are whole; a z that is absent or not whole reads 0.
static func _point(e: Dictionary) -> Array:
	var z: Variant = _whole(e.get("z"))
	return [_whole(e["x"]), _whole(e["y"]), 0 if z == null else z]

## The ordered Markers by order, then the rest; each tie by id in code point order.
static func _marker_before(x: Dictionary, y: Dictionary) -> bool:
	var ox: Variant = _whole(x.get("order"))
	var oy: Variant = _whole(y.get("order"))
	if ox != null and oy != null and ox != oy:
		return ox < oy
	if (ox == null) != (oy == null):
		return ox != null
	return _id_of(x["id"]) < _id_of(y["id"])

## The largest value at [param index] among [param points], null when there are none.
static func _largest(points: Array, index: int) -> Variant:
	var best: Variant = null
	for p in points:
		if best == null or p[index] > best:
			best = p[index]
	return best
