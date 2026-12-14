extends RefCounted
## OWOpeners.openers_for on every case of the npm SDK's and the Python package's shared fixture
## (tests/data/openers.fixture.json, the same bytes, held by its sha256): each expected row compared whole, each
## refusal by the address refusal's reason or by the key its message names and its kind (an unknown key, worded
## "unknown key 'k'", or a refused value). Then OWTools.ALL, the baked tools list, through the same function.

const P = preload("res://tests/paths.gd")

const FIXTURE_SHA256 := "d210a3c0f716355972a0071cfb4ff8d775a4ac4dc2cffd3e4cd1ee0c587c797f"
const CASES := 140

const WORLD := "0199c3a1-7b2e-7c3d-8e4f-5a6b7c8d9e0f"
const ELEMENT := "0199c3a1-7b2e-7c3d-8e4f-5a6b7c8d9e1a"

var _doc: Dictionary

func _fixture() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(P.OPENERS))
	return _doc

func get_cases() -> Array:
	var out := []
	for c in _fixture()["cases"]:
		out.append(["openers:" + c["name"], _case.bind(c)])
	return out

func _case(t, c: Dictionary) -> void:   # bound arguments come after the call's
	t.ok(_fixture()["lists"].has(c["tools"]), "no list %s" % c["tools"])
	t.eq(_answer(c), _want(c), "the rows")
	t.done()

func _want(c: Dictionary) -> Dictionary:
	return {"refuse": c["refuse"]} if c.has("refuse") else {"expect": c["expect"]}

## One case's answer in the fixture's own shape: {expect} or {refuse}.
func _answer(c: Dictionary) -> Dictionary:
	# The fixture's options, when present, are the fifth argument as written ({element}).
	var r := OWOpeners.openers_for(_fixture()["lists"][c["tools"]], c["kind"], c["address"], c["surface"], c["options"]) if c.has("options") \
		else OWOpeners.openers_for(_fixture()["lists"][c["tools"]], c["kind"], c["address"], c["surface"])
	if r.ok:
		return {"expect": r.rows}
	if r.reason != "":
		return {"refuse": {"error": "address", "reason": r.reason}}
	var refuse: Variant = c.get("refuse")
	if refuse is Dictionary and refuse["error"] == "type" and r.message.contains(refuse["names"]):
		# This package's own words for a key the object does not take; any other refusal is of a value.
		var kind := "unknown_key" if r.message.contains("unknown key '%s'" % refuse["names"]) else "bad_value"
		return {"refuse": {"error": "type", "names": refuse["names"], "kind": kind}}
	return {"refuse": {"error": "type", "message": r.message}}

func test_the_fixture_is_the_shared_bytes(t) -> void:
	t.eq(FileAccess.get_sha256(P.OPENERS), FIXTURE_SHA256, "the fixture's bytes are the packages'")
	t.done()

func test_every_case_is_answered_and_none_is_dropped(t) -> void:
	var cases: Array = _fixture()["cases"]
	t.eq(cases.size(), CASES, "%d cases" % CASES)
	var names := {}
	var answered := 0
	for c in cases:
		names[c["name"]] = true
		t.eq(_answer(c), _want(c), c["name"])
		answered += 1
	t.eq(names.size(), CASES, "every case's name is its own")
	t.eq(answered, CASES, "every case answered")
	t.done()

func test_a_reading_from_parse_link_gives_the_same_rows(t) -> void:
	var link := "https://www.onlyworlds.com/w/%s/character/%s@3?lens=%s" % [WORLD, ELEMENT, ELEMENT]
	var plain := {"form": "text", "world": WORLD, "type": "character", "id": ELEMENT}
	var surface := {"audience": "member", "signed_in": false}
	var read := OWOpeners.openers_for(OWTools.ALL, "element", OWAddress.parse_link(link), surface)
	var want := OWOpeners.openers_for(OWTools.ALL, "element", plain, surface)
	t.ok(read.ok and want.ok, "both read")
	t.eq(read.rows, want.rows, "the same rows")
	t.done()

func test_a_reading_by_slug_is_bad_world(t) -> void:
	var r := OWOpeners.openers_for(OWTools.ALL, "world", OWAddress.parse_link("https://www.onlyworlds.com/w/old-harbour"), {"audience": "member"})
	t.ok(not r.ok, "refused")
	t.eq(r.reason, "bad_world", "the reason")
	t.eq(r.rows, [], "no rows")
	t.done()

func test_the_baked_list_gives_the_sites_row_then_each_listed_tool_with_a_door(t) -> void:
	t.ok(OWTools.ALL.size() >= 1, "a row at least")
	var member := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, {"audience": "member", "signed_in": true})
	t.ok(member.ok, "read")
	# A row whose open.worlds names worlds opens only on those (the list's optional key; Windrose's row since 626e166).
	var offered := OWTools.ALL.filter(func(x): return x["rung"] == "listed" and x["open"] != null and x["open"]["world"] != null \
		and (x["open"].get("worlds") == null or x["open"]["worlds"].has(WORLD)))
	var ids := ["onlyworlds"]
	ids.append_array(offered.map(func(x): return x["id"]))
	t.eq(member.rows.map(func(x): return x["id"]), ids, "the site, then the list's order")
	t.eq(member.rows[0]["href"], "https://www.onlyworlds.com/w/" + WORLD, "the site's row")
	for row in member.rows.slice(1):
		var href: String = row["href"]
		t.ok(href.begins_with("https://") and href.contains(WORLD) and not href.contains("{"), href)
	var open := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, {"audience": "public"})
	# The public: a tool that needs the device is not there; one that needs an account says so, unless it opens a
	# public world with none (Atlas at 9452529).
	var shown := offered.filter(func(x): return x["open"]["needs"] != "device")
	var public_ids := ["onlyworlds"]
	public_ids.append_array(shown.map(func(x): return x["id"]))
	t.eq(open.rows.map(func(x): return x["id"]), public_ids, "the public's rows")
	for row in open.rows.slice(1):
		var o: Dictionary = OWTools.ALL.filter(func(x): return x["id"] == row["id"])[0]["open"]
		var says: bool = o["needs"] == "account" and o.get("opens_public", false) != true
		t.eq(row["state"], OWOpeners.NEEDS_AN_ACCOUNT if says else null, row["id"])
	# On one of its own worlds, a row limited by open.worlds is offered.
	for x in OWTools.ALL.filter(func(x): return x["rung"] == "listed" and x["open"] != null and x["open"]["world"] != null and x["open"].get("worlds") != null):
		var own := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": x["open"]["worlds"][0]}, {"audience": "member", "signed_in": true})
		t.ok(own.ok and own.rows.any(func(r): return r["id"] == x["id"]), "%s is offered on its own world" % x["id"])
	t.done()

func test_a_visitor_sees_the_account_tools_saying_needs_an_account_whatever_signed_in_says(t) -> void:
	var address := {"form": "human", "world": WORLD, "type": "character", "id": ELEMENT}
	var n := OWOpeners.NEEDS_AN_ACCOUNT
	# Atlas opens a public world with no account (opens_public, the list at 9452529), so a visitor's row is live; Subs
	# (the list at 0a7539c) opens a Character with an account; the mapper (the list at aa00969) opens a public world
	# with no account, as Atlas does; the Parlor (the list at 56f7b5c) needs one, even for a public world.
	var want := [["onlyworlds", null], ["atlas", null], ["lantern", n], ["little-lens", null], ["tangle", n], ["subs", n], ["mapper", null], ["parlor", n]]
	for signed_in in [null, false, true]:
		for browser in [true, false]:
			var r := OWOpeners.openers_for(OWTools.ALL, "element", address, {"audience": "public", "signed_in": signed_in, "browser": browser})
			t.ok(r.ok, "read: " + r.message)
			t.eq(r.rows.map(func(x): return [x["id"], x["state"]]), want, "signed_in %s, browser %s" % [signed_in, browser])
			for row in r.rows:
				t.ok(row["href"].begins_with("https://"), "the href stays: %s" % row["id"])
	t.done()

func test_a_visitor_never_sees_a_tool_that_needs_the_device(t) -> void:
	var tools := [{"id": "keep", "name": "Keep", "url": "https://keep.example", "client": "keep", "rung": "listed",
		"open": {"world": "keep://open/{world}", "element": null, "needs": "device"}}]
	var address := {"form": "human", "world": WORLD}
	var visitor := OWOpeners.openers_for(tools, "world", address, {"audience": "public", "phone": true})
	t.ok(visitor.ok, "read: " + visitor.message)
	t.eq(visitor.rows.map(func(x): return x["id"]), ["onlyworlds"], "the device row is not there")
	var member := OWOpeners.openers_for(tools, "world", address, {"audience": "member", "phone": true})
	t.eq(member.rows.map(func(x): return [x["id"], x["state"]]), [["onlyworlds", null], ["keep", OWOpeners.NEEDS_THE_WORLD_ON_THIS_PHONE]], "a member's")
	t.done()

func test_the_baked_list_has_little_lens_and_the_menu_offers_it_to_anyone(t) -> void:
	var lens = OWTools.ALL.filter(func(x): return x["id"] == "little-lens")
	t.eq(lens.size(), 1, "Little Lens is a row of the baked list")
	if lens.size() == 1:
		t.eq(lens[0]["rung"], "listed", "listed")
		t.eq(lens[0]["open"]["needs"], null, "it needs no account")
	var world := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, {"audience": "public"})
	t.ok(world.ok, "read")
	var wr: Array = world.rows.filter(func(x): return x["id"] == "little-lens")
	t.eq(wr.size(), 1, "offered for a world")
	if wr.size() == 1:
		t.eq(wr[0]["href"], "https://little-lens.onlyworlds.com/#/open/" + WORLD, "the world's door")
	var element := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": "character", "id": ELEMENT}, {"audience": "public"})
	t.ok(element.ok, "read")
	var er: Array = element.rows.filter(func(x): return x["id"] == "little-lens")
	t.eq(er.size(), 1, "offered for an element")
	if er.size() == 1:
		t.eq(er[0]["href"], "https://little-lens.onlyworlds.com/#/open/%s/element/%s" % [WORLD, ELEMENT], "the element's door")
	t.done()

## Tactical Tangle opens a world or a Character (element_types ["character"], skipping room, hidden and proposed):
## offered on a world's menu and a Character's, and on no other type's, its world door included.
func test_the_baked_list_offers_tangle_on_a_world_and_a_character_only(t) -> void:
	var tangle = OWTools.ALL.filter(func(x): return x["id"] == "tangle")
	t.eq(tangle.size(), 1, "Tactical Tangle is a row of the baked list")
	if tangle.size() == 1:
		t.eq(tangle[0]["open"]["element_types"], ["character"], "it opens Characters")
		t.eq(tangle[0]["open"]["element_skips"], ["room", "hidden", "proposed"], "it skips three marks")
		t.eq(tangle[0]["open"]["needs"], "account", "it needs an account")
	for row in OWTools.ALL:
		if row["id"] != "tangle" and row["id"] != "subs" and row["open"] != null:   # a row with no open opens nothing
			t.eq(row["open"]["element_types"], null, "%s opens every type" % row["id"])
	var member := {"audience": "member", "signed_in": true}
	var ids := func(r) -> Array: return r.rows.map(func(x): return x["id"])
	var world := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, member)
	t.eq(ids.call(world), ["onlyworlds", "atlas", "lantern", "little-lens", "tangle", "mapper", "parlor"], "a world's menu")
	var hero := {"form": "human", "world": WORLD, "type": "character", "id": ELEMENT}
	var character := OWOpeners.openers_for(OWTools.ALL, "element", hero, member)
	t.eq(ids.call(character), ["onlyworlds", "atlas", "lantern", "little-lens", "tangle", "subs", "mapper", "parlor"], "a Character's menu")
	if character.rows.size() == 8:
		t.eq(character.rows[4]["href"], "https://tangle.onlyworlds.com/#/open/%s/element/%s" % [WORLD, ELEMENT], "its element door")
		t.eq(character.rows[4]["state"], null, "it opens now")
	var hidden := OWOpeners.openers_for(OWTools.ALL, "element", hero, member, {"element": {"id": ELEMENT, "type": "character", "hidden": true}})
	t.eq(ids.call(hidden), ["onlyworlds", "atlas", "lantern", "mapper", "parlor"], "a hidden Character's menu")
	for type in OWTypes.slugs():
		if type == "character":
			continue
		var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": type, "id": ELEMENT}, member)
		t.ok(r.ok and not ids.call(r).has("tangle"), "not on a %s's menu" % type)
	t.done()

## Subs (the list at 0a7539c) opens a Character only (element_types ["character"], no world door, skipping room, hidden
## and proposed): on a Character's menu, on no world's and on no other type's.
func test_the_baked_list_offers_subs_on_a_character_only(t) -> void:
	var subs = OWTools.ALL.filter(func(x): return x["id"] == "subs")
	t.eq(subs.size(), 1, "Subs is a row of the baked list")
	if subs.size() == 1:
		t.eq(subs[0]["rung"], "listed", "listed")
		t.eq(subs[0]["open"]["world"], null, "no world door")
		t.eq(subs[0]["open"]["element_types"], ["character"], "it opens Characters")
		t.eq(subs[0]["open"]["element_skips"], ["room", "hidden", "proposed"], "it skips three marks")
		t.eq(subs[0]["open"]["needs"], "account", "it needs an account")
	var member := {"audience": "member", "signed_in": true}
	var ids := func(r) -> Array: return r.rows.map(func(x): return x["id"])
	var world := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, member)
	t.ok(world.ok and not ids.call(world).has("subs"), "not on a world's menu")
	var hero := {"form": "human", "world": WORLD, "type": "character", "id": ELEMENT}
	var character := OWOpeners.openers_for(OWTools.ALL, "element", hero, member)
	var row: Array = character.rows.filter(func(x): return x["id"] == "subs")
	t.eq(row.size(), 1, "on a Character's menu")
	if row.size() == 1:
		t.eq(row[0]["href"], "https://subs.onlyworlds.com/#/open/%s/element/%s" % [WORLD, ELEMENT], "its element door")
		t.eq(row[0]["state"], null, "it opens now")
	var hidden := OWOpeners.openers_for(OWTools.ALL, "element", hero, member, {"element": {"id": ELEMENT, "type": "character", "hidden": true}})
	t.ok(not ids.call(hidden).has("subs"), "not on a hidden Character's menu")
	for type in OWTypes.slugs():
		if type == "character":
			continue
		var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": type, "id": ELEMENT}, member)
		t.ok(r.ok and not ids.call(r).has("subs"), "not on a %s's menu" % type)
	t.done()

## Windrose (the list at 626e166), a map of the two worlds it carries, opens a world and an element of either, needs
## nothing, skips rooms, hidden and proposed elements, and is on no other world's menu, for a member or a visitor.
func test_the_baked_list_offers_windrose_on_its_two_worlds_only(t) -> void:
	const SIKELIA := "49501a68-179b-4a3c-8eaf-7f46f73d5fd2"
	var windrose = OWTools.ALL.filter(func(x): return x["id"] == "windrose")
	t.eq(windrose.size(), 1, "Windrose is a row of the baked list")
	if windrose.size() == 1:
		t.eq(windrose[0]["rung"], "listed", "listed")
		t.eq(windrose[0]["url"], "https://windrose.onlyworlds.com", "its url")
		t.eq(windrose[0]["client"], "windrose", "its client name")
		t.eq(windrose[0]["open"]["needs"], null, "needs nothing")
		t.eq(windrose[0]["open"]["element_skips"], ["room", "hidden", "proposed"], "its skips")
		t.eq(windrose[0]["open"]["worlds"], [SIKELIA, "0695db52-5433-7332-8000-db7fe10da375"], "its two worlds")
	var ids := func(r) -> Array: return r.rows.map(func(x): return x["id"])
	var row := func(r, id: String) -> Variant:
		var hit: Array = r.rows.filter(func(x): return x["id"] == id)
		return hit[0] if hit.size() == 1 else null
	for surface in [{"audience": "member", "signed_in": true}, {"audience": "public"}]:
		var own := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": SIKELIA}, surface)
		var w: Variant = row.call(own, "windrose")
		t.ok(own.ok and w != null, "on its world's menu (%s)" % surface["audience"])
		if w != null:
			t.eq(w["href"], "https://windrose.onlyworlds.com/?world=" + SIKELIA, "its world's link (%s)" % surface["audience"])
			t.eq(w["state"], null, "it needs nothing (%s)" % surface["audience"])
		var el := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": SIKELIA, "type": "character", "id": ELEMENT}, surface)
		var e: Variant = row.call(el, "windrose")
		t.ok(el.ok and e != null, "on its world's element's menu (%s)" % surface["audience"])
		if e != null:
			t.eq(e["href"], "https://windrose.onlyworlds.com/?world=%s&element=%s" % [SIKELIA, ELEMENT], "its element's link (%s)" % surface["audience"])
		var world := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, surface)
		t.ok(world.ok and not ids.call(world).has("windrose"), "not on another world's menu (%s)" % surface["audience"])
		for type in OWTypes.slugs():
			var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": type, "id": ELEMENT}, surface)
			t.ok(r.ok and not ids.call(r).has("windrose"), "not on a %s's menu of another world (%s)" % [type, surface["audience"]])
	var here := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": SIKELIA}, {"audience": "public", "tool": "windrose"})
	var h: Variant = row.call(here, "windrose")
	t.ok(h != null and h["state"] == OWOpeners.YOU_ARE_HERE, "Windrose's own menu says You are here")
	t.done()

## The OnlyWorlds mapper (the list at aa00969) opens a world or any element: its element_types is null, so its element
## door is offered on every type's menu; it skips only map space (a Map, Pin or Marker as served), needs an account
## and opens a public world with none, so a visitor's row is live.
func test_the_baked_list_offers_the_mapper_on_every_element(t) -> void:
	var mapper = OWTools.ALL.filter(func(x): return x["id"] == "mapper")
	t.eq(mapper.size(), 1, "the mapper is a row of the baked list")
	if mapper.size() == 1:
		t.eq(mapper[0]["rung"], "listed", "listed")
		t.eq(mapper[0]["client"], "mapper", "its client")
		t.eq(mapper[0]["open"]["element_types"], null, "element_types is null: it opens every type")
		t.eq(mapper[0]["open"]["element_skips"], ["map_space"], "it skips map space")
		t.eq(mapper[0]["open"]["needs"], "account", "it needs an account")
		t.eq(mapper[0]["open"]["opens_public"], true, "it opens a public world with none")
	var row_of := func(r) -> Array: return r.rows.filter(func(x): return x["id"] == "mapper")
	for surface in [{"audience": "member", "signed_in": true}, {"audience": "public"}]:
		var world := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, surface)
		var w: Array = row_of.call(world)
		t.eq(w.size(), 1, "on a world's menu (%s)" % surface["audience"])
		if w.size() == 1:
			t.eq(w[0]["href"], "https://maps.onlyworlds.com/?world=" + WORLD, "the world's door (%s)" % surface["audience"])
			t.eq(w[0]["state"], null, "it opens now (%s)" % surface["audience"])
		for type in OWTypes.slugs():
			var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": type, "id": ELEMENT}, surface)
			t.ok(r.ok, "read: " + r.message)
			var e: Array = row_of.call(r)
			t.eq(e.size(), 1, "on a %s's menu (%s)" % [type, surface["audience"]])
			if e.size() == 1:
				t.eq(e[0]["href"], "https://maps.onlyworlds.com/?world=%s&type=%s&element=%s" % [WORLD, type, ELEMENT], "a %s's door" % type)
				t.eq(e[0]["state"], null, "a %s's row opens now (%s)" % [type, surface["audience"]])
	# Map space as served: a Map, Pin or Marker leaves it out; a Zone is content and keeps it.
	var member := {"audience": "member", "signed_in": true}
	for type in ["map", "pin", "marker", "zone"]:
		var served := {"id": ELEMENT, "type": type, "name": "A " + type}
		var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": type, "id": ELEMENT}, member, {"element": served})
		t.ok(r.ok, "read: " + r.message)
		t.eq(row_of.call(r).size(), 1 if type == "zone" else 0, "a served %s's menu" % type)
	t.done()

## OnlyWorlds Parlor (the list at 56f7b5c), a chat room inside a world: a world link and no element link, needs an
## account and opens no public world, so a visitor's row says it needs one; on an element of any type (it skips
## nothing) its row is the world's link, saying "Opens the world" to a member.
func test_the_baked_list_offers_the_parlor_on_a_world_and_on_an_element_as_the_world(t) -> void:
	var parlor = OWTools.ALL.filter(func(x): return x["id"] == "parlor")
	t.eq(parlor.size(), 1, "the Parlor is a row of the baked list")
	if parlor.size() == 1:
		t.eq(parlor[0]["name"], "OnlyWorlds Parlor", "its name")
		t.eq(parlor[0]["url"], "https://parlor.onlyworlds.com", "its address")
		t.eq(parlor[0]["rung"], "listed", "listed")
		t.eq(parlor[0]["client"], "parlor", "its client")
		t.eq(parlor[0]["open"]["world"], "https://parlor.onlyworlds.com/#/w/{world}", "its world link")
		t.eq(parlor[0]["open"]["element"], null, "no element link")
		t.eq(parlor[0]["open"]["needs"], "account", "it needs an account")
		t.eq(parlor[0]["open"]["element_skips"], [], "it skips nothing")
		t.eq(parlor[0]["open"]["element_types"], null, "element_types is null")
		t.eq(parlor[0]["open"]["opens_public"], false, "a public world still needs an account")
	var href := "https://parlor.onlyworlds.com/#/w/" + WORLD
	var row_of := func(r) -> Array: return r.rows.filter(func(x): return x["id"] == "parlor")
	var member := {"audience": "member", "signed_in": true}
	var visitor := {"audience": "public"}
	for pair in [[member, null], [visitor, OWOpeners.NEEDS_AN_ACCOUNT]]:
		var world := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, pair[0])
		var w: Array = row_of.call(world)
		t.eq(w.size(), 1, "on a world's menu (%s)" % pair[0]["audience"])
		if w.size() == 1:
			t.eq(w[0]["href"], href, "the world's link (%s)" % pair[0]["audience"])
			t.eq(w[0]["state"], pair[1], "a world's row (%s)" % pair[0]["audience"])
	for type in OWTypes.slugs():
		var address := {"form": "human", "world": WORLD, "type": type, "id": ELEMENT}
		for pair in [[member, OWOpeners.OPENS_THE_WORLD], [visitor, OWOpeners.NEEDS_AN_ACCOUNT]]:
			var r := OWOpeners.openers_for(OWTools.ALL, "element", address, pair[0])
			t.ok(r.ok, "read: " + r.message)
			var e: Array = row_of.call(r)
			t.eq(e.size(), 1, "on a %s's menu (%s)" % [type, pair[0]["audience"]])
			if e.size() == 1:
				t.eq(e[0]["href"], href, "a %s's row is the world's link" % type)
				t.eq(e[0]["state"], pair[1], "a %s's row (%s)" % [type, pair[0]["audience"]])
	t.done()

func test_the_baked_list_is_the_list_at_the_pinned_commit(t) -> void:
	t.eq(OWTools.COMMIT.length(), 40, "the pinned commit")
	t.eq(OWTools.SHA256.length(), 64, "the list's sha256")
	t.done()

func test_a_game_outside_a_browser_says_opens_in_your_browser(t) -> void:
	var tools := [{"id": "zephyr", "name": "Zephyr", "url": "https://zephyr.example", "client": "zephyr", "rung": "listed",
		"open": {"world": "https://zephyr.example/{world}", "element": null, "needs": "account"}}]
	var r := OWOpeners.openers_for(tools, "element", {"world": WORLD, "type": "character", "id": ELEMENT, "form": "human"},
		{"audience": "member", "signed_in": false, "browser": false})
	t.ok(r.ok, "read: " + r.message)
	t.eq(r.rows.size(), 2, "two rows")
	t.eq(r.rows[1]["state"], OWOpeners.OPENS_IN_YOUR_BROWSER, "the word")
	t.eq(r.rows[1]["href"], "https://zephyr.example/" + WORLD, "the world door")
	t.done()

func test_an_online_that_is_not_a_boolean_is_refused_by_name(t) -> void:
	for value in ["no", null, 0, 1, "false"]:
		var r := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, {"audience": "member", "online": value})
		t.ok(not r.ok and r.reason == "", "refused as a mistake: %s" % value)
		t.ok(r.message.contains("surface online is a boolean"), "named: %s gave %s" % [value, r.message])
	t.done()

func test_offline_the_baked_list_keeps_every_href_and_online_is_the_default(t) -> void:
	var address := {"form": "human", "world": WORLD}
	var online := OWOpeners.openers_for(OWTools.ALL, "world", address, {"audience": "member", "signed_in": true})
	var also := OWOpeners.openers_for(OWTools.ALL, "world", address, {"audience": "member", "signed_in": true, "online": true})
	var offline := OWOpeners.openers_for(OWTools.ALL, "world", address, {"audience": "member", "signed_in": true, "online": false})
	t.ok(online.ok and also.ok and offline.ok, "all read")
	t.eq(also.rows, online.rows, "online true is the default")
	t.eq(offline.rows.map(func(x): return x["href"]), online.rows.map(func(x): return x["href"]), "every href stays")
	for row in offline.rows:
		var href: String = row["href"]
		var web := href.to_lower().begins_with("http:") or href.to_lower().begins_with("https:")
		t.eq(row["state"], OWOpeners.NEEDS_A_CONNECTION if web else null, href)
	t.done()

func test_offline_the_scheme_is_read_in_any_case_and_a_link_with_no_scheme_is_no_web_address(t) -> void:
	var tools := []
	for door in ["HTTPS://loud.example/{world}", "Http://plain.example/{world}", "app://open/{world}"]:
		tools.append({"id": "t%d" % tools.size(), "name": "T", "url": "https://t.example", "client": null, "rung": "listed",
			"open": {"world": door, "element": null, "needs": null}})
	var r := OWOpeners.openers_for(tools, "world", {"form": "human", "world": WORLD}, {"audience": "member", "online": false})
	t.ok(r.ok, "read: " + r.message)
	var c := OWOpeners.NEEDS_A_CONNECTION
	t.eq(r.rows.map(func(x): return x["state"]), [c, c, c, null], "the site, HTTPS:, Http: say it; app:// does not")
	t.done()

func test_every_scheme_that_opens_no_app_is_refused_in_either_door_and_any_case(t) -> void:
	for scheme in ["javascript", "data", "vbscript", "file", "blob", "about"]:
		for spelled in [scheme, scheme.to_upper(), scheme.capitalize()]:
			for key in ["world", "element"]:
				var open := {"world": "https://skiff.example/{world}", "element": null, "needs": null}
				open[key] = "%s:x/{world}" % spelled
				var tools := [{"id": "skiff", "name": "Skiff", "url": "https://skiff.example", "client": "skiff", "rung": "listed", "open": open}]
				var r := OWOpeners.openers_for(tools, "world", {"form": "human", "world": WORLD}, {"audience": "member"})
				t.ok(not r.ok and r.reason == "", "refused as a mistake: %s open.%s" % [spelled, key])
				t.ok(r.message.contains("tool skiff: open.%s is a %s: link, which opens no app" % [key, scheme]), "named: " + r.message)
	t.done()

func test_a_template_must_begin_with_its_scheme_and_a_null_one_is_still_null(t) -> void:
	for bad in ["", "//bare.example/{world}", " https://skiff.example/{world}", "1app://x", "{world}"]:
		var open := {"world": bad, "element": null, "needs": null}
		var tools := [{"id": "skiff", "name": "Skiff", "url": "https://skiff.example", "client": "skiff", "rung": "listed", "open": open}]
		var r := OWOpeners.openers_for(tools, "world", {"form": "human", "world": WORLD}, {"audience": "member"})
		t.ok(not r.ok and r.reason == "" and r.message.contains("tool skiff: open.world begins with its scheme"), "refused: '%s' gave %s" % [bad, r.message])
	var none := [{"id": "skiff", "name": "Skiff", "url": "https://skiff.example", "client": "skiff", "rung": "listed",
		"open": {"world": "https://skiff.example/{world}", "element": null, "needs": null}}]
	var ok := OWOpeners.openers_for(none, "world", {"form": "human", "world": WORLD}, {"audience": "member"})
	t.ok(ok.ok and ok.rows.size() == 2, "a null element template is still null")
	t.done()

# -- element_skips beside the fixture ------------------------------------------------------------------

func test_the_baked_list_little_lens_skips_four_marks_atlas_and_lantern_none(t) -> void:
	var by_id := {}
	for row in OWTools.ALL:
		by_id[row["id"]] = row
	t.eq(by_id["little-lens"]["open"]["element_skips"], ["room", "hidden", "proposed", "map_space"], "Little Lens")
	t.eq(by_id["atlas"]["open"]["element_skips"], [], "Atlas")
	t.eq(by_id["lantern"]["open"]["element_skips"], [], "Lantern")
	var pin := {"id": ELEMENT, "type": "pin", "name": "A pin"}
	var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": "pin", "id": ELEMENT}, {"audience": "member"}, {"element": pin})
	t.ok(r.ok, "read: " + r.message)
	t.eq(r.rows.map(func(x): return x["id"]), ["onlyworlds", "atlas", "lantern", "parlor"], "a Pin's menu leaves Little Lens out (the Parlor skips nothing)")
	t.done()

func test_a_skip_outside_the_words_is_refused_even_without_an_element(t) -> void:
	for skips in [["private"], "hidden", [7]]:
		var tools := [{"id": "thorn", "name": "Thorn", "url": "https://thorn.example", "client": null, "rung": "listed",
			"open": {"world": "https://thorn.example/{world}", "element": "https://thorn.example/{world}/{id}", "needs": null, "element_skips": skips}}]
		var r := OWOpeners.openers_for(tools, "world", {"form": "human", "world": WORLD}, {"audience": "member"})
		t.ok(not r.ok and r.reason == "" and r.message.contains("tool thorn: open.element_skips"), "refused: %s gave %s" % [var_to_str(skips), r.message])
	t.done()

# -- element_types beside the fixture ------------------------------------------------------------------

## The fixture refuses an unknown word and an empty list; the reader also refuses a repeat, a word in another case, a
## word that is no string and a list that is no list, each by the key's name, as the npm SDK and the Python package do.
func test_element_types_outside_the_lists_format_is_refused_by_name_even_on_a_world(t) -> void:
	for types in [["character", "character"], ["Character"], [7], "character", {"character": true}, []]:
		var tools := [{"id": "lark", "name": "Lark", "url": "https://lark.example", "client": null, "rung": "listed",
			"open": {"world": "https://lark.example/{world}", "element": "https://lark.example/{world}/{id}", "needs": null, "element_types": types}}]
		var r := OWOpeners.openers_for(tools, "world", {"form": "human", "world": WORLD}, {"audience": "member"})
		t.ok(not r.ok and r.reason == "" and r.message.contains("tool lark: open.element_types is null or a non-empty list"),
			"refused: %s gave %s" % [var_to_str(types), r.message])
	t.done()

## The type is read from the address, not from an element given in the options, and a key the row lacks reads as null.
func test_element_types_reads_the_addresss_type_and_an_absent_key_opens_every_type(t) -> void:
	var tools := [
		{"id": "lark", "name": "Lark", "url": "https://lark.example", "client": null, "rung": "listed",
			"open": {"world": "https://lark.example/{world}", "element": "https://lark.example/{world}/{id}", "needs": null, "element_types": ["character"]}},
		{"id": "wren", "name": "Wren", "url": "https://wren.example", "client": null, "rung": "listed",
			"open": {"world": null, "element": "https://wren.example/{world}/{id}", "needs": null}},
	]
	var place := {"form": "human", "world": WORLD, "type": "location", "id": ELEMENT}
	var body := {"id": ELEMENT, "type": "character", "name": "Served as a Character"}
	var r := OWOpeners.openers_for(tools, "element", place, {"audience": "member"}, {"element": body})
	t.ok(r.ok, "read: " + r.message)
	t.eq(r.rows.map(func(x): return x["id"]), ["onlyworlds", "wren"], "a Location's menu: Lark's world door is not offered either")
	var world := OWOpeners.openers_for(tools, "world", {"form": "human", "world": WORLD}, {"audience": "member"})
	t.eq(world.rows.map(func(x): return x["id"]), ["onlyworlds", "lark"], "a world's menu reads no element types")
	t.done()

## A row's open.worlds offers it on a listed world alone, an element's menu and a public page alike, and a world id
## followed by a newline is no world id: the TypeScript reader's pattern ends at the string's end, as \z does and $
## does not in Godot's RegEx (PCRE2). Kills: a $-anchored pattern.
func test_worlds_offers_a_row_on_a_listed_world_only_and_an_id_with_a_trailing_newline_is_refused(t) -> void:
	var other := "0199c3a1-7b2e-7c3d-8e4f-5a6b7c8d9e3c"
	var kite := func(worlds: Variant) -> Array:
		return [{"id": "kite", "name": "Kite", "url": "https://kite.example", "client": null, "rung": "listed",
			"open": {"world": "https://kite.example/{world}", "element": "https://kite.example/{world}/{id}", "needs": null, "worlds": worlds}}]
	for audience in ["member", "public"]:
		var here := OWOpeners.openers_for(kite.call([WORLD]), "element", {"form": "human", "world": WORLD, "type": "character", "id": ELEMENT}, {"audience": audience})
		t.eq(here.rows.map(func(x): return x["id"]), ["onlyworlds", "kite"], "%s: an element of a listed world" % audience)
		var there := OWOpeners.openers_for(kite.call([WORLD]), "element", {"form": "human", "world": other, "type": "character", "id": ELEMENT}, {"audience": audience})
		t.eq(there.rows.map(func(x): return x["id"]), ["onlyworlds"], "%s: an element of another world" % audience)
	var newline := OWOpeners.openers_for(kite.call([WORLD + "\n"]), "world", {"form": "human", "world": WORLD}, {"audience": "member"})
	t.ok(not newline.ok and newline.reason == "" and newline.message.contains("tool kite: open.worlds is null or a non-empty list"),
		"a trailing newline refused: %s" % newline.message)
	t.done()

func test_options_that_are_not_a_dictionary_are_refused(t) -> void:
	var r := OWOpeners.openers_for(OWTools.ALL, "world", {"form": "human", "world": WORLD}, {"audience": "member"}, null)
	t.ok(not r.ok and r.message.contains("the options are a Dictionary"), "refused: " + r.message)
	t.done()

## The menu reads an element's marks as OWGraph.world_graph does: on every element of the lens fixture's worlds, a door
## that skips one word is left out exactly when the graph reader, asked about that element alone, says it carries that
## mark: room, hidden and proposed from a node's marks with every flag on, map space from the cut with that one flag
## off, a reading aid from the one kind no flag brings back. An element under the world's hidden list carries
## hidden: true, as the owner is served it. The npm SDK's openers-marks.test.mjs, ported.
func test_every_skip_word_leaves_a_door_out_exactly_when_the_graph_reads_that_mark(t) -> void:
	var lens: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(P.LENS))
	var door_id := func(word: String) -> String: return "skip-" + word.replace("_", "-")
	var tools := []
	for word in OWOpeners.ELEMENT_MARKS:
		tools.append({"id": door_id.call(word), "name": word, "url": "https://x.example", "client": null, "rung": "listed",
			"open": {"world": "https://x.example/#/w/{world}", "element": "https://x.example/#/w/{world}/e/{id}", "needs": null, "element_skips": [word]}})
	var all := {"rooms": true, "hidden": true, "proposed": true, "map_space": true}
	var no_map := {"rooms": true, "hidden": true, "proposed": true, "map_space": false}
	var owner := {"rung": "owner"}
	var n := 0
	var seen := {}
	var wrong := []
	for w in lens["worlds"].values():
		var hidden: Array = w.get("hidden", []) if w.get("hidden") is Array else []
		for raw in w["elements"]:
			var el: Dictionary = raw.duplicate(true)
			if hidden.has(el["id"]):
				el["hidden"] = true
			var full := OWGraph.world_graph({"elements": [el]}, owner, all)
			var want := {}
			if full.nodes.size() == 1:
				for m in full.nodes[0].get("marks", []):
					want[m] = true
			var less_map := OWGraph.world_graph({"elements": [el]}, owner, no_map)
			if full.nodes.size() == 1 and less_map.nodes.size() == 0 and less_map.cut.get("map_space") == 1:
				want["map_space"] = true
			if full.nodes.size() == 0 and full.cut.get("reading_aid") == 1:
				want["reading_aid"] = true
			seen.merge(want)
			var r := OWOpeners.openers_for(tools, "element", {"form": "human", "world": w["id"], "type": str(el["type"]).to_lower(), "id": el["id"]},
				{"audience": "member"}, {"element": el})
			if not r.ok:
				wrong.append("%s %s: refused, %s" % [w.get("name"), el.get("name"), r.message])
				continue
			for word in OWOpeners.ELEMENT_MARKS:
				var gone: bool = not r.rows.any(func(x): return x["id"] == door_id.call(word))
				if gone != want.has(word):
					wrong.append("%s %s %s: %s %s, the graph %s" % [w.get("name"), el["type"], el.get("name", el["id"]), word,
						"skipped" if gone else "kept", "marks it" if want.has(word) else "does not"])
			n += 1
	t.eq(wrong, [], "the menu and the graph agree")
	t.ok(n >= 100, "read %d elements" % n)
	var met: Array = seen.keys()
	met.sort()
	var words: Array = OWOpeners.ELEMENT_MARKS.duplicate()
	words.sort()
	t.eq(met, words, "every word met at least once")
	t.done()

## The address profile's rule for the same id at the openers' check: the address's id is read in either case and taken
## in lowercase, the given element's own id is read as written. An element held in lowercase is the address's element
## whatever the address's case; one held in upper case is one no address can name, whatever the address's case, so its
## menu has no rows (no refusal: it is no caller's mistake). Kills: the held id folded.
func test_the_elements_own_id_is_read_as_written_the_addresss_in_either_case(t) -> void:
	for cell in [[false, false, true], [false, true, true], [true, false, false], [true, true, false]]:
		var held: String = ELEMENT.to_upper() if cell[0] else ELEMENT
		var named: String = ELEMENT.to_upper() if cell[1] else ELEMENT
		var label := "element %s, address %s" % ["upper" if cell[0] else "lower", "upper" if cell[1] else "lower"]
		var r := OWOpeners.openers_for(OWTools.ALL, "element", {"form": "human", "world": WORLD, "type": "character", "id": named},
			{"audience": "member"}, {"element": {"id": held, "type": "character", "name": "The element"}})
		if cell[2]:
			t.ok(r.ok and not r.rows.is_empty(), label + ": the address's element, its rows")
		else:
			t.ok(r.ok, label + ": no refusal (got %s)" % r.message)
			t.eq(r.rows, [], label + ": no address names it, no rows")
	t.done()

## An element whose id differs from the address's by more than case is still refused; one held in upper case answers no
## rows only after every other check has run, so a mistake later in the call (a tools row that is not one, a template
## that opens no app) is still refused beside it. Kills: the empty answer returned at the element's check.
func test_an_element_held_in_upper_case_answers_no_rows_only_after_every_check(t) -> void:
	var address := {"form": "human", "world": WORLD, "type": "character", "id": ELEMENT}
	var other := "0199c3a1-7b2e-7c3d-8e4f-5a6b7c8d9e1b"
	for held in [other, other.to_upper(), "", 7]:
		var r := OWOpeners.openers_for(OWTools.ALL, "element", address, {"audience": "member"}, {"element": {"id": held, "type": "character"}})
		t.ok(not r.ok and r.message.contains("its id differs"), "%s: refused, its id differs (got %s)" % [var_to_str(held), r.message])
	var upper := {"element": {"id": ELEMENT.to_upper(), "type": "character"}}
	var bad_rows := [
		[{"id": "thorn", "name": "Thorn", "url": "https://thorn.example", "client": null, "rung": "listed",
			"open": {"world": "https://thorn.example/{world}", "element": null, "needs": "everyone"}}, "open.needs"],
		[{"id": "thorn", "name": "Thorn", "url": "https://thorn.example", "client": null, "rung": "listed",
			"open": {"world": "javascript:alert('{world}')", "element": null, "needs": null}}, "opens no app"],
		[{"id": "thorn", "name": "Thorn", "url": "https://thorn.example", "client": null, "rung": "listed",
			"open": {"world": "https://thorn.example/{world}", "element": "https://thorn.example/{id}", "needs": null, "element_skips": ["private"]}}, "open.element_skips"],
	]
	for bad in bad_rows:
		var tools: Array = OWTools.ALL.duplicate()
		tools.append(bad[0])
		var r := OWOpeners.openers_for(tools, "element", address, {"audience": "member"}, upper)
		t.ok(not r.ok and r.message.contains(bad[1]), "held upper beside a bad row: refused naming %s (got ok %s, %s)" % [bad[1], r.ok, r.message])
	var fine := OWOpeners.openers_for(OWTools.ALL, "element", address, {"audience": "member"}, upper)
	t.ok(fine.ok and fine.rows.is_empty(), "held upper, nothing else wrong: no rows")
	t.done()
