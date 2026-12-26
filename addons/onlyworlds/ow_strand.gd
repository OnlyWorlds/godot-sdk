class_name OWStrand
extends RefCounted
## The strand profile (schema-dist [code]profiles/strand.md[/code]): what a world is about, in miniature: a story or
## something that happened, a Character and a Location. The World's mark [code]x_strand[/code] names them, and its member
## [code]character[/code] tells which of two forms it is. With it, null included, a strand of three: each slot is what a
## person chose, and how the three belong together is read off the links as [member Strand.ties]. Without it the older
## strand of five: a story, one of its [code]events[/code] and one of that Event's [code]locations[/code], the story's
## [code]protagonist[/code], and where that Character is now.
##
## [method strand_of] answers the slots as one reader sees the world: the server's [code]elements/strand.py[/code]
## ([code]strand_of[/code]) is the reading this follows, the npm SDK's [code]strandOf[/code] and the Python package's
## [code]strand_of[/code] the same. The world and the reader are [method OWLens.resolve]'s, read through the same
## [OWLens.View], never a second copy of who sees what. The fixture beside the profile is this file's test.

## The World's field that carries the mark.
const MARK := "x_strand"
## The members of the older form, a strand of five, in the profile's order; only [code]narrative[/code] is required.
const MEMBERS := ["narrative", "event", "location"]
## The members of a strand of three, in the profile's order: a story or an Event, a Character and a Location, at least one
## of them set. A mark is one when it has the member [code]character[/code], null included.
const MEMBERS_OF_THREE := ["narrative", "event", "character", "location"]
## A strand of three's rows: every link field the standard has between its kinds, in the profile's order:
## [code][from, field, to, many][/code], [code]many[/code] a list.
const TIES := [
	["narrative", "protagonist", "character", false],
	["narrative", "antagonist", "character", false],
	["narrative", "narrator", "character", false],
	["narrative", "characters", "character", true],
	["event", "characters", "character", true],
	["character", "location", "location", false],
	["character", "birthplace", "location", false],
	["location", "founders", "character", true],
	["narrative", "locations", "location", true],
	["event", "locations", "location", true],
]

## What [method strand_of] answers. Each filled slot is [code]{id, type, name}[/code], [code]type[/code] the kind the
## slot holds in the standard's lowercase word ([code]now[/code] a [code]location[/code]; serial 133: a reader handed
## the strand alone fetches an id by its type), an empty one null. [member error] is
## "" unless the call itself was a mistake (a world without an elements list, a rung outside the four): then it names
## the mistake and nothing is read.
class Strand:
	## The story: the Narrative the mark names.
	var narrative: Variant = null
	## The happening: the Event the mark names; in a strand of five, when it is in the story's [code]events[/code].
	var event: Variant = null
	## The Location the mark names; in a strand of five, when it is in the event's [code]locations[/code].
	var location: Variant = null
	## The Character the mark names; in a strand of five, the story's [code]protagonist[/code].
	var character: Variant = null
	## Where that Character is now: their [code]location[/code].
	var now: Variant = null
	## True when [member now] and [member location] are both filled with one id, false when with two, null otherwise.
	var same: Variant = null
	## How the filled slots of a strand of three belong together, one [code]{from, field, to}[/code] for each link from one
	## to another ([code]from[/code] and [code]to[/code] their ids), in the profile's order, an empty Array when there is
	## none. Null on a strand of five and on an empty strand: that tells the two forms apart in the answer alone.
	var ties: Variant = null
	var error := ""

	## The strand in the profile's shape, [code]ties[/code] on a strand of three alone.
	func to_dict() -> Dictionary:
		var out := {"narrative": narrative, "event": event, "location": location, "character": character, "now": now,
			"same": same}
		if ties != null:
			out["ties"] = ties
		return out

## The world's strand as [param reader] sees it (the profile's [code]strandOf[/code]). Pure: nothing is stored or
## written.
##
## [param world] is what [method OWLens.resolve] takes, with the World's [code]x_strand[/code] beside it:
## [code]elements[/code] (the bodies as the owner is served them), [code]hidden[/code] (the ids the hidden mark keeps),
## [code]open[/code]: true for a world open to anyone, and the mark. [param reader] is a lens reader ([code]rung[/code]
## owner, contributor, guest with its [code]whole[/code] and [code]known_of[/code], or public; on an owner,
## [code]as[/code]). A public reader of a world not open to anyone reads nothing.
##
## A mark with the member [code]character[/code], null included, is a strand of three: [code]narrative[/code],
## [code]event[/code], [code]character[/code] and [code]location[/code] are the elements it names, each when it is of its
## kind and in the reader's view. No link is asked for, so a Character a person chose stands there whoever the story's
## [code]protagonist[/code] is. With a story and an Event both named, the story is read and [code]event[/code] is empty.
## [code]ties[/code] says how the filled slots belong together; an answer with no slot filled has none.
##
## Any other mark is a strand of five, the older form, and hangs off its story: with none in the reader's view every slot
## is empty. [code]event[/code] is filled when it is in the story's [code]events[/code] as the reader is served them,
## [code]location[/code] when it is in that Event's [code]locations[/code], empty when the Event is, and
## [code]character[/code] is the story's [code]protagonist[/code].
##
## In both, [code]now[/code] is the Character's [code]location[/code] when it is a Location in the reader's view, empty
## when the Character is. A slot holds only its own kind, a list is read for membership and never its order, and no slot
## is filled from another. Each slot's links are read from the body the reader is served, so an element known only as a
## stub fills its own slot and is the [code]from[/code] of no tie.
##
## A member of the mark is a non-empty String id, null or absent, and null or absent reads as unset. A strand of three
## names at least one; a strand of five names its story. Any other shape is no mark, and the strand is empty: a bare
## string, an empty string, a number or a Dictionary for a member. An id that names no element in the reader's view is an
## empty slot: there is no id-format test here (a malformed id is the doctor's to name). A multi-link that is not a list
## lists nothing, and a slot whose element has no name reads "", never null.
static func strand_of(world: Variant, reader: Variant) -> Strand:
	var out := Strand.new()
	if not (world is Dictionary and world.get("elements") is Array):
		out.error = "strand_of: world is a Dictionary with an elements Array"
		return out
	var bad := OWLens._check_reader(reader, "strand_of: reader")
	if bad != "":
		out.error = bad
		return out
	var mark: Variant = world.get(MARK)
	if not mark is Dictionary:
		return out
	var three: bool = mark.has("character")
	var first: Variant = mark.get("narrative")
	var happening: Variant = mark.get("event")
	var then: Variant = mark.get("location")
	if not (_member_ok(first) and _member_ok(happening) and _member_ok(then)):
		return out
	if not _member_ok(mark.get("character")) if three else first == null:
		return out
	var r := OWLens.View.new(world, reader, null)
	if r.seen_rung == "public" and world.get("open") != true:
		return out
	if three:
		# One opener: with both named the story is read and the Event is not, whether the story is in view or not.
		return _of_three(r, out, {"narrative": first, "event": happening if first == null else null,
			"character": mark["character"], "location": then})
	var story: String = first
	if not _seen(r, story, "narrative"):
		return out
	out.narrative = _slot(r, story, "narrative")
	if _seen(r, happening, "event") and _listed(r, story, "events", happening):
		out.event = _slot(r, happening, "event")
		if _seen(r, then, "location") and _listed(r, happening, "locations", then):
			out.location = _slot(r, then, "location")
	var hero: Variant = r.body(story).get("protagonist")
	if _seen(r, hero, "character"):
		out.character = _slot(r, hero, "character")
		_now(r, out, hero)
	return out

## A strand of three: each slot the element the mark names, and how they belong together.
static func _of_three(r: OWLens.View, out: Strand, named: Dictionary) -> Strand:
	var ids := {}
	for kind in named:
		if _seen(r, named[kind], kind):
			ids[kind] = named[kind]
			out.set(kind, _slot(r, named[kind], kind))
	if ids.is_empty():
		return out # one answer for every reader who sees nothing of it: no ties either
	if ids.has("character"):
		_now(r, out, ids["character"])
	out.ties = []
	for row in TIES:
		if not (ids.has(row[0]) and ids.has(row[2])):
			continue
		var from: String = ids[row[0]]
		var to: String = ids[row[2]]
		var v: Variant = r.body(from).get(row[1])
		if _listed(r, from, row[1], to) if row[3] else (v is String and v == to):
			out.ties.append({"from": from, "field": row[1], "to": to})
	return out

## Where the Character of that id is now, and whether that is the strand's Location.
static func _now(r: OWLens.View, out: Strand, id: String) -> void:
	var where: Variant = r.body(id).get("location")
	if _seen(r, where, "location"):
		out.now = _slot(r, where, "location")
	if out.now != null and out.location != null:
		out.same = out.now["id"] == out.location["id"]

## The strand as a server serves it ([code]reading_aids.strand[/code] on [code]GET /me[/code] and an agent's join
## reply, read by [method OWCharter.served]): read as served, never recomputed. A slot is [code]{id, type, name}[/code]
## or null (one that is not a Dictionary with a String [code]id[/code] reads empty, a name that is not a String "", a
## slot with no String [code]type[/code], as a server from before serial 133 serves it, the kind the slot holds), and
## [code]same[/code] a bool or null, and [code]ties[/code] the served list, null when there is none (a strand of five, an
## empty one, a server from before serial 175), an entry without its three Strings left out. Null when [param slots] is not a Dictionary (the key absent).
static func served(slots: Variant) -> Strand:
	if not slots is Dictionary:
		return null
	var out := Strand.new()
	out.narrative = _served_slot(slots.get("narrative"), "narrative")
	out.event = _served_slot(slots.get("event"), "event")
	out.location = _served_slot(slots.get("location"), "location")
	out.character = _served_slot(slots.get("character"), "character")
	out.now = _served_slot(slots.get("now"), "location")
	var same: Variant = slots.get("same")
	out.same = same if same is bool else null
	var ties: Variant = slots.get("ties")
	if ties is Array:
		out.ties = []
		for tie in ties:
			if tie is Dictionary and tie.get("from") is String and tie.get("field") is String and tie.get("to") is String:
				out.ties.append({"from": tie["from"], "field": tie["field"], "to": tie["to"]})
	return out

static func _served_slot(v: Variant, kind: String) -> Variant:
	if not (v is Dictionary and v.get("id") is String):
		return null
	var type: Variant = v.get("type")
	var name: Variant = v.get("name")
	return {"id": v["id"], "type": type if type is String else kind, "name": name if name is String else ""}

## One member of the mark: a non-empty String is an id, null or absent is unset; anything else (an empty
## string, a number, a Dictionary) makes the whole value no mark.
static func _member_ok(v: Variant) -> bool:
	return v == null or (v is String and v != "")

## True when [param id] is an element of [param kind] in the reader's view: a slot holds only its own kind.
static func _seen(r: OWLens.View, id: Variant, kind: String) -> bool:
	return id is String and r.view.has(id) and r.type_of.get(id) == kind

## A filled slot: its type the slot's kind word, never the stored spelling (serial 133; [method _seen] matched the
## type trimmed and folded), its name as the reader is served it ("" when it has none).
static func _slot(r: OWLens.View, id: String, kind: String) -> Dictionary:
	var name: Variant = r.body(id).get("name")
	return {"id": id, "type": kind, "name": name if name is String else ""}

## True when the body [param holder] is served lists [param id] in [param field]: membership, never position.
static func _listed(r: OWLens.View, holder: String, field: String, id: String) -> bool:
	var v: Variant = r.body(holder).get(field)
	return v is Array and v.has(id)
