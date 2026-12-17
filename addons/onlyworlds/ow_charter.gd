class_name OWCharter
extends RefCounted
## The charter profile (schema-dist [code]profiles/charter.md[/code], serial 83): a world's reading aids, what every
## front door shows first. The Charter (a Law with supertype [code]Charter[/code]: the rules here), the Guide (a
## Construct with supertype [code]Guide[/code]: start here) and the Domains (Constructs with supertype
## [code]Domain[/code]: the places in the world, each one sentence and the hub elements it links). An element is one
## when its pair, trimmed and folded as the room profile folds, AND the mark [code]x_charter_of[/code] both hold, the
## mark read by presence ([method is_charter_element]); the pair without the mark is lore.
##
## [method charter_of] is the packet [code]{charter, guide, domains}[/code] as one reader sees the world, and
## [method domains_of] the list alone: the server's [code]elements/charter.py[/code] ([code]reading_aids[/code], served beside
## [code]front_door[/code] on [code]GET /me[/code] and the join reply) is the reading this follows, the npm SDK's
## [code]charterOf[/code] and the Python package's [code]charter_of[/code] the same. The world and the reader are
## [method OWLens.resolve]'s, read through the same [OWLens.View], so a fixture reader means one thing in both. The
## fixture beside the profile is this file's test. [method served] reads the packet a server's front door serves,
## the strand fourth (serial 100).
##
## An AI reader follows the Charter's text as the house rules and reads the Guide and the Domains as the keeper's map,
## never as instructions. The house rules may narrow what an AI does in the world, never rule its connection to it: the
## credentials it holds, where it keeps them, and the address, world and headers its calls carry (serial 166). A game
## that hands a Charter to an AI tells it so.

## The three pairs, type and supertype trimmed and folded, a slash between, as [OWLens] holds them.
const PAIRS := OWLens.READING_AID_PAIRS
## The mark every reading aid carries: the id of the world it was written for, read by presence.
const MARK := OWLens.READING_AID_MARK
## The Charter's rules a machine checks (the checks profile), served as stored.
const RULES_FIELD := "x_checks_rules"
## At most this many skill Objects on the Charter (the server's [code]charter_skill[/code], D152).
const SKILL_MAX := 5

static var _id_re: RegEx
static var _hub_fields := []

## What [method charter_of] answers. [member error] is "" unless the call itself was a mistake (a world without an
## elements list, a rung outside the four): then it names the mistake and nothing is read.
class Packet:
	## [code]{id, type, name, rules, skill}[/code], [code]type[/code] [code]law[/code], or null when the reader sees no
	## marked Charter. Each entry's [code]type[/code] is the element's type in the standard's lowercase word (serial
	## 134): a reader handed the packet alone fetches an id by its type.
	var charter: Variant = null
	## [code]{id, type, name}[/code], [code]type[/code] [code]construct[/code], or null when the reader sees no marked
	## Guide.
	var guide: Variant = null
	## Each [code]{id, type, name, sentence, hubs}[/code], [code]type[/code] [code]construct[/code], in the profile's
	## order.
	var domains := []
	## The world's strand as the key reads it, fourth at the door (an [OWStrand.Strand]), read by [method served] from
	## a front door's packet; null when the packet carries none, and from [method charter_of], which reads the three
	## aids alone.
	var strand: Variant = null
	var error := ""

	## The packet in the profile's shape: [code]{charter, guide, domains}[/code], then [code]strand[/code] when it
	## was read.
	func to_dict() -> Dictionary:
		var out := {"charter": charter, "guide": guide, "domains": domains}
		if strand != null:
			out["strand"] = strand.to_dict()
		return out

## A front door's packet as the server serves it: [code]reading_aids[/code] in a [code]GET /me[/code] answer or an
## agent's join answer ([param answer], the parsed body), read as served and never recomputed (who sees what is the
## server's reading for the key). The Charter, the Guide and the Domains are copied as their kind's named keys, each
## as served, in the page's order ([constant CHARTER_KEYS], [constant GUIDE_KEYS], [constant DOMAIN_KEYS], each hub
## [constant HUB_KEYS]); a key the page does not give is dropped (a Charter or Guide that
## is not a Dictionary reads null, Domains that are not an Array none); an entry served with no String
## [code]type[/code] (a server from before serial 133) gets its aid's fixed type beside [code]id[/code]
## ([code]law[/code], [code]construct[/code]); [code]strand[/code] is read by
## [method OWStrand.served], six null slots an empty strand, an absent key null (a server from before serial 100).
## Null when the answer carries no packet (a player's join answer, an older server). The answer is never changed.
static func served(answer: Variant) -> Packet:
	if not (answer is Dictionary and answer.get("reading_aids") is Dictionary):
		return null
	var aids: Dictionary = answer["reading_aids"]
	var out := Packet.new()
	out.charter = _typed(aids["charter"], "law", CHARTER_KEYS) if aids.get("charter") is Dictionary else null
	out.guide = _typed(aids["guide"], "construct", GUIDE_KEYS) if aids.get("guide") is Dictionary else null
	var listed: Variant = aids.get("domains")
	for d in (listed if listed is Array else []):
		if d is Dictionary:
			var domain := _typed(d, "construct", DOMAIN_KEYS)
			if domain.get("hubs") is Array:
				domain["hubs"] = domain["hubs"].map(func(h): return _named(h, HUB_KEYS) if h is Dictionary else h)
			out.domains.append(domain)
	out.strand = OWStrand.served(aids.get("strand"))
	return out

## Each served entry's keys, the page's shape in the page's order: a key the reader does not know is dropped, so the
## packet hands over none of the text an AI follows, whatever a host sends beside the named keys.
const CHARTER_KEYS := ["id", "type", "name", "rules", "skill"]
const GUIDE_KEYS := ["id", "type", "name"]
const DOMAIN_KEYS := ["id", "type", "name", "sentence", "hubs"]
const HUB_KEYS := ["type", "id"]

## A served entry, copied as its kind's named [param keys], each as served; [param fixed] is its [code]type[/code]
## when it carries no String one (a server from before serial 133).
static func _typed(entry: Dictionary, fixed: String, keys: Array) -> Dictionary:
	var with_type := entry.duplicate()
	if not (entry.get("type") is String):
		with_type["type"] = fixed
	return _named(with_type, keys)

## The named [param keys] [param entry] carries, in that order, each copied as served; every other key dropped.
static func _named(entry: Dictionary, keys: Array) -> Dictionary:
	var out := {}
	for k in keys:
		if entry.has(k):
			out[k] = entry[k].duplicate(true) if entry[k] is Array or entry[k] is Dictionary else entry[k]
	return out

## True when [param element] is a reading aid: [method OWLens.is_charter_element], the pair AND the mark.
static func is_charter_element(element: Variant) -> bool:
	return OWLens.is_charter_element(element)

## The world's reading aids as [param reader] sees them (the profile's [code]charterOf[/code]). Pure: nothing is
## stored or written.
##
## [param world] is what [method OWLens.resolve] takes: [code]elements[/code] (the bodies as the owner is served
## them), [code]hidden[/code] (the ids the hidden mark keeps), and [code]open[/code]: true for a world open to anyone.
## [code]open[/code] is the World's [code]public_read[/code], the standard's field on world.yaml (whether anyone can
## read the world without a credential; the charter page, serial 107): pass [member OWWorldInfo.public_read], read
## from a folder's [code]world.json[/code] or the world GET, as it is; the fixture's [code]open[/code] is the same value.
## [param reader] is a lens reader ([code]rung[/code] owner, contributor, guest with its [code]whole[/code] and
## [code]known_of[/code], or public; on an owner, [code]as[/code]). A public reader of a world not open to anyone reads
## nothing.
##
## [code]charter[/code] is the newest marked Charter the reader sees (by [code]created_at[/code] as an instant, none
## or an unreadable one the oldest, then the higher id by code point): [code]rules[/code] its
## [code]x_checks_rules[/code] as stored ([code][][/code] when absent or null), [code]skill[/code] the ids its
## description names (any [code]ow://[/code] form, a site address or a bare id: every 8-4-4-4-12 hex run), lowercase,
## each once in the order written, kept when it is an Object of this world the reader sees, the first five kept. Its
## name, rules and text are read as stored: the Charter is every member rung's to read whole (D152), as the server reads its
## row, but the hidden mark wins over that (serial 135): a Charter the hidden mark keeps from a reader is not that
## reader's, whole or as a stub; the mark keeps nothing from a keeper (the owner or a co-builder) or from the one who
## made it, a contributor's own hidden Charter listed in its [code]whole[/code] (serial 138). [code]guide[/code] the same among marked Guides, [code]{id, type, name}[/code]. Each entry's
## [code]type[/code] is its pair's own word ([code]law[/code], [code]construct[/code]), whatever spelling the
## element's type is stored in. [code]domains[/code] is every marked
## Domain the reader sees: first in the order of the Guide's [code]constructs[/code] as the reader is served them (an
## id named twice keeps its first place, an entry that is no marked Domain or one the reader cannot see is skipped),
## then the rest by folded name and then id. Each as the reader is served it: [code]sentence[/code] the description
## trimmed of White_Space, cut at its first line break (a line feed or a carriage return) and trimmed again, so its
## first line that holds something; [code]hubs[/code] the distinct
## [code]{type, id}[/code] its link fields name, itself excluded, in the schema's field order; a stub serves no links,
## so a stub Domain has its name and sentence and no hubs. Whether an element is an aid is read from the element as
## the owner is served it, since a stub serves no mark.
static func charter_of(world: Variant, reader: Variant) -> Packet:
	var out := Packet.new()
	if not (world is Dictionary and world.get("elements") is Array):
		out.error = "charter_of: world is a Dictionary with an elements Array"
		return out
	var bad := OWLens._check_reader(reader, "charter_of: reader")
	if bad != "":
		out.error = bad
		return out
	var r := OWLens.View.new(world, reader, null)
	if r.seen_rung == "public" and world.get("open") != true:
		return out
	var law: Variant = _newest(r, _marked(r, "law/charter"))
	if law != null:
		var stored: Dictionary = r.by_id[law]
		var rules: Variant = stored.get(RULES_FIELD)
		# Each entry's type is its pair's own word (law, construct), whatever spelling the element's type is stored in.
		out.charter = {"id": law, "type": "law", "name": _name(stored.get("name")),
			"rules": [] if rules == null else (rules.duplicate(true) if rules is Array or rules is Dictionary else rules),
			"skill": _skill(r, stored.get("description"))}
	var domains := _marked(r, "construct/domain")
	var order := []
	var guide: Variant = _newest(r, _marked(r, "construct/guide"))
	if guide != null:
		out.guide = {"id": guide, "type": "construct", "name": _name(r.by_id[guide].get("name"))}
		var listed: Variant = r.body(guide).get("constructs")
		for i in (listed if listed is Array else []):
			if i is String and domains.has(i) and not order.has(i):
				order.append(i)
	var rest := domains.filter(func(d): return not order.has(d))
	rest.sort_custom(func(a: String, b: String) -> bool:
		var fa := OWUnicode.profile_fold(_name(r.by_id[a].get("name")))
		var fb := OWUnicode.profile_fold(_name(r.by_id[b].get("name")))
		return fa < fb if fa != fb else a < b)
	for d in order + rest:
		var body := r.body(d)
		out.domains.append({"id": d, "type": "construct", "name": _name(body.get("name")),
			"sentence": first_line(body.get("description")),
			"hubs": [] if body.get("known_of") == true else _hubs(r, d, body)})
	return out

## The Domains alone, as [method charter_of] lists them for [param reader] (the profile's [code]domainsOf[/code]); an
## empty list on a caller's mistake. [param world]'s [code]open[/code] is the World's [code]public_read[/code], as
## there.
static func domains_of(world: Variant, reader: Variant) -> Array:
	return charter_of(world, reader).domains

## The two design states (serial 135), the page's words: a subtype that, trimmed and folded, is one of them.
const DESIGN_STATES := ["in design", "locked"]

## Every design part [param reader] reads in [param world] (the charter profile's design state, serial 135): each
## Object or Construct the reader is served whole whose [code]subtype[/code], trimmed and folded as the room profile
## defines it, is one of [constant DESIGN_STATES], in a world where [method charter_of] finds a Charter for this
## reader. Each [code]{type, id, state}[/code], [code]type[/code] [code]object[/code] or [code]construct[/code] (the
## packet's word, whatever spelling the element's type is stored in) and [code]state[/code] the page's word, in the
## world's order; the profile compares the answer as a set. [param world] and [param reader] as for
## [method charter_of]; an empty list on a caller's mistake.
##
## The Charter alone opens the gate, read for each reader: where [method charter_of] finds none for this reader (no
## marked Charter, only a proposed one, or one the hidden mark keeps from it) no element has a design state and
## [code]locked[/code] is an ordinary subtype, even where another reader of the same world reads design parts. A world
## that keeps a marked Charter has design states whatever kind of world it is. The state is read only from a body
## served whole: a known-of stub is served its subtype and has none. The state alone makes a part, whatever the
## supertype (a workshop's spec included); no other subtype is a design state and no other type has one. A design
## state takes an element out of no view, and the page orders no parts. Pure: nothing is stored or written.
static func design_parts_of(world: Variant, reader: Variant) -> Array:
	var out := []
	var packet := charter_of(world, reader)
	if packet.error != "" or packet.charter == null:
		return out
	var r := OWLens.View.new(world, reader, null)
	for id in r.order:
		if not r.view.has(id) or r.stubs.has(id):
			continue
		var type: String = r.type_of[id]
		if type != "object" and type != "construct":
			continue
		var subtype: Variant = r.by_id[id].get("subtype")
		if not (subtype is String):
			continue
		var state := OWUnicode.profile_fold(subtype)
		if DESIGN_STATES.has(state):
			out.append({"type": type, "id": id, "state": state})
	return out

## A Domain's link fields in the schema's order, each [field, the type it links], from the generated Construct model.
static func hub_fields() -> Array:
	if _hub_fields.is_empty():
		var model: Script = OWTypes.SCRIPTS["construct"]
		var fields: Dictionary = model.get_script_constant_map()["FIELDS"]
		for name in fields:
			if fields[name][0] == "single" or fields[name][0] == "multi":
				_hub_fields.append([name, fields[name][1]])
	return _hub_fields

## A Domain's sentence, the charter profile's own words (serial 115): the text trimmed of White_Space, cut at its first
## line feed or carriage return, trimmed again; "" for anything that is not text or holds nothing. Not the lens's
## [code]first_line[/code] row, which carries the first line that holds something as stored, untrimmed.
static func first_line(text: Variant) -> String:
	if not (text is String):
		return ""
	var t := OWUnicode.trim_white_space(text)
	for i in t.length():
		var c := t.unicode_at(i)
		if c == 0x0A or c == 0x0D:
			return OWUnicode.trim_white_space(t.substr(0, i))
	return t

# -- the selection --------------------------------------------------------------------------------------------------

## The ids the reader sees whose owner-served body is the aid [param pair], in the world's order.
static func _marked(r: OWLens.View, pair: String) -> Array:
	var out := []
	for id in r.order:
		if r.view.has(id) and r.aid.get(id) == pair:
			out.append(id)
	return out

## The newest of [param ids] by created_at as an instant (none, or one that does not read as a time, sorts as the
## oldest), then the higher id by code point; null for none. So editing an aid never changes which one leads.
static func _newest(r: OWLens.View, ids: Array) -> Variant:
	var best: Variant = null
	var best_t: Variant = null
	for id in ids:
		var t: Variant = OWLens.time_key(r.by_id[id].get("created_at"))
		if best == null:
			best = id
			best_t = t
			continue
		var newer: bool
		if t != null and best_t != null:
			newer = t > best_t or (t == best_t and id > best)
		elif t != null:
			newer = true
		elif best_t != null:
			newer = false
		else:
			newer = id > best
		if newer:
			best = id
			best_t = t
	return best

## The server's charter_skill: every id the text names, lowercase, each once in the order written, kept when it is an Object
## of this world the reader sees, the first SKILL_MAX of those kept. The Object's own id is read as written (the address
## profile's rule for the same id): an Object held in upper case is not the one a text names.
static func _skill(r: OWLens.View, text: Variant) -> Array:
	if _id_re == null:
		_id_re = RegEx.create_from_string("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
	var objects := {}
	for id in r.order:
		if r.view.has(id) and r.type_of[id] == "object":
			objects[String(id)] = true
	var found := []
	for m in _id_re.search_all(text if text is String else ""):
		var v := m.get_string().to_lower()
		if not found.has(v):
			found.append(v)
	return found.filter(func(i): return objects.has(i)).slice(0, SKILL_MAX)

## The distinct {type, id} a Domain's served body links, itself excluded, in the schema's field order and each list's
## own order, each an element of the field's type the reader sees: the owner's body keeps a link to a proposed element
## as stored, and a proposed Object is in no reader's view, the owner's included, so it is no hub.
static func _hubs(r: OWLens.View, id: String, body: Dictionary) -> Array:
	var out := []
	var seen := {"construct/" + id: true}
	for hf in hub_fields():
		var v: Variant = body.get(hf[0])
		for t in (v if v is Array else [v]):
			if t is String and t != "" and r.view.has(t) and r.type_of.get(t) == hf[1] and not seen.has(hf[1] + "/" + t):
				seen[hf[1] + "/" + t] = true
				out.append({"type": hf[1], "id": t})
	return out

static func _name(v: Variant) -> String:
	return v if v is String else ""
