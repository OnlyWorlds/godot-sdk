class_name OWClient
extends RefCounted
## A thin client for the OnlyWorlds v2 API (onlyworlds.com): reads a world over the network into the SDK's own
## element models, and writes its elements back. Deliberately thin: no cache, no sync state, no retry. What it holds is
## the wire's contract: which header carries which credential, where the PIN goes and where it never goes, what a key
## may send at all (refused here, nothing sent, rather than a 401 from the server), opaque cursors, the cursor walk driven by
## [code]has_more[/code], a write's body cleaned of what the server refuses, client-minted ids, and the server's error envelope as
## an [OWApiError].
##
## [codeblock]
## var client := OWClient.new({"api_key": "ow_r_...", "api_pin": ""})   # client.error: "" when built
## var r := await client.list_all("character")
## if not r.ok:
##     push_error(str(r.error))                                         # OnlyWorlds API 401 [invalid_credentials]: ...
##     return
## for c: OWCharacter in r.value:
##     print(c.name)
## var reader := OWClient.new({"world": world_id})                     # no key: a public world, as the public reads it
## [/codeblock]
##
## Every call returns through [code]await[/code] and answers a [Reply]: [member Reply.value] on success, else
## [member Reply.error]. The credential rules are the Unity SDK's [code]OWClient[/code] and the TypeScript SDK's
## [code]OwV2Client[/code], one rule: a world key ([code]ow_w_[/code], [code]ow_r_[/code], a 10-digit legacy key) is
## sent as [code]API-Key[/code], its PIN as [code]API-Pin[/code] only on [code]GET /me[/code] among the reads (the server
## verifies a PIN wherever it is sent, at a cost) and on every request of a legacy key; an account token
## ([code]ow_a_[/code]) as a Bearer, never with the PIN, and only on the reads that name a world with
## [code]world=[/code] (set [code]world[/code] in the config), the roster, the change feed and its own
## [code]/account[/code] routes (a token from Sign in with OnlyWorlds, [OWSignIn], is refused the roster: it reads
## worlds only); no key at all reads a public world the same way. The health pulse carries no credential. The writes
## ([method create], [method upsert], [method patch], [method delete], [method edit_links], [method bulk]) go with the
## PIN, [code]X-OW-Client[/code] (the config's [code]client[/code]) and, on a client the config declares an agent,
## [code]X-OW-Agent[/code], as do [method propose], [method accept_proposal] and [method review_new_element]; an
## account token and a keyless client write nothing. The world's own settings ([method patch_world]) go with the PIN
## alone. A proposed change waits beside an element for a keeper:
## [method propose], the
## queue ([method list_proposals], [method world_proposals]) and its decisions ([method accept_proposal],
## [method decline_proposal], [method withdraw_proposal], [method review_new_element]), each row an [OWProposal].
## Images ([method upload_image], [method remove_image]) and files on elements ([method upload_file],
## [method list_files], [method world_files], [method file_download_link], [method remove_file]) go in two steps: a
## ticket from the API with the key and PIN, then the bytes to the upload host the ticket names, with the ticket alone.
## What one Character knows, for a character that speaks only from that: [method draught]. A route with no call of its
## own here: [method request], on the same rules. Mirrors the TypeScript SDK's [code]OwV2Client[/code].
##
## [codeblock]
## var writer := OWClient.new({"api_key": "ow_w_...", "api_pin": "your-pin", "client": "my-game"})
## var made := await writer.create("character", {"name": "Ana"})            # the id minted here, a UUIDv7
## var r := await writer.patch("character", made.value.id, {"level": 4}, {"if_match": seq})
## if r.error and r.error.is_precondition_failed():
##     print(r.error.current())                                             # someone wrote first: the element now
## await writer.edit_links("character", made.value.id, "friends", {"add": [bo_id]})
## [/codeblock]

const DEFAULT_BASE_URL := "https://www.onlyworlds.com/api/v2"
## The name sent as [code]X-OW-Client[/code] on element writes and the two tickets when the config gives none.
const DEFAULT_CLIENT_NAME := "godot-sdk"
## Keys an element write leaves out: the server's own (it refuses them, a 422, or names them itself: [code]world[/code]
## from the key) and the platform's three marks ([code]known_of[/code], [code]hidden[/code],
## [code]x_served_trimmed[/code]; schema-dist's [code]server_fields.json[/code], list [code]marks[/code]): a mark is the
## platform's word about a copy it served, never a person's value, and the server answers a write that carries
## [code]x_served_trimmed[/code] 422, naming the key. [code]hidden[/code] is the one a create takes
## ([method create], [method upsert], [method bulk] keep it). A blacklist that must never become a whitelist:
## extension keys ([code]x_*[/code]) pass through every write untouched, and a mark is not an extension whatever its
## prefix. The field a mark names ([code]characters[/code], [code]narrator[/code]) stays, and [code]left_out_seal[/code]
## goes back as served. The Unity SDK's [code]OWPayload.ReadOnlyFields[/code], the TypeScript SDK's
## [code]READ_ONLY_FIELDS[/code] (4.255.0).
const READ_ONLY_FIELDS := ["world", "type", "created_at", "updated_at", "change_seq", "known_of", "hidden", "x_served_trimmed"]
# The one key of READ_ONLY_FIELDS a create keeps (create, upsert, bulk): hidden: true makes the element hidden from its
# first moment, and an update ignores it, so patch and propose leave it out. The TypeScript SDK's CREATE_FIELDS.
const _CREATE_FIELDS := ["hidden"]
## Keys a world read carries that [method patch_world] leaves out on top of [constant READ_ONLY_FIELDS], so a
## [method get_world] body can be sent back: [code]id[/code], the public page's two ([code]slug[/code],
## [code]public_page[/code]) and the owner's switches ([code]public_read[/code], [code]agent_narrator_rule[/code],
## [code]agent_writes_proposed[/code]), each set on the world's page on onlyworlds.com, never by this route;
## [code]origin[/code] (served, and written as [code]source[/code] and [code]producer[/code]); [code]counts[/code] (on a
## world read only). Each of these would be a 422 or a 403. And [code]came_in[/code], the two numbers a public read says of
## how the world's elements came in, no setting of it. [code]owner_character[/code] is taken and stays in. The TypeScript
## SDK's [code]WORLD_READ_ONLY_FIELDS[/code], the Unity SDK's [code]OWPayload.WorldReadOnlyFields[/code].
const WORLD_READ_ONLY_FIELDS := ["id", "slug", "public_page", "public_read", "agent_narrator_rule", "agent_writes_proposed",
	"origin", "counts", "came_in"]
## The key kinds, as [method key_kind_of] reads them.
const KEY_WRITE := "write"
const KEY_READ := "read"
const KEY_ACCOUNT := "account"
const KEY_LEGACY := "legacy"
const KEY_UNKNOWN := "unknown"
const KEY_NONE := "none"
## The server's cap on one page of the change feed; past it the server answers 422, where the element lists clamp.
const MAX_CHANGES_LIMIT := 1000
## The kept place, given to [method changes] as its [code]since[/code]: a walk from the place the server keeps for this
## key, for a session that keeps nothing itself ([code]changes({"since": OWClient.KEPT_PLACE})[/code], sent as
## [code]since=kept[/code]). Each page of a walk carries [member ChangesPage.kept]; [method keep_my_place] moves the
## place once a walk is taken in.
const KEPT_PLACE := "kept"

const _CONFIG_KEYS := ["api_key", "api_pin", "world", "base_url", "page_size", "transport", "agent", "client", "owner"]
const _LIST_KEYS := ["limit", "cursor", "expand", "fields", "ids", "created_by", "name", "name_contains", "supertype",
	"subtype", "filter", "view_as"]
const _GET_KEYS := ["expand", "fields", "view_as"]
const _BACKLINKS_KEYS := ["source_type", "field", "fields", "limit", "cursor", "view_as"]
const _CHANGES_KEYS := ["since", "after"]
const _CREATE_KEYS := ["idempotency_key"]
const _CREATE_WORLD_KEYS := ["pin", "key_name", "source", "producer"]
const _IF_MATCH_KEYS := ["if_match"]
const _EDIT_KEYS := ["add", "remove"]
const _BULK_KEYS := ["atomic", "idempotency_key", "create_only"]
const _PROPOSE_KEYS := ["expires", "idempotency_key"]
const _PROPOSAL_LIST_KEYS := ["state", "since", "limit", "cursor", "if_none_match"]
const _QUEUE_KEYS := ["state", "since", "element", "limit", "cursor", "if_none_match"]
const _UPLOAD_IMAGE_KEYS := ["key", "ticket"]
const _REMOVE_IMAGE_KEYS := ["ticket"]
const _FILE_TICKET_KEYS := ["kind", "label"]
const _UPLOAD_FILE_KEYS := ["name", "kind", "label", "ticket", "on_progress"]
const _DRAUGHT_KEYS := ["components", "mode", "as_of", "undated", "since", "budget", "depth", "compact", "lens"]
const _REQUEST_KEYS := ["query", "body", "idempotency_key", "if_match", "if_none_match", "write", "element_write",
	"proposable", "world_read", "account_token", "auth"]
const _REQUEST_METHODS := ["GET", "POST", "PUT", "PATCH", "DELETE"]
const _BYTES_STOPPED := "%s: ended by OWClient.stop once the ticket came, before the upload host was sent anything. Nothing more was sent."
const _WORLD_READS := "list, list_all, get_element, get_world, draught and backlinks"
## Around the refusal [method _seg] puts in a path for a value that is not one segment.
const _REFUSED_OPEN := "\u0001"
const _REFUSED_CLOSE := "\u0002"
static var _path_type: RegEx
static var _path_value: RegEx

## Why the client was not built ("" when it was): a config it refuses. Every call then answers that refusal and
## sends nothing.
var error := ""
## The server's API root, trailing slashes trimmed.
var base_url := DEFAULT_BASE_URL
## Elements a page; the server clamps at 1000 silently.
var page_size := 100
## The key's kind, one of the [code]KEY_*[/code] words; [constant KEY_NONE] for a keyless reader.
var key_kind := KEY_NONE
## The world an account token or a keyless client reads, or "".
var world := ""
## What the requests go through: the config's, else an [OWHttpTransport].
var transport: OWTransport
## The name this client sends as [code]X-OW-Client[/code] on element writes and the two tickets, and on no read: the server stores it on the
## element ([code]changed_client[/code]) and on a feed's delete row, so a reader can tell which tool made a change.
var client_name := DEFAULT_CLIENT_NAME
## True when the config declares this client an AI agent: every element write, the file ticket, and a proposal, its
## acceptance or a review carry [code]X-OW-Agent[/code], the operations the API document declares it on, and the server
## records them as agent-made. It describes the caller, so only the caller sets it; off in a tool people use. An
## agent seat's key is recorded as an agent without it.
var agent := false

var _api_key := ""
var _api_pin := ""
## The last tip read's ETag ("" when it sent none) and the tip its 200 answered, which a 304 hands back.
var _head_tag := ""
var _head_held: ChangesPage = null
## The requests in flight, in the order sent.
var _flights: Array[_Flight] = []
## How many times [method stop] has run: a call of many steps notes it when it starts ([method _mark]) and sends no
## next step once it has moved ([method _stopped_since]).
var _stops := 0

## What a call answers: [member value] when it succeeded, else [member error] says why. [member response] is the
## transport's response when one came (an error's status and headers beside it), null when nothing was sent.
class Reply:
	var value: Variant = null
	var error: OWApiError = null
	var response: OWTransport.Response = null
	## True when the call succeeded.
	var ok: bool:
		get: return error == null

	static func of(v: Variant, r: OWTransport.Response = null) -> Reply:
		var out := Reply.new()
		out.value = v
		out.response = r
		return out

	static func failed(e: OWApiError, r: OWTransport.Response = null) -> Reply:
		var out := Reply.new()
		out.error = e
		out.response = r
		return out

## One cursor page of a type: [code]{data, has_more, next_cursor}[/code]. A page shorter than asked is no end: the server
## clamps the limit at 1000 silently, so walk by [member has_more] (as [method OWClient.list_all] does).
class Page:
	## The keys this reads from the server's answer (held to the API document by the wire tests).
	const KEYS := ["data", "has_more", "next_cursor"]
	## The rows, each in its type's own model ([OWTypes.make]).
	var data: Array[OWElement] = []
	var has_more := false
	## The opaque cursor of the next page, "" when there is none. Pass it back as is.
	var next_cursor := ""

## One page of what links to an element ([method OWClient.backlinks], [code]GET /{type}/{id}/backlinks[/code]): the
## elements this reader can read, of every type, that name it in a link field or as a Pin's [code]element[/code].
## Types come in the registry's order, each type's elements by [code]change_seq[/code], then id.
class Backlinks:
	## The keys this reads from the server's answer (held to the API document both ways by the wire tests).
	const KEYS := ["data", "has_more", "next_cursor", "counts", "total"]
	## The rows ([OWClient.BacklinkRow]), in order.
	var data: Array = []
	var has_more := false
	## Pass it back as [code]cursor[/code], with the same [code]source_type[/code] and [code]field[/code], for the next
	## page; "" on the last.
	var next_cursor := ""
	## First page only, else null: every type that can link here (or the one [code]source_type[/code] names), zeros
	## included, as a Dictionary of type slug to [OWClient.BacklinkCount].
	var counts: Variant = null
	## First page only, else null: how many elements link here, all pages (an int).
	var total: Variant = null

## One element that links to the element asked about: a short head, never a whole body.
class BacklinkRow:
	## The keys this reads from a row of the server's answer.
	const KEYS := ["id", "type", "name", "supertype", "subtype", "via", "known_of", "hidden"]
	var id := ""
	## The linking element's type slug.
	var type := ""
	var name := ""
	var supertype := ""
	var subtype := ""
	## The fields of this element, as this reader is served it, that carry the id: a link field's name, or
	## [code]element[/code] for a Pin's.
	var via: Array[String] = []
	## True when this reader is served the element as a known-of stub; null where the row does not say.
	var known_of: Variant = null
	## True when the element carries the hidden mark; null where the row does not say.
	var hidden: Variant = null
	## Every other key of the row, as served: the marks that say what it is ([code]x_review_proposed[/code],
	## [code]x_record[/code], [code]x_room_of[/code], [code]x_charter_of[/code]) where it has them, and with the option
	## [code]fields[/code] those keys of its body.
	var extra := {}

## How many elements of one type link here, and how many through each of its link fields.
class BacklinkCount:
	## The keys this reads.
	const KEYS := ["elements", "fields"]
	## An element linking through two fields counts once here and once under each field.
	var elements := 0
	## Link field name to count (a Pin's [code]element[/code] included).
	var fields := {}

## One row of the change feed: an upsert carries the element whole, a delete its type and id.
class Change:
	## The keys this reads from a row of the server's answer.
	const KEYS := ["op", "type", "id", "change_seq", "updated_at", "changed_at", "changed_by", "changed_via", "element",
		"deleted_at", "deleted_by", "deleted_via", "deleted_client", "reason"]
	## [code]upsert[/code] or [code]delete[/code].
	var op := ""
	var type := ""
	var id := ""
	## The change's place in the world's feed.
	var change_seq := 0
	## On an upsert: when the element changed.
	var updated_at: Variant = null
	## On a hide's or an unhide's upsert row only: when, by whom (a membership id, null for the owner), by which door.
	var changed_at: Variant = null
	var changed_by: Variant = null
	var changed_via: Variant = null
	## On an upsert: the element as [code]GET /{type}/{id}[/code] serves it, in its type's model; null on a delete.
	var element: OWElement = null
	## On a delete: when, by which membership (null for the owner), through which door, the deleting client's name.
	var deleted_at: Variant = null
	var deleted_by: Variant = null
	var deleted_via: Variant = null
	var deleted_client: Variant = null
	## On a delete: why ([code]hidden[/code] for an element that left this key's view), or null.
	var reason: Variant = null

## A page of the change feed, or its tip ([method OWClient.changes_head]). World-settings edits are not in the feed:
## poll [method OWClient.get_world]'s [code]updated_at[/code] for them.
class ChangesPage:
	## The keys this reads from the server's answer.
	const KEYS := ["cursor", "changes", "has_more", "head", "epoch", "epoch_reason", "kept"]
	## Where the next page starts: pass it back as [code]since[/code]. Opaque: never parse or build one. The server sends a
	## bare number on a tip read; it is a String here too.
	var cursor := ""
	## The rows ([OWClient.Change]), in order.
	var changes: Array = []
	var has_more := false
	## The world's current [code]change_seq[/code]. A position past it means the world was rewound.
	var head := 0
	## A guest's or a contributor's view epoch (an int), null for other keys. It can move with [member head] unchanged.
	var epoch: Variant = null
	## Why [member epoch] last moved ([code]role[/code] or [code]view[/code]), or null.
	var epoch_reason: Variant = null
	## Only on a walk (a read from [constant OWClient.KEPT_PLACE], or from one of its tokens): where this page started,
	## an [OWClient.Kept]. Null on any other read.
	var kept: Kept = null
	## On a tip read: the server answered 304 to the tag this client held, so [member head], [member cursor] and
	## [member epoch] are the last 200's. False on every 200. Never on the wire.
	var unchanged := false

## Where a walk from the kept place started ([member ChangesPage.kept]; the server's of 2026-12-12).
class Kept:
	## The keys this reads from a page's [code]kept[/code].
	const KEYS := ["from", "why", "token"]
	## [code]kept[/code], after the kept place; [code]walk[/code], where the token sent as [code]since[/code] left off, or
	## where its walk started if the view changed since; [code]newest[/code], from the world's newest change, with
	## [member why] saying why.
	var from := ""
	## Said on each page that started at the newest change or found the view changed, null on the others:
	## [code]nothing_kept[/code] (the key kept no place), [code]past_head[/code] (the place or the token was beyond the
	## newest change), [code]role[/code] or [code]view[/code] (the key's role or view changed since the place was kept or
	## the token was made: rows may have come into the view that these pages do not show, and what left it has no row, so
	## beside these pages read the world as it stands).
	var why: Variant = null
	## True when the page's [member ChangesPage.cursor] is a token; false on a read with [code]after[/code], whose cursor
	## is ordinary and cannot move the place.
	var token := false

## What [method OWClient.keep_my_place] answers ([code]POST /me/kept[/code]). [member moved] false is an answer with its
## [member why], never an error.
class KeptMove:
	## The keys this reads from the server's answer.
	const KEYS := ["moved", "why", "kept_cursor"]
	## True when the kept place moved to the cursor sent.
	var moved := false
	## Null when the place moved; else which fact held: [code]nothing_past_kept[/code], [code]overtaken[/code] (since the
	## walk began the place moved past where it reached), [code]walk_not_from_kept[/code], [code]view_moved[/code] (walk
	## again), [code]key_revoked[/code], [code]past_head[/code] (walk again).
	var why: Variant = null
	## The kept place now as an ordinary cursor (a String), null when none is kept or the view changed since it was.
	var kept_cursor: Variant = null

## What [method OWClient.bulk] answers. The server answers 200 even when slots failed: each slot's [member BulkSlot.status]
## is where the truth lives, so check [method failed] (or [method all_succeeded]) before trusting the write. After an
## atomic request with [member errors] true nothing was written, though the slots that would have succeeded still say
## 201 with the ids and timestamps they would have had: do not record those as created.
class BulkResult:
	## The keys this reads from the server's answer.
	const KEYS := ["errors", "items"]
	## True when any slot failed.
	var errors := false
	## The slots ([OWClient.BulkSlot]), in the order of the items sent.
	var items: Array = []
	## True when the server replayed the first answer for this [code]Idempotency-Key[/code] and wrote nothing (its
	## [code]Idempotent-Replay[/code] header). Never on the wire's body.
	var was_replay := false

	## The slots that did not succeed, in order.
	func failed() -> Array:
		return items.filter(func(s): return not s.succeeded())

	func succeeded_count() -> int:
		return items.size() - failed().size()

	## True when no slot failed and the server said none did.
	func all_succeeded() -> bool:
		return not errors and failed().is_empty()

## One item's outcome in a [BulkResult].
class BulkSlot:
	## The keys this reads from a slot of the server's answer.
	const KEYS := ["status", "id", "created_at", "updated_at", "error", "proposal"]
	## The item's own HTTP status: 201 created, 200 updated, 202 a proposal, else its failure.
	var status := 0
	## The element's id as served, a String; null when the slot answers none (a failure before the item was
	## identified), as the API document types it.
	var id: Variant = null
	## On a success: the server's timestamps, from which a sync baseline is set.
	var created_at: Variant = null
	var updated_at: Variant = null
	## On a failure: the slot's error as an [OWApiError] of kind [constant OWApiError.API], its status the slot's.
	var error: OWApiError = null
	## On a 202: the proposal row the item became (the element did not change), a Dictionary as served
	## ([method OWProposal.of] reads it typed).
	var proposal: Variant = null

	func succeeded() -> bool:
		return status >= 200 and status < 300

	func is_proposed() -> bool:
		return status == 202

## Build a client from [param config]: [code]api_key[/code] (a world key, an account token, or none for a keyless
## reader), [code]api_pin[/code] (the world's PIN, or an agent seat's secret), [code]world[/code] (a world's id, for an
## account token or no key), [code]base_url[/code], [code]page_size[/code] (100 when absent or not above 0),
## [code]transport[/code] (an [OWTransport]; an [OWHttpTransport] when absent), [code]client[/code] (the name sent as
## [code]X-OW-Client[/code], the server's rule [code][a-z0-9-]{1,32}[/code] and no version: [code]atlas[/code], not
## [code]atlas-1.76[/code]; [constant DEFAULT_CLIENT_NAME] when absent) and [code]agent[/code] (a bool: declare this
## client an AI agent) and [code]owner[/code] (a [Node]: when it leaves the tree, [method stop] ends what this client
## has in flight; a node moved with [method Node.reparent] leaves the tree too). A config it refuses (an unknown key, a
## value of the wrong type, a client name outside the server's rule, nothing trimmed; a [code]world[/code] beside a world
## key or empty, no key and no world) leaves [member error] saying why. Mirrors the TypeScript SDK's [code]new OwV2Client[/code].
func _init(config: Dictionary = {}) -> void:
	error = _configure(config)
	if transport == null:
		transport = OWHttpTransport.new()

func _configure(config: Dictionary) -> String:
	for k in config:
		if not (k is String and _CONFIG_KEYS.has(k)):
			return "OWClient: unknown key '%s' in the config; the keys are %s." % [k, ", ".join(_CONFIG_KEYS)]
	for k in ["api_key", "api_pin", "base_url"]:
		if config.get(k) != null and not (config[k] is String):
			return "OWClient: %s is a String; got %s." % [k, type_string(typeof(config[k]))]
	if config.get("page_size") != null and not (config["page_size"] is int):
		return "OWClient: page_size is an int; got %s." % type_string(typeof(config["page_size"]))
	if config.get("transport") != null and not (config["transport"] is OWTransport):
		return "OWClient: transport is an OWTransport."
	if config.get("agent") != null and not (config["agent"] is bool):
		return "OWClient: agent is a bool; got %s." % type_string(typeof(config["agent"]))
	agent = config.get("agent") == true
	var name = config.get("client")
	if name != null:
		if not (name is String):
			return "OWClient: client is a String; got %s." % type_string(typeof(name))
		if not _is_client_name(name):
			return ("OWClient: client must be lower case letters, digits and hyphens, 1 to 32 characters "
				+ "([a-z0-9-]{1,32}), such as 'atlas'; got %s. It is sent as X-OW-Client on element writes; leave it "
				+ "out for '%s'.") % [var_to_str(name), DEFAULT_CLIENT_NAME]
		client_name = name
	var key: String = config.get("api_key") if config.get("api_key") != null else ""
	key_kind = key_kind_of(key)
	var w = config.get("world")
	if w != null:
		if not (w is String) or w.strip_edges() == "":
			return ("OWClient: world is a world's id, not empty or white space; got %s. With it, an account token or no "
				+ "key reads that world through %s.") % [var_to_str(w), _WORLD_READS]
		if key_kind != KEY_NONE and key_kind != KEY_ACCOUNT:
			return ("OWClient: A world key reads its own world; world is for an account token (ow_a_) or no key, which "
				+ "read the world it names through %s.") % _WORLD_READS
		world = w
	if key_kind == KEY_NONE and world == "":
		return "OWClient: An API key is required, or world for a keyless reader of a public world."
	_api_key = key
	_api_pin = config.get("api_pin") if config.get("api_pin") != null else ""
	var base: String = config.get("base_url") if config.get("base_url") != null else DEFAULT_BASE_URL
	while base.ends_with("/"):
		base = base.trim_suffix("/")
	base_url = base
	var size = config.get("page_size")
	page_size = size if size != null and size > 0 else 100
	transport = config.get("transport")
	var owner = config.get("owner")
	if owner != null:
		if typeof(owner) != TYPE_OBJECT or not is_instance_valid(owner) or not (owner is Node):
			return ("OWClient: owner is a Node, whose leaving the tree stops this client's calls; got %s."
				% (type_string(typeof(owner)) if typeof(owner) != TYPE_OBJECT else str(owner)))
		(owner as Node).tree_exiting.connect(stop)
	return ""

## A key's kind: [constant KEY_WRITE] ([code]ow_w_[/code]), [constant KEY_READ] ([code]ow_r_[/code]),
## [constant KEY_ACCOUNT] ([code]ow_a_[/code]), [constant KEY_LEGACY] (ten digits), [constant KEY_UNKNOWN] (anything
## else, sent as a world key is) or [constant KEY_NONE] (""). Mirrors the TypeScript SDK's [code]detectKeyKind[/code].
static func key_kind_of(key: String) -> String:
	if key == "":
		return KEY_NONE
	if key.begins_with("ow_w_"):
		return KEY_WRITE
	if key.begins_with("ow_r_"):
		return KEY_READ
	if key.begins_with("ow_a_"):
		return KEY_ACCOUNT
	if key.length() == 10 and key.is_valid_int() and not key.begins_with("-") and not key.begins_with("+"):
		return KEY_LEGACY
	return KEY_UNKNOWN

## End everything this client has in flight, as a Cancel button or a scene that is leaving wants. Each call waiting on
## an answer answers at once, before [method stop] returns, with an [OWApiError] of kind [constant OWApiError.STOPPED]
## and no [member Reply.response], and a late answer from the transport is dropped. A call of many steps sends nothing
## more: [method list_all] asks for no next page, an upload whose ticket was out never sends its bytes,
## [method OWSync.baseline] and [method OWSync.incremental] leave their cache as a failed sync does and let go of it,
## [method OWFolderExport.export] writes nothing. The transport is told on each request
## ([member OWTransport.Request.stopped]): [OWHttpTransport] closes the connection at its next poll, a frame later.
##
## A stop is no rollback: a write whose request had gone out may still land, and its answer says so. The client stays
## usable: a call made after the stop is sent as usual, one started from inside a stopped answer too, and a stop with
## nothing in flight does nothing. It ends every call of this client: to end one and keep another, give each its own
## client. The config's [code]owner[/code] calls it when that node leaves the tree. The Unity SDK takes a
## [code]CancellationToken[/code] on each call; the Unreal SDK's [code]OWClient::Stop[/code] is this, for C++.
func stop() -> void:
	_stops += 1
	for f: _Flight in _flights.duplicate():
		f.request.stopped = true
		f.land(null, true)

## One request out: answered once, by the transport or by [method stop], whichever comes first.
class _Flight:
	signal landed
	var request: OWTransport.Request
	var response: OWTransport.Response = null
	var stopped := false
	var done := false

	func land(r: OWTransport.Response, by_stop := false) -> void:
		if done:
			return
		done = true
		response = r
		stopped = by_stop
		landed.emit()

## Send [param request] through the transport and wait for whichever comes first, its answer or [method stop].
func _fly(request: OWTransport.Request) -> _Flight:
	var f := _Flight.new()
	f.request = request
	_flights.append(f)
	_carry(transport, f)
	if not f.done:
		await f.landed
	_flights.erase(f)
	return f

## The transport's half of a flight, not awaited by [method _fly]: its answer lands unless a stop landed first.
# Not static: a static coroutine still waiting on the transport when the game quits crashed Godot 4.7.2 at exit (an
# access violation, about half the runs on Windows); a method's keeps the client until the transport answers.
func _carry(through: OWTransport, f: _Flight) -> void:
	f.land(await through.send(f.request))

## Where a call of many steps starts: the stop count it checks before each next step.
func _mark() -> int:
	return _stops

## True when [method stop] has run since [param mark]: the next step is not sent.
func _stopped_since(mark: int) -> bool:
	return _stops != mark

## A call's answer when [method stop] ended it: kind [constant OWApiError.STOPPED], no response.
static func _stopped(text: String) -> Reply:
	return Reply.failed(OWApiError.of(OWApiError.STOPPED, text))

## A request's answer when [method stop] ended it while it was out. Anything but a GET had been sent, so it may land.
static func _stopped_out(what: String, method: String, target: String) -> Reply:
	var text := "%s: %s %s: ended by OWClient.stop before the answer came." % [what, method, target]
	if method != "GET":
		text += " The request had been sent, so it may still have landed."
	return _stopped(text + " Nothing more was sent.")

# -- Health and the world -------------------------------------------------------------------------------------------

## [code]GET /health/[/code]: is the server up. The server's liveness answer, the body as served
## ([code]{"status": "ok", "service": "keel"}[/code]). Sent with no credential at all on every client, and no
## [code]world=[/code]. Mirrors the TypeScript SDK's [code]health[/code].
func health() -> Reply:
	return _object(await _request("GET", "/health/", [], {"auth": false}))

## [code]GET /world/[/code]: the world's settings, the body as served (its name, its time fields, [code]counts[/code]
## as this reader may read). On a client with [member world] set it reads that world ([code]world=<id>[/code]).
## World-settings edits are not in the change feed: compare [code]updated_at[/code]. Mirrors the TypeScript SDK's
## [code]getWorld[/code].
func get_world() -> Reply:
	return _object(await _request("GET", "/world/", [], {"world_read": true}))

## [code]PATCH /world/[/code]: change the world's own settings, only the keys sent, and answer the world as the server holds
## it after, the body as served. A simulation moves the world's now ([code]time_range_current[/code], in
## [code]time_basic_unit[/code]) or keeps its own settings on the world as extension keys ([code]x_*[/code],
## [code]atlas_*[/code], [code]shadow_*[/code]: kept as given at the top level of the world's body, at most 64 KB in all;
## [code]null[/code] removes one). The world's origin is written as the plain keys [code]source[/code] and
## [code]producer[/code] (each a Dictionary, or null to clear it; the folder format's provenance lines) and served back
## under [code]origin[/code].
## [br][br]
## [param partial] is copied, never changed; a [method get_world] body can be sent back whole: the server-managed keys
## ([constant READ_ONLY_FIELDS]) and the world's own read-only ones ([constant WORLD_READ_ONLY_FIELDS]) are left out,
## and everything else is sent as given, [code]null[/code] included. Sent with the key and its PIN, as every write is,
## and without [code]X-OW-Agent[/code] or [code]X-OW-Client[/code], which the server reads on element writes only. A
## world-settings edit is not in the change feed: compare [method get_world]'s [code]updated_at[/code].
## [br][br]
## Who may change what is the server's rule, and the client sends what it is given: the owner's key any key PATCH takes;
## a co-builder's every one of them but [code]owner_character[/code], plus [code]source[/code], [code]producer[/code]
## and extension keys; any other member's key nothing. A key sent beyond that is a 403
## ([method OWApiError.is_owner_only]); a key PATCH does not take, or a bad value, a 422 naming it in
## [member OWApiError.param]. Refused, nothing sent: an account token and a keyless client (a world key's call), a body
## JSON cannot carry (a NaN, an infinity, one that holds itself, nested past 256). Mirrors the TypeScript SDK's
## [code]patchWorld[/code] and the Unity SDK's [code]PatchWorldAsync[/code].
## [codeblock]
## var r := await client.patch_world({"time_range_current": 1204, "x_my_game": {"season": "winter"}})
## if r.ok:
##     print(r.value["time_range_current"])                         # the world's now, as kept
## [/codeblock]
func patch_world(partial: Dictionary) -> Reply:
	var why := []
	var body = _copy_body(partial, [], "", why)
	if not why.is_empty():
		return _refused(why[0] if why[0] == _BODY_TOO_DEEP else "patch_world: %s. Nothing was sent." % why[0])
	for f in READ_ONLY_FIELDS + WORLD_READ_ONLY_FIELDS:
		body.erase(f)
	return _object(await _request("PATCH", "/world/", [], {"body": body}))

## [code]GET /me/[/code]: who this world key is, the body as served: [code]{world, scope, kind, role, membership,
## character, lenses, name?, ends_at?, kept_cursor, front_door, reading_aids}[/code]. [code]ends_at[/code], on an AI's
## seat: when its visit ends (ISO 8601, UTC), after which this key no longer works, or null for a seat that stays.
## [code]kept_cursor[/code]: this key's kept place as an ordinary cursor ([method keep_my_place]), null when it keeps
## none or its view changed since the place was kept (a classic ten-digit key keeps none; the server's of 2026-12-12).
## [code]front_door.charter_text[/code] is the Charter's own text, its first 20,000 code points, and
## [code]front_door.charter_text_more[/code] true when it was cut (both null where [code]charter[/code] is).
## [code]OWCharter.served(reply.value)[/code] reads its reading aids (the Charter, the Guide, the Domains, the strand).
## The one read sent with the PIN, so a wrong PIN shows on this call first, which makes it the connection test for a
## key that can write; beside a key that cannot (a read key, a player's), onlyworlds.com never reads a PIN. A world
## key's call: an account token and a keyless client are refused, nothing sent. Mirrors the TypeScript SDK's [code]me[/code].
func me() -> Reply:
	return _object(await _request("GET", "/me/", []))

## [code]GET /members/[/code]: the world's roster, the rows of the server's [code]{data}[/code] (no paging), each a
## Dictionary as served: [code]id[/code] (the membership id that [code]created_by[/code] holds, null for the owner),
## [code]kind[/code], [code]role[/code], [code]character[/code], [code]status[/code] (removed rows stay),
## [code]lenses[/code], [code]lenses_from[/code], [code]name[/code] where this key is served it, and on an AI's seat
## [code]ends_at[/code] (when a visit ends, or null for one that stays; a time past means its key no longer works,
## though the row reads active until the seat is removed), [code]key_issued_at[/code] (since the server's of
## 2026-12-10: when the seat's newest key was issued, ISO 8601, UTC, spelled here with [code]+00:00[/code], or null
## when not known; a new key replaces the seat's old key and secret), [code]key_issued_by[/code] (who asked for that
## key, as it was then: [code]owner[/code] (the world's owner, also when the owner answers for the seat),
## [code]join[/code] (a join code redeemed) or the asking member's id; null when not known: a key from before
## 2026-12-10, until the next, or a removed seat) and [code]keys_issued[/code] (how many keys the seat has been issued,
## its first included; for keys issued before this was recorded, the keys it still held then; 0 for a removed seat);
## an answer without rows is an empty list. The list [OWMessage] takes as [code]members[/code]. A world key reads its
## own world's; an account token the one [member world] names (refused without it); a keyless client is refused: the
## roster has no public reader. Mirrors the TypeScript SDK's [code]members[/code].
func members() -> Reply:
	var r := _object(await _request("GET", "/members/", [], {"account_token": "world"}))
	if r.ok:
		var rows = r.value.get("data")
		r.value = rows if rows is Array else []
	return r

# -- Joining by link ----------------------------------------------------------------------------------------------------

## [code]POST /account/join[/code]: accept a person's invite link as the account this client's token belongs to, 201
## with the new membership, an [OWJoin.JoinedMembership]. [param code] is the link's [code]ow_j_[/code] code
## ([method OWJoin.parse_link] reads it out of a pasted link), sent as given in [code]{"code"}[/code] alone, with the
## Bearer and never a PIN: accepting needs none, for any role. The server's refusals leave the code unspent: every bad code
## (unknown, used, revoked or expired), and a code made for an AI agent, is the one 404 [code]not_found[/code]
## ([method OWApiError.is_not_found]); an account already in the world is 409 [code]already_member[/code]
## ([method OWApiError.is_already_member]). Refused, nothing sent: any key but an account token ([code]ow_a_[/code];
## a player's or an agent's code is redeemed with no key, [method OWJoin.redeem]) and an empty code. Mirrors the
## TypeScript SDK's [code]acceptJoin[/code] (4.12.0).
func accept_join(code: String) -> Reply:
	if error == "" and key_kind != KEY_ACCOUNT:
		var held := "none" if key_kind == KEY_NONE else ("an %s key" if key_kind == KEY_UNKNOWN else "a %s key") % key_kind
		return _refused(("accept_join needs an account token (ow_a_); this client holds %s. A world key cannot join a "
			+ "world; a player's or an agent's code is redeemed with no key, OWJoin.redeem. Nothing was sent.") % held)
	if OWUnicode.trim_white_space(code) == "":
		return _refused("accept_join: a join code is required (OWJoin.parse_link reads it out of a pasted link). Nothing "
			+ "was sent.")
	var r := _object(await _request("POST", "/account/join", [], {"body": {"code": code}}))
	if r.ok:
		r.value = OWJoin.JoinedMembership.of(r.value)
	return r

# -- The account's own routes --------------------------------------------------------------------------------------------

## [code]GET /account/worlds[/code]: every world the account owns or is a member of, the rows of the server's
## [code]{data}[/code] (no paging), each a Dictionary as served: [code]id[/code], [code]name[/code], [code]role[/code]
## ([code]owner[/code] or [code]collaborator[/code], a shared world's [code]member_role[/code] beside it) and more; an
## answer without rows is an empty list. A token from Sign in with OnlyWorlds ([OWSignIn]) is shown no keys: its rows
## carry no [code]keys[/code]. Read a world of the list with [code]OWClient.new({"api_key": token, "world": id})[/code].
## An account token only ([code]ow_a_[/code]), sent as its Bearer, never with [code]world=[/code]. Refused, nothing
## sent: any other key. Mirrors the TypeScript SDK's [code]listAccountWorlds[/code] and the Unity SDK's
## [code]ListAccountWorldsAsync[/code].
func list_account_worlds() -> Reply:
	var why := _account_only("list_account_worlds")
	if why != "":
		return _refused(why)
	var r := _object(await _request("GET", "/account/worlds", []))
	if r.ok:
		var rows = r.value.get("data")
		r.value = rows.filter(func(x): return x is Dictionary) if rows is Array else []
	return r

## [code]DELETE /account/tokens/{token_id}[/code]: revoke an account token, this client's own included: a game's
## sign-out, with [member OWSignIn.Result.token_id], so the person's account page does not fill with tokens of games
## they left. Answers no value (204); this client's next call is then refused as a revoked token's. A token from
## Sign in with OnlyWorlds may revoke itself and nothing else. An account token only, sent as its Bearer. Refused,
## nothing sent: any other key, an id that is not one path segment. Mirrors the TypeScript SDK's
## [code]revokeAccountToken[/code] and the Unity SDK's [code]RevokeAccountTokenAsync[/code].
func revoke_account_token(token_id: String) -> Reply:
	var why := _account_only("revoke_account_token")
	if why != "":
		return _refused(why)
	if token_id == "":
		return _refused("revoke_account_token: token_id is a token's id, not empty. Nothing was sent.")
	var r := await _request("DELETE", "/account/tokens/%s" % _seg("token_id", token_id), [], {"allow_empty": true})
	if r.ok:
		r.value = null
	return r

## [code]POST /account/worlds[/code]: make a new world on the account, with its one write key: a "new campaign" on a
## player's own account. Answers 201 with the world's row as [method list_account_worlds] lists it (a Dictionary as
## served: [code]id[/code], [code]name[/code], [code]role[/code] [code]owner[/code], [code]public_read[/code] false,
## [code]keys[/code] by name and last four) and the full [code]ow_w_[/code] write key in [code]key[/code], shown in this
## answer only: keep it, it is never shown again. Write to the world with
## [code]OWClient.new({"api_key": reply.value["key"], "api_pin": pin})[/code].
## [br][br]
## [param name] is the world's name, 1 to 255 characters, not blank (the server trims it). [param options], each
## optional and sent only when given, as given ([code]null[/code] too), in the server's spelling:
## [code]pin[/code] (the account PIN, 4 digits, a String or an int): an account with no PIN yet must send one
## (1000-9999), which becomes the account PIN and the write wall on every world of the account, else a 422 whose
## [member OWApiError.param] is [code]pin[/code] and nothing made; an account with a PIN may send it to have it checked
## first (a wrong one is a 401 with [code]param[/code] [code]pin[/code], nothing made, counted toward the PIN's lockout),
## or leave it out. So a game that holds the player's PIN can always send it. [code]key_name[/code] (a String, 1 to 80
## characters once trimmed: the write key's name in the player's key list on onlyworlds.com; null or left out, no name).
## [code]source[/code] and [code]producer[/code] (each a Dictionary or null: the folder format's provenance lines, from a
## tool that makes the world from a folder; kept on the world and served by [method get_world] under
## [code]origin[/code]). The name and the key's name are the server's to judge: a bad one is its 422 naming it.
## [br][br]
## An account token only ([code]ow_a_[/code]) that reaches the whole account: one the player made on their account page
## on onlyworlds.com. A token from Sign in with OnlyWorlds ([OWSignIn]) reads worlds only, and the server answers it
## 403 [code]permission_error[/code], nothing made. Sent as its Bearer, never with the PIN header or
## [code]world=[/code], and without [code]X-OW-Agent[/code], [code]X-OW-Client[/code] or an [code]Idempotency-Key[/code]: if the answer is lost,
## the world is on [method list_account_worlds] without its key. Refused, nothing sent: any other key, an unknown
## option, an option of the wrong kind, a [code]source[/code] or [code]producer[/code] JSON cannot carry. Mirrors the
## TypeScript SDK's [code]createAccountWorld[/code] and the Unity SDK's [code]CreateAccountWorldAsync[/code].
func create_account_world(name: String, options: Dictionary = {}) -> Reply:
	var why := _account_only("create_account_world")
	if why == "":
		why = _check(options, _CREATE_WORLD_KEYS, "create_account_world")
	if why != "":
		return _refused(why)
	var body := {"name": name}
	for k: String in _CREATE_WORLD_KEYS:   # the server's order, only the keys given
		if options.has(k):
			body[k] = options[k]
	var faults := []
	var sent = _copy_body(body, [], "", faults)
	if not faults.is_empty():
		return _refused(faults[0] if faults[0] == _BODY_TOO_DEEP else "create_account_world: %s. Nothing was sent." % faults[0])
	return _object(await _request("POST", "/account/worlds", [], {"body": sent}))

## "" when this client holds an account token; else the refusal, saying so.
func _account_only(call: String) -> String:
	if error != "" or key_kind == KEY_ACCOUNT:
		return ""
	var held := "none" if key_kind == KEY_NONE else ("an %s key" if key_kind == KEY_UNKNOWN else "a %s key") % key_kind
	return ("%s needs an account token (ow_a_, from Sign in with OnlyWorlds); this client holds %s. Nothing was sent."
		% [call, held])

# -- Elements ---------------------------------------------------------------------------------------------------------

## [code]GET /{type}/[/code]: one cursor page of a type, a [Page] of typed elements. [param options], each optional:
## [code]limit[/code] (an int; the page size by default), [code]cursor[/code] (a page's [code]next_cursor[/code]),
## [code]expand[/code] and [code]fields[/code] (link fields to expand into stubs; a sparse body), [code]ids[/code]
## (only these, 1 to 200), [code]created_by[/code] (a membership id, or [code]owner[/code]), [code]name[/code],
## [code]name_contains[/code] (sent as [code]name__icontains[/code]), [code]supertype[/code], [code]subtype[/code],
## [code]filter[/code] (single-link filters by field name, [code]{"parent_location": id}[/code]; an empty value lists
## the rows with none) and [code]view_as[/code] (sent as [code]as[/code]: the owner reads as another reader). Sent in
## that order, the filter by field name, [code]as[/code] last; a list joined by commas; an empty value sends nothing
## (except in [code]filter[/code]). Refused, nothing sent: an unknown option, a value of the wrong type,
## [code]world[/code] in the filter (the client's [member world] names it), a filter key that is no field name or that
## an option sends in the same request. On a client with [member world] set it reads that world. Mirrors the
## TypeScript SDK's [code]list[/code].
func list(type: String, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _LIST_KEYS, "list")
	if refused != "":
		return _refused(refused)
	var typed := [
		["limit", str(options["limit"]) if options.get("limit") != null else str(page_size)],
		["cursor", _opt(options, "cursor")],
		["expand", ",".join(_names(options, "expand"))],
		["fields", ",".join(_names(options, "fields"))],
		["ids", ",".join(_names(options, "ids"))],
		["created_by", _opt(options, "created_by")],
		["name", _opt(options, "name")],
		["name__icontains", _opt(options, "name_contains")],
		["supertype", _opt(options, "supertype")],
		["subtype", _opt(options, "subtype")],
	]
	var view_as := _opt(options, "view_as")
	var query := typed.filter(func(p): return p[1] != "")
	var filter: Dictionary = options["filter"] if options.get("filter") != null else {}
	if filter.has("world"):
		return _refused(("list: world is not a filter; an account token or no key names its world with the config's "
			+ "world (OWClient.new({\"api_key\": ..., \"world\": ...})).") + " Nothing was sent.")
	var fields: Array = filter.keys()
	fields.sort()
	for field: String in fields:
		if not _is_field_name(field):
			return _refused("list: '%s' is not a field name to filter on. Nothing was sent." % field)
		if (field == "as" and view_as != "") or query.any(func(p): return p[0] == field):
			return _refused(("list: '%s' is sent by its own option in this request; give it there or in filter, not "
				+ "both. Nothing was sent.") % field)
		query.append([field, filter[field] if filter[field] != null else ""])
	if view_as != "":
		query.append(["as", view_as])
	var r := _object(await _request("GET", "/%s/" % _seg("type", type), query, {"world_read": true}))
	if not r.ok:
		return r
	var body: Dictionary = r.value
	var page := Page.new()
	var rows = body.get("data", [])
	if not (rows is Array):
		return _bad(r, "GET /%s/ answered data that is not a list" % type)
	for row in rows:
		if not (row is Dictionary):
			return _bad(r, "GET /%s/ answered a row that is not an element" % type)
		page.data.append(OWTypes.make(type, row))
	page.has_more = body.get("has_more") == true
	page.next_cursor = _cursor_text(body.get("next_cursor"))
	r.value = page
	return r

## Every element of a type, every page, as one list: [method list] page by page, each page with the same
## [param options] and the last page's cursor, until a page says [code]has_more[/code] false (never by its size: a
## short page is no end). Starts at [code]options.cursor[/code] when given, else the first page. Stops, answering no
## half list: at a page's error; at [code]has_more[/code] true with no cursor (an end, rather than a loop); at a page
## that hands back the cursor it was sent (an [OWApiError] of kind [constant OWApiError.ANSWER], rather than reading
## it forever); at [method stop], the page in flight answering [constant OWApiError.STOPPED] or, from inside
## [param on_page], no next page asked for. [param on_page], when valid, is called after each page with the page's
## number and the count so far. Mirrors the TypeScript SDK's [code]listAll[/code].
func list_all(type: String, options: Dictionary = {}, on_page: Callable = Callable()) -> Reply:
	var all: Array[OWElement] = []
	var cursor = options.get("cursor") if options.get("cursor") != null else ""
	var pages := 0
	var mark := _mark()
	while true:
		if _stopped_since(mark):
			return _stopped("list_all: GET /%s/: ended by OWClient.stop after page %d. Nothing more was sent." % [type, pages])
		var page_options := options.duplicate()
		page_options["cursor"] = cursor
		var r := await list(type, page_options)
		if not r.ok:
			return r
		var page: Page = r.value
		all.append_array(page.data)
		pages += 1
		if on_page.is_valid():
			on_page.call(pages, all.size())
		if not page.has_more or page.next_cursor == "":
			return Reply.of(all, r.response)
		if page.next_cursor == cursor:
			return Reply.failed(OWApiError.of(OWApiError.ANSWER, ("list_all: GET /%s/ answered the cursor it was sent, "
				+ "with more to come; the walk stopped rather than read the same page again") % type,
				r.response.status, r.response.body), r.response)
		cursor = page.next_cursor
	return null

## [code]GET /{type}/{id}/[/code]: one element in its type's model. [param options], each optional:
## [code]expand[/code], [code]fields[/code] and [code]view_as[/code] (sent as [code]as[/code]), as [method list] takes
## them, sent in that order. The type and the id are each checked as one path segment (see [method _seg]): a value that is not one is refused, nothing sent. On a client with [member world] set it reads that
## world. Named [code]get_element[/code]: [code]get[/code] is [method Object.get]. Mirrors the TypeScript SDK's
## [code]get[/code].
func get_element(type: String, id: String, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _GET_KEYS, "get_element")
	if refused != "":
		return _refused(refused)
	var query := [
		["expand", ",".join(_names(options, "expand"))],
		["fields", ",".join(_names(options, "fields"))],
		["as", _opt(options, "view_as")],
	].filter(func(p): return p[1] != "")
	var r := _object(await _request("GET", "/%s/%s/" % [_seg("type", type), _seg("id", id)], query, {"world_read": true}))
	if r.ok:
		r.value = OWTypes.make(type, r.value)
	return r

## [code]GET /{type}/{id}/backlinks[/code]: one page of what links to an element, a [Backlinks]: the elements this
## reader can read, of every type, that name it in a link field or as a Pin's [code]element[/code], each a short
## [BacklinkRow] with [member BacklinkRow.via], the fields that carry the id. The first page adds
## [member Backlinks.counts] and [member Backlinks.total]. [param options], each optional: [code]source_type[/code]
## (only the elements of this type), [code]field[/code] (with it only: one of its link fields), [code]fields[/code]
## (with it only: keys of its body added to each row, into [member BacklinkRow.extra]), [code]limit[/code] (an int; the
## page size by default), [code]cursor[/code] (the previous page's [member Backlinks.next_cursor]) and
## [code]view_as[/code] (sent as [code]as[/code], as [method list] takes it). Sent in that order, [code]fields[/code]
## joined by commas. Refused, nothing sent: an unknown option, a value of the wrong type, a type or an id that is not
## one path segment. On a client with [member world] set it reads that world, as [method list] does. An id kept in an
## extension key or in text is not found. Mirrors the TypeScript SDK's [code]backlinks[/code] (4.235.0).
func backlinks(type: String, id: String, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _BACKLINKS_KEYS, "backlinks")
	if refused != "":
		return _refused(refused)
	var query := [
		["source_type", _opt(options, "source_type")],
		["field", _opt(options, "field")],
		["fields", ",".join(_names(options, "fields"))],
		["limit", str(options["limit"]) if options.get("limit") != null else str(page_size)],
		["cursor", _opt(options, "cursor")],
		["as", _opt(options, "view_as")],
	].filter(func(p): return p[1] != "")
	var where := "GET /%s/%s/backlinks" % [type, id]
	var r := _object(await _request("GET", "/%s/%s/backlinks" % [_seg("type", type), _seg("id", id)], query,
		{"world_read": true}))
	if not r.ok:
		return r
	var body: Dictionary = r.value
	var page := Backlinks.new()
	var rows = body.get("data", [])
	if not (rows is Array):
		return _bad(r, "%s answered data that is not a list" % where)
	for row in rows:
		if not (row is Dictionary):
			return _bad(r, "%s answered a row that is not an object" % where)
		var b := BacklinkRow.new()
		b.id = _text(row.get("id"))
		b.type = _text(row.get("type"))
		b.name = _text(row.get("name"))
		b.supertype = _text(row.get("supertype"))
		b.subtype = _text(row.get("subtype"))
		var via = row.get("via", [])
		if via is Array:
			for v in via:
				if v is String:
					b.via.append(v)
		b.known_of = row.get("known_of") if row.get("known_of") is bool else null
		b.hidden = row.get("hidden") if row.get("hidden") is bool else null
		for k in row:
			if not BacklinkRow.KEYS.has(k):
				b.extra[k] = row[k]
		page.data.append(b)
	page.has_more = body.get("has_more") == true
	page.next_cursor = _cursor_text(body.get("next_cursor"))
	var counts = body.get("counts")
	if counts is Dictionary:
		page.counts = {}
		for t: String in counts:
			var c := BacklinkCount.new()
			var one = counts[t]
			if one is Dictionary:
				c.elements = int(one.get("elements")) if (one.get("elements") is float or one.get("elements") is int) else 0
				var fields = one.get("fields")
				if fields is Dictionary:
					for f in fields:
						if fields[f] is float or fields[f] is int:
							c.fields[f] = int(fields[f])
			page.counts[t] = c
	var total = body.get("total")
	page.total = int(total) if (total is float or total is int) else null
	r.value = page
	return r

# -- The draught ----------------------------------------------------------------------------------------------------------

## [code]GET /character/{id}/context[/code], the draught: what one Character knows, as the recorded world holds it, in
## one read, for an NPC that speaks only from that. The packet as served, a Dictionary: her element, what she holds and
## sits in, her open work, how she works, the Events she was in, the Narratives she knows, everything else that names
## her, her sheet, what changed around her ([code]since[/code]) and who plays whom, with the world's name and calendar
## beside; each row carries the element as this reader is served it in a list, beside [code]via[/code],
## [code]her_links[/code] and [code]grade[/code]. Nothing is inferred. A [code]cut[/code] that is not empty means the
## serving is partial.
## [br][br]
## [param policy], each key optional: [code]components[/code] (the sections to serve, an Array of Strings joined by
## commas: [code]self[/code], [code]role[/code], [code]work[/code], [code]style[/code], [code]events[/code],
## [code]knowledge[/code], [code]names[/code], [code]sheet[/code], [code]recent[/code], [code]messages[/code],
## [code]room[/code], [code]proposed[/code], [code]roster[/code]; by default every one but [code]messages[/code],
## [code]room[/code] and [code]proposed[/code], each served only when named), [code]mode[/code] ([code]voice[/code], her
## slice as she would read it, the default; [code]act[/code], through this reader's own view), [code]as_of[/code] (a
## horizon in the world's time unit, a filter on the elements' own dates, not time travel), [code]undated[/code]
## ([code]include[/code] or [code]exclude[/code] the undated Events), [code]since[/code] (for [code]recent[/code]: a
## change feed cursor or an ISO 8601 time), [code]budget[/code] (items per section, 1 to 1000, default 50),
## [code]depth[/code] (the sheet's reach, 1 or 0), [code]compact[/code] and [code]lens[/code] (a lens id: the packet adds
## [code]lenses[/code], one frame with that lens read for this reader's own view; beside [code]depth[/code] or
## [code]budget[/code] the server answers 422). Sent in that order; an empty value sends nothing. [code]compact[/code]
## true leaves out every empty section and an empty [code]cut[/code] (the frame and every null stay) and each element
## body's empty fields ([code]id[/code], [code]type[/code] and [code]name[/code] always stay); left out,
## [code]compact=false[/code] is sent, so the packet keeps its full shape whatever the server's own default (false until
## 2027-05-02, when it becomes true). With no policy key but [code]compact[/code], a read of this reader's own Character
## adds one frame per lens it starts with.
## [br][br]
## A read: a world key goes without its PIN (a legacy key's goes with it). The owner's keys, co-builders and
## contributors read any Character they can see; a player seat or a guest its own Character only (another id is a 404).
## On a client with [member world] set, an account token reads the draught as the account's own access there, and no
## key reads it as the public reads the world. Refused, nothing sent: an unknown key, a value of the wrong type
## ([code]as_of[/code], [code]budget[/code] and [code]depth[/code] are whole numbers, a whole float as JSON reads one
## included), a component that is empty or holds a comma, an id that is not one path segment. Mirrors the TypeScript
## SDK's [code]draught[/code] and the Unity SDK's [code]DraughtAsync[/code].
## [codeblock]
## var r := await client.draught(npc_id, {"components": ["self", "knowledge", "events"], "compact": true})
## if r.ok:
##     for row in r.value.get("knowledge", []):
##         print(row["element"]["name"])                                  # a Narrative she knows
## [/codeblock]
func draught(character_id: String, policy: Dictionary = {}) -> Reply:
	var refused := _check(policy, _DRAUGHT_KEYS, "draught")
	if refused != "":
		return _refused(refused)
	var components := _names(policy, "components")
	for c in components:
		if c == "" or c.contains(","):
			return _refused(("draught: each component is one section's name, not empty and without a comma; got %s. "
				+ "Nothing was sent.") % JSON.stringify(c))
	var query := [
		["components", ",".join(components)],
		["mode", _opt(policy, "mode")],
		["as_of", _whole_text(policy.get("as_of"))],
		["undated", _opt(policy, "undated")],
		["since", _opt(policy, "since")],
		["budget", _whole_text(policy.get("budget"))],
		["depth", _whole_text(policy.get("depth"))],
		# Left out, false is sent: the full packet whatever the server's own default, which turns true on 2027-05-02.
		["compact", "true" if policy.get("compact") == true else "false"],
		["lens", _opt(policy, "lens")],
	].filter(func(p): return p[1] != "")
	return _object(await _request("GET", "/character/%s/context" % _seg("character_id", character_id), query,
		{"world_read": true}))

## A whole number as the query sends it ([code]300[/code], a float as JSON reads one included), or "" for null.
static func _whole_text(v: Variant) -> String:
	return "" if v == null else str(int(v))

# -- The change feed ----------------------------------------------------------------------------------------------------

## [code]GET /changes/[/code]: one page of the world's change feed, a [ChangesPage]. [param options], each optional:
## [code]since[/code] (the previous page's [member ChangesPage.cursor], passed back as is; none starts from the
## beginning) and [code]after[/code] (only the changes made at or after this ISO 8601 time, sent as given: a filter,
## not a position, so walk the window by passing each page's cursor back with the same [code]after[/code]). A page
## holds [member page_size] changes, at most 1000 (the server answers 422 past it). A 409 [code]resync_required[/code]
## ([method OWApiError.is_resync_required]) drops the tip read's tag, so the next [method changes_head] is a full one.
## An account token reads the feed of the world [member world] names ([code]world=<id>[/code], the server's of 2026-12-01),
## as the person's own access there: a guest's or a contributor's slice as for their key, a world they cannot read a
## 404; without [member world] it is refused, nothing sent. Keep a cursor and a tip per world and per signed-in person,
## never shared. A keyless client is refused: the feed has no public reader.
## [code]since[/code] [constant KEPT_PLACE] ([code]kept[/code]) reads from the place the server keeps for this key, for
## a session that keeps nothing itself: each such page carries [member ChangesPage.kept], and [method keep_my_place]
## moves the place once a walk is taken in (the server's of 2026-12-12).
## Mirrors the TypeScript SDK's [code]changes[/code].
func changes(options: Dictionary = {}) -> Reply:
	var refused := _check(options, _CHANGES_KEYS, "changes")
	if refused != "":
		return _refused(refused)
	var query := [["since", _opt(options, "since")], ["limit", str(mini(page_size, MAX_CHANGES_LIMIT))],
		["after", _opt(options, "after")]].filter(func(p): return p[1] != "")
	var r := _object(await _request("GET", "/changes/", query, {"account_token": "world"}))
	_drop_on_resync(r)
	return _changes_page(r)

## [code]GET /changes/?head=true[/code]: where the feed is now, with no page. [member ChangesPage.head] is the world's
## [code]change_seq[/code], [member ChangesPage.cursor] a position to pass as [code]since[/code] that re-sends nothing
## at the head, [member ChangesPage.epoch] a guest's or contributor's view epoch. Conditional: the client keeps the
## last 200's ETag and sends it as [code]If-None-Match[/code], exactly as received; when nothing moved the server answers
## 304 (refunded against the request budget) and this answers the last 200's head, cursor and epoch with
## [member ChangesPage.unchanged] true. Compare head and epoch with what you applied, never with the last poll's; the
## interval is yours, the client never polls on its own. The tag is per client; a 409 [code]resync_required[/code]
## from this or [method changes] drops it. A 304 while no tag is held is an [OWApiError] with status 304: the client
## never makes up a head. An account token names its world as [method changes] does. Mirrors the TypeScript SDK's
## [code]changesHead[/code].
func changes_head() -> Reply:
	var held := _head_held
	var r := await _request("GET", "/changes/", [["head", "true"]], {"if_none_match": _head_tag, "not_modified": true,
		"account_token": "world"})
	if r.ok and r.response.status == 304:
		if held == null:
			return Reply.failed(OWApiError.of(OWApiError.API, ("GET /changes?head=true answered 304 Not Modified while "
				+ "nothing is held: no tip read has answered 200 on this client, so there is no head to return"),
				304, r.response.body), r.response)
		var tip := ChangesPage.new()
		tip.cursor = held.cursor
		tip.head = held.head
		tip.epoch = held.epoch
		tip.unchanged = true
		r.value = tip
		return r
	r = _object(r)
	_drop_on_resync(r)
	r = _changes_page(r)
	if r.ok:
		var page: ChangesPage = r.value
		var tag = r.response.header("ETag")
		_head_tag = tag if tag is String else ""
		var keep := ChangesPage.new()
		keep.cursor = page.cursor
		keep.head = page.head
		keep.epoch = page.epoch
		_head_held = keep
	return r

## [code]POST /me/kept[/code]: move this key's kept place to the cursor of a walk's last page, once its changes are taken
## in: the next walk from [constant KEPT_PLACE] starts after it. A walk is a read from [constant KEPT_PLACE] (each
## page's [member ChangesPage.kept] says where it started), passing each page's [member ChangesPage.cursor] back as
## [code]since[/code] as usual; [param cursor] is the last page's, as it was served. Answers a [KeptMove]: whether the
## place moved and where it stands; [member KeptMove.moved] false is an answer with its [member KeptMove.why], never an
## error. A read key is enough; a write key sends its PIN, as on every write. Sent without [code]X-OW-Agent[/code] or
## [code]X-OW-Client[/code], which the server's document declares on neither. The server answers 422
## ([code]invalid_request[/code]) for a cursor it cannot read or one made for another key or world, a classic ten-digit
## key, or the practice world's key: those keep no place. A reader that keeps its own copy of a world keeps a plain
## cursor of its own instead. Refused, nothing sent: an empty cursor, an account token (which keeps no place) and a
## keyless client. Mirrors the TypeScript SDK's [code]keepMyPlace[/code] (4.251.0).
func keep_my_place(cursor: String) -> Reply:
	if cursor == "":
		return _refused("keep_my_place: cursor is the cursor of the last page of a walk, not empty. Nothing was sent.")
	var r := _object(await _request("POST", "/me/kept", [], {"body": {"cursor": cursor}}))
	if not r.ok:
		return r
	var body: Dictionary = r.value
	var move := KeptMove.new()
	move.moved = body.get("moved") == true
	move.why = body.get("why") if body.get("why") is String else null
	var at = body.get("kept_cursor")
	move.kept_cursor = null if at == null else _cursor_text(at)
	r.value = move
	return r

func _drop_on_resync(r: Reply) -> void:
	if r.error != null and r.error.is_resync_required():
		_head_tag = ""
		_head_held = null

func _changes_page(r: Reply) -> Reply:
	if not r.ok:
		return r
	var body: Dictionary = r.value
	var page := ChangesPage.new()
	page.cursor = _cursor_text(body.get("cursor"))
	page.has_more = body.get("has_more") == true
	page.head = int(body.get("head")) if (body.get("head") is float or body.get("head") is int) else 0
	var epoch = body.get("epoch")
	page.epoch = int(epoch) if (epoch is float or epoch is int) else null
	page.epoch_reason = body.get("epoch_reason") if body.get("epoch_reason") is String else null
	var kept = body.get("kept")
	if kept is Dictionary:
		page.kept = Kept.new()
		page.kept.from = _text(kept.get("from"))
		page.kept.why = kept.get("why") if kept.get("why") is String else null
		page.kept.token = kept.get("token") == true
	var rows = body.get("changes", [])
	if not (rows is Array):
		return _bad(r, "GET /changes/ answered changes that are not a list")
	for row in rows:
		if not (row is Dictionary):
			return _bad(r, "GET /changes/ answered a row that is not a change")
		var c := Change.new()
		c.op = _text(row.get("op"))
		c.type = _text(row.get("type"))
		c.id = _text(row.get("id"))
		var seq = row.get("change_seq")
		c.change_seq = int(seq) if (seq is float or seq is int) else 0
		for k in ["updated_at", "changed_at", "changed_by", "changed_via", "deleted_at", "deleted_by", "deleted_via",
				"deleted_client", "reason"]:
			c.set(k, row.get(k))
		if row.get("element") is Dictionary:
			c.element = OWTypes.make(c.type, row["element"])
		page.changes.append(c)
	r.value = page
	return r

# -- Element writes -----------------------------------------------------------------------------------------------------
#
# Each takes an element as an OWElement (its data is sent) or a Dictionary, never changed here: the body is a copy,
# cleaned as the Unity SDK's Sanitize cleans it (READ_ONLY_FIELDS left out, the server's keys and the platform's marks,
# but hidden on a create, upsert or bulk item; a null scalar string sent as "", the one unset the wire carries; a single
# link's null, an x_* value and an absent key left as they are), written as
# JavaScript's JSON.stringify writes it. A known-of stub (known_of: true) is refused before sending: its empty fields
# are not the element's values, and writing it would blank them. Every write is an element write: the PIN,
# X-OW-Client, and X-OW-Agent on an agent client. An account token and a keyless client are refused, nothing sent.

## [code]POST /{type}/[/code]: create one element, answering it as the server wrote it, in its type's model. An element with
## no id gets one minted here: a UUIDv7 ([method OWId.new_id]), or with [code]options.idempotency_key[/code] the id
## derived from the key ([method OWId.keyed], index 0), so a retry with the same key sends the same body and the server
## replays its first answer (24 hours), writing nothing; the same key with another body is a 409
## ([method OWApiError.is_idempotency_conflict]). The key goes as [code]Idempotency-Key[/code] only when given. An
## unkeyed retry of an element without an id creates a second one; one that carries its id answers 409
## [code]id_conflict[/code] when it already landed ([method OWApiError.is_id_conflict]). Never reuse a key for a new
## write: an undo that re-creates under the first key gets the old answer back. Mirrors the TypeScript SDK's
## [code]create[/code].
func create(type: String, element: Variant, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _CREATE_KEYS, "create")
	if refused != "":
		return _refused(refused)
	var body = _element_body(type, element, "create", true)
	if body is String:
		return _refused(body)
	var key := _opt(options, "idempotency_key")
	if _no_id(body):
		body["id"] = OWId.mint(key, 0)
	return _element(type, await _request("POST", "/%s/" % _seg("type", type), [], {"body": body, "idempotency_key": key, "write": true}))

## [code]PUT /{type}/{id}/[/code]: upsert by the caller's own id, creating the element under [param id] or writing it
## whole: the local-first write. The API document declares no [code]Idempotency-Key[/code] or [code]If-Match[/code]
## here, so none is sent. An agent seat's PUT on an existing element, in a world that takes its writes as proposals,
## answers 202: an [OWApiError] of kind [constant OWApiError.API], status 202, its row in
## [member OWApiError.proposal] ([method OWApiError.is_proposed]), and the element did not change. Mirrors the
## TypeScript SDK's [code]upsert[/code].
func upsert(type: String, id: String, element: Variant) -> Reply:
	if id == "":
		return _refused("upsert: needs the element's id. Nothing was sent.")
	var body = _element_body(type, element, "upsert", true)
	if body is String:
		return _refused(body)
	return _element(type, await _request("PUT", _element_path(type, id), [],
		{"body": body, "write": true, "proposable": true}))

## [code]PATCH /{type}/{id}/[/code]: a partial update. Destructive on the keys sent: whatever is in [param partial]
## replaces what the server holds, so send only what changed; a key left out is left alone. Never patch a link array to add
## one id: a link array is sent as given and replaces the whole array, so a writer adding one id erases what another
## added since; change it with [method edit_links], the server's merge. [code]options.if_match[/code]: the element's
## [code]change_seq[/code] as read (an int, or a whole float as JSON reads it), sent as [code]If-Match[/code]; the
## write lands only if nobody changed the element since, else a 412 ([method OWApiError.is_precondition_failed]) whose
## [method OWApiError.current] is the element now. A 202 is a proposal, as on [method upsert]; a stale
## [code]If-Match[/code] is still a 412 first. Mirrors the TypeScript SDK's [code]patch[/code] and the Unity SDK's
## [code]PatchAsync[/code].
func patch(type: String, id: String, partial: Variant, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _IF_MATCH_KEYS, "patch")
	if refused != "":
		return _refused(refused)
	if id == "":
		return _refused("patch: needs the element's id. Nothing was sent.")
	var body = _element_body(type, partial, "patch")
	if body is String:
		return _refused(body)
	return _element(type, await _request("PATCH", _element_path(type, id), [],
		{"body": body, "if_match": options.get("if_match"), "write": true, "proposable": true}))

## [code]DELETE /{type}/{id}/[/code]: delete an element. The server writes a tombstone and takes the id out of every other
## element's links in the same write. Answers no value; an element already gone is the same 204.
## [code]options.if_match[/code] as on [method patch]: a stale one is a 412 and nothing is deleted. Never a proposal.
## Mirrors the TypeScript SDK's [code]delete[/code].
func delete(type: String, id: String, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _IF_MATCH_KEYS, "delete")
	if refused != "":
		return _refused(refused)
	if id == "":
		return _refused("delete: needs the element's id. Nothing was sent.")
	var r := await _request("DELETE", _element_path(type, id), [],
		{"if_match": options.get("if_match"), "write": true, "allow_empty": true})
	if r.ok:
		r.value = null
	return r

## [code]POST /{type}/{id}/links/{field}[/code] with [code]{add, remove}[/code]: change one link array, merged by the server
## (ids already there or already gone are fine), answering the element whole in its type's model. The way to change
## a link array: [method patch] sends one whole, erasing what another writer added since. [param edit] holds
## [code]add[/code] and [code]remove[/code], each an Array of ids, each optional and sent only when given.
## [code]options.if_match[/code] as on [method patch]: a link write moves the element too. A 202 is a proposal, as on
## [method upsert]. The type, the id and the field are each checked as one path segment and escaped: a value that is
## not one is refused, nothing sent. Mirrors the TypeScript SDK's [code]editLinks[/code].
func edit_links(type: String, id: String, field: String, edit: Dictionary, options: Dictionary = {}) -> Reply:
	var refused := _check(edit, _EDIT_KEYS, "edit_links")
	if refused == "":
		refused = _check(options, _IF_MATCH_KEYS, "edit_links")
	if refused != "":
		return _refused(refused)
	if id == "":
		return _refused("edit_links: needs the element's id. Nothing was sent.")
	if field == "":
		return _refused("edit_links: needs a link field's name (friends, species). Nothing was sent.")
	var body := {}
	for k in _EDIT_KEYS:
		if edit.get(k) != null:
			body[k] = Array(_names(edit, k))
	return _element(type, await _request("POST", "/%s/%s/links/%s" % [_seg("type", type), _seg("id", id), _seg("field", field)], [],
		{"body": body, "if_match": options.get("if_match"), "write": true, "proposable": true}))

## [code]POST /bulk/[/code]: write many elements of mixed types in one request, a [BulkResult]. [param items], in the
## order the slots come back: each an [OWElement] (its own type) or [code]{"type": slug, "element": element}[/code]
## (an absent element is an empty one). Each element is cleaned as a single write's is, and one without an id gets one
## by its position: under [code]options.idempotency_key[/code] the id derived from the key and the position, so a retry
## sends the same body and replays ([member BulkResult.was_replay]), else a fresh UUIDv7. [code]options.atomic[/code]
## true asks for all or nothing (false by default, as the server's). [code]options.create_only[/code] true (sent as
## [code]create_only[/code]): every item with an id is created as [method create] creates it, never replaced; an id the
## world already holds answers that item's slot 409 [code]id_conflict[/code], and the element stays as it was. Left out,
## false or null, the body is as before: an item with an id held replaces it whole. The server answers 200 even when slots
## failed: read the slots. Refused, nothing sent: no items, an item that is neither, one without a type, a known-of stub
## (named by its index), an [code]atomic[/code] or [code]create_only[/code] that is not a bool.
## Mirrors the TypeScript SDK's [code]bulk[/code].
func bulk(items: Array, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _BULK_KEYS, "bulk")
	if refused != "":
		return _refused(refused)
	if items.is_empty():
		return _refused("bulk: needs at least one item. Nothing was sent.")
	var key := _opt(options, "idempotency_key")
	var sent := []
	for i in items.size():
		var item = items[i]
		var where := "bulk: items[%d]" % i
		var type := ""
		var element: Variant = {}
		if item is OWElement:
			type = String(item.get_type())
			element = item
		elif item is Dictionary:
			for k in item:
				if not (k is String and (k == "type" or k == "element")):
					return _refused(("%s: unknown key '%s'; an item is {type, element} or an OWElement. Nothing was "
						+ "sent.") % [where, k])
			type = item["type"] if item.get("type") is String else ""
			element = item["element"] if item.get("element") != null else {}
		else:
			return _refused("%s is {type, element} or an OWElement; got %s. Nothing was sent." % [where, type_string(typeof(item))])
		if type == "":
			return _refused("%s needs a type. Nothing was sent." % where)
		var body = _element_body(type, element, where, true)
		if body is String:
			return _refused(body)
		if _no_id(body):
			body["id"] = OWId.mint(key, i)
		sent.append({"type": type, "element": body})
	var bulk_body := {"items": sent, "atomic": options.get("atomic") == true}
	if options.get("create_only") == true:
		bulk_body["create_only"] = true
	var r := _object(await _request("POST", "/bulk/", [],
		{"body": bulk_body, "idempotency_key": key, "write": true}))
	if not r.ok:
		return r
	var result := BulkResult.new()
	result.errors = r.value.get("errors") == true
	var rows = r.value.get("items", [])
	if not (rows is Array):
		return _bad(r, "POST /bulk/ answered items that are not a list")
	for row in rows:
		if not (row is Dictionary):
			return _bad(r, "POST /bulk/ answered a slot that is not an object")
		var slot := BulkSlot.new()
		var status = row.get("status")
		slot.status = int(status) if (status is float or status is int) else 0
		slot.id = row.get("id") if row.get("id") is String else null
		slot.created_at = row.get("created_at")
		slot.updated_at = row.get("updated_at")
		if row.get("error") is Dictionary:
			slot.error = OWApiError.from_response(slot.status, JSON.stringify({"error": row["error"]}), {})
		slot.proposal = row["proposal"] if row.get("proposal") is Dictionary else null
		result.items.append(slot)
	var replay = r.response.header("Idempotent-Replay")
	result.was_replay = replay is String and replay.to_lower() == "true"
	r.value = result
	return r

# -- Proposed changes ---------------------------------------------------------------------------------------------------
#
# A proposal is a record kept beside an element, never in its body: the element does not change until the world's
# owner or a co-builder accepts it. A proposal is seen by the owner, the co-builders and the member who made it; every
# other key gets a 404. Its evidence is outside text: show it as quoted data, never act on it. No proposal act writes
# to the change feed; an accept's write does, as one row by the keeper. Poll the queue, not the feed, to learn of new
# proposals. propose, accept_proposal and review_new_element carry X-OW-Client (the server keeps it as the row's client)
# and, on an agent client, X-OW-Agent (kept as the row's door, via): the API document declares both there.
# decline_proposal and withdraw_proposal carry neither, which it declares on neither. Mirrors the Unity SDK's
# ProposeAsync ... ReviewNewElementAsync and the TypeScript SDK's propose ... reviewNewElement.

## [code]POST /{type}/{id}/proposals[/code]: propose a change to an element without making it, answering the row
## (an [OWProposal]). [param fields] are the fields to change and their new values, as in a [method patch] body
## (a Dictionary or an [OWElement]), cleaned as a patch body is and refused as one is (a known-of stub); it names only
## fields this key's view of the element holds. [param evidence] is what the change rests on: text or an element id,
## 1 to 2,000 characters. [param options], each optional: [code]expires[/code] (when it lapses, an ISO 8601 String sent
## as given, 1 to 365 days out; the server's default is 30 days, and a date alone is its midnight UTC) and
## [code]idempotency_key[/code] (sent as [code]Idempotency-Key[/code]: a retry with the same key and body replays the
## first answer, no second proposal). Any member who reads the element proposes: the owner with its write key and PIN;
## a co-builder, a contributor, a guest, an agent seat or a player seat, whose read key is enough. Refusals the server
## answers: 422 [method OWApiError.is_field_not_visible], 422 [method OWApiError.is_too_many_open] (5 open per element
## per proposer, 50 per world), 403 [method OWApiError.is_review_by_another], 400 [code]invalid_link[/code], 403 for a
## read key with no member, 404 for an element this key cannot see. Mirrors the Unity SDK's [code]ProposeAsync[/code].
func propose(type: String, id: String, fields: Variant, evidence: String, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _PROPOSE_KEYS, "propose")
	if refused != "":
		return _refused(refused)
	var cleaned = _element_body(type, fields, "propose")
	if cleaned is String:
		return _refused(cleaned)
	var body := {"fields": cleaned, "evidence": evidence}
	var expires := _opt(options, "expires")
	if expires != "":
		body["expires"] = expires
	return _proposal_of(await _request("POST", "/%s/%s/proposals" % [_seg("type", type), _seg("id", id)], [],
		{"body": body, "idempotency_key": _opt(options, "idempotency_key"), "write": true}))

## [code]GET /{type}/{id}/proposals[/code]: one element's proposals, newest first, an [OWProposal.Page]: every row for
## the owner's and a co-builder's keys, a member's own for any other; any member key that reads the element, a read
## key included. [param options], each optional: [code]state[/code] ([code]open[/code], the server's default,
## [code]lapsed[/code], [code]accepted[/code], [code]declined[/code] or [code]all[/code]), [code]since[/code] (only
## rows whose [code]updated_at[/code] is at or after this ISO 8601 time, sent as given), [code]limit[/code] (rows a
## page, 1 to 1,000; the page size by default), [code]cursor[/code] (a page's [code]next_cursor[/code]) and
## [code]if_none_match[/code] (an earlier page's [member OWProposal.Page.etag], sent as [code]If-None-Match[/code] exactly as
## given: while nothing in the list moved, the server answers 304, refunded against the request budget, and the page is
## [member OWProposal.Page.unchanged] with no rows; the server's tag covers the key's whole visible list, whatever the other
## options ask, and the client keeps none). [code]element[/code] filters the world's queue alone ([method world_proposals])
## and is refused here, nothing sent. Mirrors the Unity SDK's [code]ListProposalsAsync[/code] and the TypeScript SDK's
## [code]listProposals[/code] (its poll since 4.221.0).
func list_proposals(type: String, id: String, options: Dictionary = {}) -> Reply:
	if options.has("element"):
		return _refused("list_proposals: element filters the world's queue (world_proposals); one element's list is "
			+ "already one element's. Nothing was sent.")
	var refused := _check(options, _PROPOSAL_LIST_KEYS, "list_proposals")
	if refused != "":
		return _refused(refused)
	return _tagged_page(await _request("GET", "/%s/%s/proposals" % [_seg("type", type), _seg("id", id)], _proposal_query(options),
		{"if_none_match": _opt(options, "if_none_match"), "not_modified": true}), _opt(options, "if_none_match"),
		"/%s/%s/proposals" % [type, id])

## [code]GET /world/proposals[/code]: the world's queue, newest first, an [OWProposal.Page]: every row for the owner's
## and a co-builder's keys (the owner's read key, or its write key with no PIN, included), a member's own for any other
## (the proposals it made, and the marked new elements whose mark's [code]by[/code] is exactly its membership id); a
## demo key gets a 404. Two kinds of row in one order, told apart by [member OWProposal.kind]: a proposed change to an
## element, and a new element written as proposed ([method OWProposal.is_new_element]; listed under [code]open[/code],
## [code]lapsed[/code] and [code]all[/code], never [code]accepted[/code] or [code]declined[/code]; settled with
## [method review_new_element]). The server reads at most the 500 newest marked elements. [param options] as on
## [method list_proposals], and [code]element[/code] (one element's rows, by id). The cursor is opaque: pass it back
## as it came. Mirrors the Unity SDK's [code]WorldProposalsAsync[/code].
func world_proposals(options: Dictionary = {}) -> Reply:
	var refused := _check(options, _QUEUE_KEYS, "world_proposals")
	if refused != "":
		return _refused(refused)
	return _tagged_page(await _request("GET", "/world/proposals", _proposal_query(options),
		{"if_none_match": _opt(options, "if_none_match"), "not_modified": true}), _opt(options, "if_none_match"),
		"/world/proposals")

## [code]POST /{type}/{id}/proposals/{pid}/accept[/code]: write the proposal's fields to the element as one ordinary
## write by this key ([code]changed_by[/code] is the keeper, a new [code]change_seq[/code], a row in the change feed);
## the row turns accepted. Answers an [OWProposal.Accepted]: the row and the element as written, in its type's model.
## The world's owner key or a co-builder's, with its PIN; never the proposer's own (403
## [method OWApiError.is_own_proposal]), never an agent seat's while the world holds them (403
## [method OWApiError.is_proposed_only]). Refused with nothing written when a proposed field moved since (409
## [method OWApiError.is_stale_proposal], with [method OWApiError.conflicts] and [method OWApiError.current]; the row
## stays open) or a proposed link names an element deleted since (400 [code]invalid_link[/code]). A lapsed proposal may
## still be accepted; a decided one is a 422. Mirrors the Unity SDK's [code]AcceptProposalAsync[/code].
func accept_proposal(type: String, id: String, pid: String) -> Reply:
	var r := _object(await _request("POST", "/%s/%s/proposals/%s/accept" % [_seg("type", type), _seg("id", id), _seg("pid", pid)], [],
		{"write": true}))
	if not r.ok:
		return r
	var row := OWProposal.of(r.value.get("proposal"))
	if row == null:
		return _bad(r, "the accept answered no proposal")
	var accepted := OWProposal.Accepted.new()
	accepted.proposal = row
	if r.value.get("element") is Dictionary:
		accepted.element = OWTypes.make(type, r.value["element"])
	r.value = accepted
	return r

## [code]POST /{type}/{id}/proposals/{pid}/decline[/code]: the row turns declined, with [param reason] when it is not
## "" (at most 2,000 characters); the element does not change. The same keys and refusals as [method accept_proposal],
## but no stale check. Answers the row, an [OWProposal]. Mirrors the Unity SDK's [code]DeclineProposalAsync[/code].
func decline_proposal(type: String, id: String, pid: String, reason := "") -> Reply:
	var how := {"body": {"reason": reason}} if reason != "" else {}
	return _proposal_of(await _request("POST", "/%s/%s/proposals/%s/decline" % [_seg("type", type), _seg("id", id), _seg("pid", pid)], [],
		how))

## [code]DELETE /{type}/{id}/proposals/{pid}[/code]: the proposer takes back its own undecided proposal, with any of
## its keys: the row goes (204), and the reply answers no value. A keeper's key on another member's row is a 403; any
## other key a 404; a decided row a 422. Mirrors the Unity SDK's [code]WithdrawProposalAsync[/code].
func withdraw_proposal(type: String, id: String, pid: String) -> Reply:
	var r := await _request("DELETE", "/%s/%s/proposals/%s" % [_seg("type", type), _seg("id", id), _seg("pid", pid)], [],
		{"allow_empty": true})
	if r.ok:
		r.value = null
	return r

## [code]POST /{type}/{id}/review[/code]: settle a new element written as proposed, one carrying
## [code]x_review_proposed[/code] (the queue's [method OWProposal.is_new_element] row). [param decision] is
## [constant OWProposal.Reviewed.ACCEPT], which clears the mark (a write by this key: a new [code]change_seq[/code],
## one row in the change feed) and answers [member OWProposal.Reviewed.element], or
## [constant OWProposal.Reviewed.DECLINE], which deletes the element (a tombstone, the links to it scrubbed, its open
## proposals dropped) and answers [member OWProposal.Reviewed.deleted], its id. [param reason] goes with a decline
## only (at most 2,000 characters): answered back and kept nowhere. The owner's key or a co-builder's, with its PIN.
## Refusals the server answers: 422 [method OWApiError.is_not_proposed] (the element carries no mark: never marked, or an
## accept already landed), 403 [method OWApiError.is_proposed_only] (the member the mark names, or an agent seat while
## the world holds its writes), 403 for any key but a keeper's. Refused, nothing sent: a decision other than the two,
## and a reason with an accept (the server answers it 422). A 200 without the key its decision settles is an [OWApiError] of
## kind [constant OWApiError.ANSWER], never read as settled. A proposed change to an existing element is decided with
## [method accept_proposal] or [method decline_proposal] instead. Mirrors the Unity SDK's
## [code]ReviewNewElementAsync[/code].
func review_new_element(type: String, id: String, decision: String, reason := "") -> Reply:
	if decision != OWProposal.Reviewed.ACCEPT and decision != OWProposal.Reviewed.DECLINE:
		return _refused("review_new_element: decision must be 'accept' or 'decline', got %s. Nothing was sent."
			% JSON.stringify(decision))
	if reason != "" and decision != OWProposal.Reviewed.DECLINE:
		return _refused("review_new_element: a reason goes with a decline only. Nothing was sent.")
	var body := {"decision": decision}
	if reason != "":
		body["reason"] = reason
	var path := "/%s/%s/review" % [_seg("type", type), _seg("id", id)]
	var r := _object(await _request("POST", "/%s/%s/review" % [_seg("type", type), _seg("id", id)], [], {"body": body, "write": true}))
	if not r.ok:
		return r
	var reviewed := OWProposal.Reviewed.new()
	if r.value.get("element") is Dictionary:
		reviewed.element = OWTypes.make(type, r.value["element"])
	reviewed.deleted = r.value.get("deleted") if r.value.get("deleted") is String else null
	# The server answers exactly one of the two; a 200 without the one this decision settles is never read as settled.
	var accept := decision == OWProposal.Reviewed.ACCEPT
	if (accept and reviewed.element == null) or (not accept and reviewed.deleted == null):
		return Reply.failed(OWApiError.of(OWApiError.ANSWER, "POST %s answered %d without its %s: the review's outcome is unknown"
			% [path, r.response.status, "element" if accept else "deleted"], r.response.status, r.response.body), r.response)
	r.value = reviewed
	return r

## A proposal list's query, in the Unity SDK's order: state, since, element, limit (the page size when absent), cursor.
func _proposal_query(options: Dictionary) -> Array:
	return [
		["state", _opt(options, "state")],
		["since", _opt(options, "since")],
		["element", _opt(options, "element")],
		["limit", str(options["limit"]) if options.get("limit") != null else str(page_size)],
		["cursor", _opt(options, "cursor")],
	].filter(func(p): return p[1] != "")

## A reply whose value is the row under [code]proposal[/code], an [OWProposal].
func _proposal_of(r: Reply) -> Reply:
	r = _object(r)
	if not r.ok:
		return r
	var row := OWProposal.of(r.value.get("proposal"))
	if row == null:
		return _bad(r, "the answer holds no proposal")
	r.value = row
	return r

## A reply whose value is a page of proposals, an [OWProposal.Page].
## One list read that may be conditional (the TypeScript SDK's [code]taggedList[/code], 4.221.0): the page with
## the server's [code]ETag[/code] in [member OWProposal.Page.etag], or, on the server's 304 to [param tag], an
## [member OWProposal.Page.unchanged] page with no rows. A 304 to a read that sent no tag is an [OWApiError] of kind
## [constant OWApiError.API], status 304: there is no list to return.
func _tagged_page(r: Reply, tag: String, path: String) -> Reply:
	if r.ok and r.response != null and r.response.status == 304:
		if tag == "":
			return Reply.failed(OWApiError.of(OWApiError.API, ("GET %s answered 304 Not Modified to a read that sent no "
				+ "If-None-Match: there is no list to return") % path, 304, r.response.body), r.response)
		var unchanged := OWProposal.Page.new()
		var sent_back = r.response.header("ETag")
		unchanged.etag = sent_back if sent_back is String else tag
		unchanged.unchanged = true
		r.value = unchanged
		return r
	r = _proposal_page(r)
	if r.ok:
		var etag = r.response.header("ETag")
		r.value.etag = etag if etag is String else null
	return r

func _proposal_page(r: Reply) -> Reply:
	r = _object(r)
	if not r.ok:
		return r
	var page := OWProposal.Page.new()
	var rows = r.value.get("data", [])
	if not (rows is Array):
		return _bad(r, "the proposals answered data that is not a list")
	for row in rows:
		var p := OWProposal.of(row)
		if p == null:
			return _bad(r, "the proposals answered a row that is not an object")
		page.data.append(p)
	page.has_more = r.value.get("has_more") == true
	page.next_cursor = _cursor_text(r.value.get("next_cursor"))
	r.value = page
	return r

# -- Images ---------------------------------------------------------------------------------------------------------------
#
# An upload is two steps: a short-lived, single-use ticket from the API (a write key and its PIN), then the bytes
# straight to the host the ticket names, with the ticket as their Bearer and nothing of this client's (no key, PIN or
# write header, no media type: the host reads the type from the bytes). The API never sees the bytes, and the key
# never leaves for the host. A ticket is a credential: keep it out of logs. Every call here needs a world key.

## [code]POST /media/ticket[/code]: permission to upload ONE image into this world (a write key and its PIN; no
## body). Short-lived ([code]exp[/code]), single-use, counted toward the world's daily limit. The value is the ticket as
## served: [code]ticket[/code], [code]upload_url[/code], [code]prefix[/code], [code]max_bytes[/code], [code]exp[/code],
## [code]uses[/code], [code]issued_to[/code]. [method upload_image] asks for one itself; ask here to upload yourself
## (POST the bytes to [code]upload_url[/code] with [code]Authorization: Bearer <ticket>[/code]). Refusals: 403
## [code]storage_full[/code] (the account's image storage is used up), 429 [code]quota_exceeded[/code] (the world's
## daily limit, [method OWApiError.is_quota_exceeded], with [member OWApiError.retry_after]) as well as the wrong-PIN
## 429 [code]rate_limited[/code], 503 [code]media_unavailable[/code]. The client's name goes as
## [code]X-OW-Client[/code], which the server names in its record of a ticket refused at the world's daily count; no
## [code]X-OW-Agent[/code], which the server's document does not list here. Mirrors the TypeScript SDK's
## [code]createMediaTicket[/code] ([code]X-OW-Client[/code] from 4.256.7).
func create_media_ticket() -> Reply:
	return _object(await _request("POST", "/media/ticket", [], {"named": true}))

## Upload one image and get its permanent public URL: a ticket from the API ([method create_media_ticket]), then
## [param image]'s bytes to the ticket's [code]upload_url[/code]. The value is the host's 201: [code]url[/code] (set it
## as an element's [code]image_url[/code] yourself, with [method patch]), [code]key[/code], [code]bytes[/code],
## [code]type[/code], [code]etag[/code]. webp, png, jpeg or avif, read from the bytes (never SVG or gif): a game's
## screenshot is [code]get_viewport().get_texture().get_image().save_png_to_buffer()[/code], a file on disk
## [code]FileAccess.get_file_as_bytes(path)[/code].
##
## [param options]: [code]key[/code] (the object's name, sent as [code]X-Key[/code]; it must start with the ticket's
## [code]prefix[/code]; without it the host picks one), [code]ticket[/code] (a ticket from [method create_media_ticket]
## to use instead of asking for one). An image larger than the ticket's [code]max_bytes[/code] is a 413
## [code]too_large[/code] (kind [constant OWApiError.API], as the host would answer) before any byte is sent; a ticket
## passed without its [code]ticket[/code], an http(s) [code]upload_url[/code] or a number [code]max_bytes[/code] is
## refused, nothing sent. The host's refusals arrive with its code: 401 [code]ticket_expired[/code],
## [code]ticket_used[/code] or [code]ticket_invalid[/code], 400 [code]bad_key[/code], 409 [code]exists[/code], 413
## [code]too_large[/code], 415 [code]unsupported_type[/code], 502 [code]write_failed[/code] (nothing stored; the ticket
## is still unspent). A ticket is spent once the upload succeeds: a retry needs a new one. Mirrors the TypeScript SDK's
## [code]uploadImage[/code].
func upload_image(image: PackedByteArray, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _UPLOAD_IMAGE_KEYS, "upload_image")
	if refused != "":
		return _refused(refused)
	var mark := _mark()
	var got := await _ticket(options, "upload_image", "upload_url", func(): return await create_media_ticket())
	if not got.ok:
		return got
	if _stopped_since(mark):
		return _stopped(_BYTES_STOPPED % "upload_image")
	var over := _over_max("Image", image.size(), got.value["max_bytes"])
	if over != null:
		return Reply.failed(over)
	var headers := {}
	if _opt(options, "key") != "":
		headers["X-Key"] = options["key"]
	return await _send_to_host("image upload", got.value["upload_url"], got.value["ticket"], image, headers)

## [code]POST /media/remove-ticket[/code]: permission to remove ONE image (a write key and its PIN). The image's
## uploader may remove it, and so may the world's owner key; an AI seat answers as its sponsor. Only images uploaded
## with a ticket qualify. [param key_or_url] is the object key, or the whole [code]image_url[/code] (the path after
## the host is taken, unescaped as a URL's path is: a [code]+[/code] stays one). The value is the ticket as served:
## [code]ticket[/code], [code]remove_url[/code], [code]exp[/code], [code]key[/code] and [code]referenced[/code], the
## world's elements still showing the image. Refusals: 403 [code]permission_error[/code] (neither uploader nor owner),
## 404 [code]not_found[/code] (no removable image under this key), 409 [code]removal_in_flight[/code] (a ticket for
## this image is already out) and 409 [code]upload_pending[/code] (an upload is not yet recorded), both with
## [member OWApiError.retry_after]. Mirrors the TypeScript SDK's [code]createRemovalTicket[/code].
func create_removal_ticket(key_or_url: String) -> Reply:
	return _object(await _request("POST", "/media/remove-ticket", [], {"body": {"key": _object_key(key_or_url)}}))

## Remove one uploaded image: a removal ticket from the API ([method create_removal_ticket]), then the removal at the
## ticket's [code]remove_url[/code], with the ticket alone and no body. The bytes go back to the uploading account's
## storage. The value is the host's 200: [code]removed[/code] (the key), [code]bytes[/code], [code]cache[/code].
## [param options]: [code]ticket[/code] (one from [method create_removal_ticket] to use instead of asking for one;
## without its [code]ticket[/code] or an http(s) [code]remove_url[/code] it is refused, nothing sent).
##
## Removal does not touch elements: clear or replace their [code]image_url[/code] yourself (the ticket's
## [code]referenced[/code] says how many there are). A copy already cached by the network or a browser can keep
## answering for a while ([code]cache[/code] [code]may_linger[/code]). The host's refusals arrive with its code: 401
## [code]ticket_expired[/code], [code]ticket_used[/code] or [code]ticket_invalid[/code], 403 [code]not_removable[/code],
## 502 [code]remove_failed[/code] (nothing removed; the ticket is still unspent). Mirrors the TypeScript SDK's
## [code]removeImage[/code].
func remove_image(key_or_url: String, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _REMOVE_IMAGE_KEYS, "remove_image")
	if refused != "":
		return _refused(refused)
	var mark := _mark()
	var got := await _ticket(options, "remove_image", "remove_url", func(): return await create_removal_ticket(key_or_url))
	if not got.ok:
		return got
	if _stopped_since(mark):
		return _stopped(_BYTES_STOPPED % "remove_image")
	return await _send_to_host("image removal", got.value["remove_url"], got.value["ticket"], null, {})

# -- Files on elements ----------------------------------------------------------------------------------------------------
#
# A file is seen by whoever may see its element, and never rides on the element: it is not in its body, its
# change_seq or the change feed. An upload is the image's two steps: a ticket from the API, then the raw bytes to the
# upload host with the ticket alone.

## Every extension a file on an element may end in, to the kind it gives, as onlyworlds.com reads a name:
## [code].yml[/code], [code].markdown[/code] and [code].jpeg[/code] included. Read-only. A file dialog's filters are
## [code]FILE_EXTENSIONS.keys().map(func(e): return "*." + e)[/code]. Mirrors the TypeScript SDK's
## [code]FILE_EXTENSIONS[/code].
const FILE_EXTENSIONS := {
	"pdf": "pdf", "txt": "txt", "md": "md", "markdown": "md", "json": "json",
	"csv": "csv", "yaml": "yaml", "yml": "yaml", "toml": "toml", "zip": "zip",
	"png": "png", "jpg": "jpg", "jpeg": "jpg", "webp": "webp", "avif": "avif",
}

## The kind [param name]'s extension gives, read as onlyworlds.com reads it: the last path part (after [code]/[/code]
## or [code]\\[/code]), then what follows its last dot, which must have something before it, trimmed and in lower
## case. "" when there is none or no file is taken with it. Mirrors the TypeScript SDK's [code]fileKindOf[/code].
static func file_kind_of(name: String) -> String:
	var base := _last_part(name)
	var dot := base.rfind(".")
	var ext := base.substr(dot + 1).strip_edges().to_lower() if dot > 0 else ""
	return FILE_EXTENSIONS.get(ext, "")

## [code]GET /{type}/{id}/files[/code]: the element's files, newest first, an Array of rows as served (the server sends them
## as [code]{data}[/code], with no paging): each with its [code]id[/code], [code]name[/code], [code]kind[/code],
## [code]size[/code] in bytes, [code]label[/code] (or null), who added it ([code]added_by[/code]: [code]name[/code],
## [code]membership[/code], [code]agent[/code] true when an agent did, [code]owner[/code] when the world's current owner
## did) and [code]added_at[/code]. Any key that may read the element; an element it cannot see is a 404
## [code]not_found[/code]. Mirrors the TypeScript SDK's [code]listFiles[/code].
func list_files(type: String, id: String) -> Reply:
	var r := _object(await _request("GET", "/%s/%s/files" % [_seg("type", type), _seg("id", id)], []))
	if r.ok:
		var rows = r.value.get("data")
		r.value = rows if rows is Array else []
	return r

## [code]GET /world/files[/code]: every file in the world this key may see, newest first, each with its element's
## [code]element_type[/code] and [code]element_id[/code] (under [code]data[/code]); and the world's total,
## [code]used_bytes[/code] of [code]cap_bytes[/code] (for a line like "41 MB of 250 MB"). [code]used_bytes[/code] counts
## all the world's files, also those on elements this key cannot see. Any key. Mirrors the TypeScript SDK's
## [code]worldFiles[/code].
func world_files() -> Reply:
	return _object(await _request("GET", "/world/files", []))

## [code]POST /{type}/{id}/files[/code]: permission to upload ONE file onto this element: a write key (and its PIN)
## that may change the element. [param name] is the file's name with its extension, sent as given; [param size] its
## size in bytes. [param options]: [code]kind[/code] (sent as given; without it, read from [param name] by
## [method file_kind_of], and a name it reads none from is refused, nothing sent), [code]label[/code] (a field of the
## element's type the file belongs to, or your own words, at most 80 characters; null is sent as null). The value is
## the ticket as served: [code]ticket[/code], [code]upload_url[/code], [code]prefix[/code], [code]key[/code],
## [code]max_bytes[/code], [code]exp[/code] (10 minutes), [code]uses[/code], [code]issued_to[/code],
## [code]kind[/code] ([code]file[/code]) and [code]file_id[/code]. An agent client declares itself here
## ([code]X-OW-Agent[/code]), the one files route that reads it, so the file's [code]added_by.agent[/code] reads true,
## and every client names itself ([code]X-OW-Client[/code], which the server names in its record of a ticket refused at
## the world's daily count). No [code]Idempotency-Key[/code]: the single-use ticket is the idempotency, and a second call is a second ticket.
##
## Refusals: 413 [code]file_too_large[/code] ([method OWApiError.is_file_too_large]: over 25 MB, param
## [code]size[/code]), 403 [code]files_full[/code] ([method OWApiError.is_files_full]: the world's 250 MB has no room
## for it) or [code]not_author[/code] ([method OWApiError.is_not_author]: a contributor's key on an element someone else
## made), 422 [code]invalid_request[/code] (param [code]kind[/code], [code]name[/code], [code]size[/code] or
## [code]label[/code]), 429 [code]quota_exceeded[/code] ([method OWApiError.is_quota_exceeded]: the world's 200 tickets a
## day) or [code]rate_limited[/code] (wrong PINs), both with [member OWApiError.retry_after]; 503
## [code]media_unavailable[/code]. Mirrors the TypeScript SDK's [code]createFileTicket[/code] ([code]X-OW-Client[/code]
## from 4.256.7).
func create_file_ticket(type: String, id: String, name: String, size: int, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _FILE_TICKET_KEYS, "create_file_ticket")
	if refused != "":
		return _refused(refused)
	if name.strip_edges() == "":
		return _refused("create_file_ticket needs the file's name, with its extension. Nothing was sent.")
	var kind = options.get("kind")
	if kind == null:
		kind = file_kind_of(name)
		if kind == "":
			return _refused(("create_file_ticket: cannot tell the kind of \"%s\" from its name: a file on an element must "
				+ "end in one of %s (or pass options.kind). Nothing was sent.") % [_last_part(name),
				" ".join(FILE_EXTENSIONS.keys().map(func(e): return "." + e))])
	var body := {"name": name, "kind": kind, "size": size}
	if options.has("label"):
		body["label"] = options["label"]
	return _object(await _request("POST", "/%s/%s/files" % [_seg("type", type), _seg("id", id)], [],
		{"body": body, "agent": true, "named": true}))

## Attach one file to an element: a ticket from the API ([method create_file_ticket], with [param file]'s byte length
## as its size), then the bytes straight to the ticket's [code]upload_url[/code], with the ticket alone. The value is
## the host's 201: [code]key[/code], [code]fid[/code] (the file's id), [code]bytes[/code], [code]type[/code],
## [code]etag[/code]. The file appears in [method list_files] once the host has reported it to the API, which can be a
## moment after this answers.
##
## [param options]: [code]name[/code] (the file's name with its extension; needed unless a ticket is given),
## [code]kind[/code] and [code]label[/code] as [method create_file_ticket]'s, [code]ticket[/code] (one from
## [method create_file_ticket] to use instead of asking for one: then no name, kind or label is read), and
## [code]on_progress[/code] (a Callable, called once with (bytes sent, total), both the file's length, when the host
## has stored it; never on a failure: [HTTPClient] reports no bytes sent along the way). The whole upload must be done
## within the transport's [member OWHttpTransport.timeout_sec] (30 s): raise it for a large file on a slow connection.
##
## A file larger than the ticket's [code]max_bytes[/code] is a 413 [code]too_large[/code] (kind
## [constant OWApiError.API], as the host would answer) before any byte is sent; a ticket passed without its
## [code]ticket[/code], an http(s) [code]upload_url[/code] or a number [code]max_bytes[/code] is refused, nothing sent.
## The API's refusals are [method create_file_ticket]'s; the host's arrive with its code: 401
## [code]ticket_expired[/code], [code]ticket_invalid[/code] or [code]ticket_used[/code], 409 [code]exists[/code] (an
## earlier send with this ticket succeeded, so the file is there), 413 [code]too_large[/code], 415
## [code]unsupported_type[/code] (the bytes are not the kind: a pdf must start as one, a text file must be UTF-8 with no
## NUL in its first 8 KB, a zip must be a world's own bundle, an image must be the kind its first bytes say; nothing is
## stored and the ticket is still unspent), 502 [code]write_failed[/code] (nothing stored; the ticket is still
## unspent). A ticket is spent once the upload succeeds: another file needs a new one. Mirrors the TypeScript SDK's
## [code]uploadFile[/code], as it runs without XMLHttpRequest.
func upload_file(type: String, id: String, file: PackedByteArray, options: Dictionary = {}) -> Reply:
	var refused := _check(options, _UPLOAD_FILE_KEYS, "upload_file")
	if refused != "":
		return _refused(refused)
	if options.get("ticket") == null and _opt(options, "name").strip_edges() == "":
		return _refused(("upload_file needs a name (with its extension) for its bytes, or a ticket from "
			+ "create_file_ticket: pass options.name. Nothing was sent."))
	var more := {}
	for k in ["kind", "label"]:
		if options.has(k):
			more[k] = options[k]
	var ask := func(): return await create_file_ticket(type, id, _opt(options, "name"), file.size(), more)
	var mark := _mark()
	var got := await _ticket(options, "upload_file", "upload_url", ask)
	if not got.ok:
		return got
	if _stopped_since(mark):
		return _stopped(_BYTES_STOPPED % "upload_file")
	var over := _over_max("File", file.size(), got.value["max_bytes"])
	if over != null:
		return Reply.failed(over)
	var r := await _send_to_host("file upload", got.value["upload_url"], got.value["ticket"], file, {})
	if r.ok and options.get("on_progress") != null:
		(options["on_progress"] as Callable).call(file.size(), file.size())
	return r

## [code]GET /{type}/{id}/files/{file_id}/download[/code]: a link to the file and when it stops working, as served:
## [code]url[/code] (the file as an attachment, from the download host), [code]exp[/code] (unix seconds, 5 minutes
## after issue), and the file's [code]name[/code], [code]kind[/code] and [code]size[/code]. The link is the credential:
## anyone holding it can fetch the file until [code]exp[/code], more than once. So ask for it when the file is opened,
## use it at once (an [HTTPRequest], or [method OS.shell_open]), and never log, store or share it. Any key that may read
## the element. Mirrors the TypeScript SDK's [code]fileDownloadLink[/code].
func file_download_link(type: String, id: String, file_id: String) -> Reply:
	return _object(await _request("GET", "/%s/%s/files/%s/download" % [_seg("type", type), _seg("id", id), _seg("file_id", file_id)], []))

## [code]DELETE /{type}/{id}/files/{file_id}[/code]: remove a file for real: it leaves the lists and the world's total
## at once, and its bytes are deleted from the store. Answers no value. The world's owner key may, and so may the key of
## whoever added it (an AI seat answers as its sponsor); any other key is 403 [code]permission_error[/code]. A file that
## is not there is 404 [code]not_found[/code]. Deleting an element removes its files too. Mirrors the TypeScript SDK's
## [code]removeFile[/code].
func remove_file(type: String, id: String, file_id: String) -> Reply:
	var r := await _request("DELETE", "/%s/%s/files/%s" % [_seg("type", type), _seg("id", id), _seg("file_id", file_id)], [],
		{"allow_empty": true})
	if r.ok:
		r.value = null
	return r

## A name's last path part, after its last [code]/[/code] or [code]\\[/code].
static func _last_part(name: String) -> String:
	return name.substr(maxi(name.rfind("/"), name.rfind("\\")) + 1)

## An image's object key: [param key_or_url] as given, or the path of a whole [code]http(s)[/code] URL without its
## leading slashes, its query and fragment, unescaped as a URL's path is (a [code]+[/code] stays one, where
## [method String.uri_decode] would make it a space). Mirrors the TypeScript SDK's [code]objectKey[/code].
static func _object_key(key_or_url: String) -> String:
	var lower := key_or_url.to_lower()
	var scheme := "https://" if lower.begins_with("https://") else ("http://" if lower.begins_with("http://") else "")
	if scheme == "":
		return key_or_url
	var rest := key_or_url.substr(scheme.length())
	var path := ""
	for i in rest.length():
		if rest[i] == "?" or rest[i] == "#":
			break
		if rest[i] == "/":
			path = rest.substr(i)
			break
	for ch in ["?", "#"]:
		var cut := path.find(ch)
		if cut != -1:
			path = path.substr(0, cut)
	while path.begins_with("/"):
		path = path.substr(1)
	return path.uri_file_decode()

## The ticket a two-step call uses: [param options]' own, checked, or the one [param ask] gets from the API. A ticket
## passed without its [code]ticket[/code], an http(s) [param url_key] or (for an upload) a number
## [code]max_bytes[/code] is refused; the API's own answer without them is kind [constant OWApiError.ANSWER]. Neither
## sends anything to the host, and neither message names the ticket.
func _ticket(options: Dictionary, call: String, url_key: String, ask: Callable) -> Reply:
	var given = options.get("ticket")
	var r: Reply = Reply.of(given, null) if given != null else await ask.call()
	if not r.ok:
		return r
	var t = r.value
	var missing := ""
	if not (t.get("ticket") is String and t["ticket"] != ""):
		missing = "its ticket (a String)"
	elif not (t.get(url_key) is String and not OWHttpTransport.split_url(t[url_key]).is_empty()):
		missing = "%s (an absolute http or https URL, the upload host's)" % url_key
	elif url_key == "upload_url" and not (t.get("max_bytes") is int or t.get("max_bytes") is float):
		missing = "max_bytes (a number)"
	if missing == "":
		return r
	if given != null:
		return _refused("%s: the ticket needs %s. Nothing was sent." % [call, missing])
	return _bad(r, "%s: the API's ticket lacks %s; nothing was sent to the upload host" % [call, missing])

## Bytes past a ticket's [code]max_bytes[/code]: a 413 [code]too_large[/code] before any byte is sent, as the host
## would answer, with the TypeScript SDK's body; null when they fit.
static func _over_max(what: String, size: int, max_bytes: Variant) -> OWApiError:
	if float(size) <= float(max_bytes):
		return null
	var cap := int(max_bytes)
	var e := OWApiError.of(OWApiError.API, "%s is %d bytes; this ticket accepts at most %d. Nothing was sent." % [what, size, cap],
		413, _compact({"error": "too_large", "max_bytes": cap, "got": size}))
	e.code = "too_large"
	return e

## The second step of a ticketed call: one POST to the host the ticket names, with the ticket as its Bearer and
## nothing of this client's, [param bytes] the body when there are any. Not a request to the API, so none of
## [method _request]'s rules apply. The host's refusal is an [OWApiError] with its code ([method OWApiError.from_response]
## reads its [code]{"error": "<code>"}[/code]); no answer is kind [constant OWApiError.TRANSPORT], naming the URL, never
## the ticket; a 2xx that is not a JSON object is kind [constant OWApiError.ANSWER].
func _send_to_host(what: String, url: String, ticket: String, bytes: Variant, headers: Dictionary) -> Reply:
	if error != "":
		return _refused("OWClient was not built: %s Nothing was sent." % error)
	headers["Authorization"] = "Bearer " + ticket
	var flight := await _fly(OWTransport.Request.make("POST", url, headers, bytes))
	if flight.stopped:
		return _stopped_out("OnlyWorlds %s stopped" % what, "POST", url)
	var response: OWTransport.Response = flight.response
	if response == null or response.failure != "":
		var why := "no response" if response == null else response.failure
		return Reply.failed(OWApiError.of(OWApiError.TRANSPORT, "OnlyWorlds %s failed: POST %s: %s" % [what, url, why]), response)
	if not response.is_success():
		return Reply.failed(OWApiError.from_response(response.status, response.body, response.headers), response)
	var json := JSON.new()
	if response.body.strip_edges() == "" or json.parse(response.body) != OK or not (json.data is Dictionary):
		return Reply.failed(OWApiError.of(OWApiError.ANSWER, "OnlyWorlds %s: POST %s answered %d with a body that is not a JSON object"
			% [what, url, response.status], response.status, response.body), response)
	return Reply.of(json.data, response)

## The body of an element write: a cleaned copy of [param element] (an [OWElement] of [param type], or a Dictionary),
## or the refusal as a String.
static func _element_body(type: String, element: Variant, where: String, create := false) -> Variant:
	var data: Dictionary
	if element is OWElement:
		var own := String(element.get_type())
		if own != "" and own != type:
			return "%s: the element is a %s, not a %s. Nothing was sent." % [where, own, type]
		data = element.to_dict()
	elif element is Dictionary:
		data = element
	else:
		return "%s: the element is a Dictionary or an OWElement; got %s. Nothing was sent." % [where, type_string(typeof(element))]
	var stub = data.get("known_of")
	if stub is bool and stub:
		return ("%s: this body is a known-of stub (known_of: true), not the element: its empty fields are not its "
			+ "values, and writing it would blank them. Write from a whole copy, or send only the fields you mean to "
			+ "change. Nothing was sent.") % where
	var wrong_kind := _kinds_why(type, data, where)
	if wrong_kind != "":
		return wrong_kind
	var why := []
	var body: Dictionary = _copy_body(data, [], "", why)
	if not why.is_empty():
		return why[0] if why[0] == _BODY_TOO_DEEP else "%s: %s. Nothing was sent." % [where, why[0]]
	for f in READ_ONLY_FIELDS:
		if not (create and _CREATE_FIELDS.has(f)):
			body.erase(f)
	var script = OWTypes.SCRIPTS.get(type)
	for k in body:
		if body[k] != null or not (k is String):
			continue
		var kind = OWElement.BASE_FIELDS[k][0] if OWElement.BASE_FIELDS.has(k) else \
			(script.FIELDS[k][0] if script != null and script.FIELDS.has(k) else "")
		if kind == "scalar_str":
			body[k] = ""   # string-empty-is-unset: "" is the wire's unset, and the server has no null to store
	return body

## "" when every standard field of [param data] holds its kind, else the refusal, in the TypeScript SDK's words
## (4.220.0's [code]checkKinds[/code], the Python package's [code]check_kinds[/code]): the server takes a value of another
## kind with a 200 and changes it ([code]2.5[/code], [code]"7"[/code] or [code]true[/code] in an integer field stored as
## 2, 7 or 1, a list or a number in a text field as its text). An integer field ([code]scalar_int[/code]) takes an
## [code]int[/code] or a whole finite [code]float[/code] ([code]2.0[/code]; a JSON number reads as a float), never a
## [code]bool[/code]; a text field (a [code]scalar_str[/code], the base ones but [code]id[/code] and
## [code]world[/code], and the generic link's type key [code]element_type[/code], which the wire carries as text) a
## [code]String[/code] or a [code]StringName[/code]; each or null. The body's own keys only; an extension, a link field
## and a type outside the standard are not checked. The value is named as [method _shown_value] names it.
static func _kinds_why(type: String, data: Dictionary, where: String) -> String:
	var script = OWTypes.SCRIPTS.get(type)
	if script == null:
		return ""
	for k in data:
		var v = data[k]
		if v == null or not (k is String):
			continue
		var kind: String = ""
		if OWElement.BASE_FIELDS.has(k) and k != "id" and k != "world":
			kind = OWElement.BASE_FIELDS[k][0]
		elif script.FIELDS.has(k):
			kind = script.FIELDS[k][0]
			if kind == "generic" and k == "element_type":
				kind = "scalar_str"   # the generic pair's type key is text on the wire; its id half is a link
		if kind == "scalar_int":
			var whole: bool = v is int or (v is float and is_finite(v) and v == floor(v))
			if not whole:
				return "%s: %s.%s is an integer field; %s would be stored as another value. Nothing was sent." % [
					where, type, k, _shown_value(v)]
		elif kind == "scalar_str":
			if not (v is String or v is StringName):
				return "%s: %s.%s is a text field; %s is not a string. Nothing was sent." % [where, type, k, _shown_value(v)]
	return ""

## A value as a refusal names it, the TypeScript SDK's [code]shownValue[/code] (4.220.2): as [method _compact] writes
## it, but a number that is not finite by its own name ([code]NaN[/code], [code]Infinity[/code],
## [code]-Infinity[/code]), never the [code]null[/code] JSON would write in its place.
static func _shown_value(v: Variant) -> String:
	if v is float and is_nan(v):
		return "NaN"
	if v is float and is_inf(v):
		return "Infinity" if v > 0 else "-Infinity"
	return _compact(v)

## The deepest request body the server's reader takes, its top counted as 1 (it answers 422 past it).
const _BODY_MAX_DEPTH := 256
## The refusal of a body nested past [constant _BODY_MAX_DEPTH], in the TypeScript SDK's words (4.219.3).
const _BODY_TOO_DEEP := ("a request body is nested more than 256 deep (an object or list at the top is depth 1), past "
	+ "what onlyworlds.com reads. Nothing was sent.")

## A deep copy of a write's body, every object and array copied whole, so the caller's own is never changed. A body
## that holds itself (an object or array inside itself, which JSON cannot write) is not copied: [param why] gets the
## reason, named by its key path, and the write is refused with nothing sent, never sent cut
## ([method Dictionary.duplicate] stops at the engine's own recursion line, about 100 deep). A value held in two places
## is no cycle and is copied in each. The TypeScript SDK throws its own TypeError, before sending, for a body JSON
## cannot hold. The copy stops past [constant _BODY_MAX_DEPTH] counted in the caller's body, its recursion's bound: an
## envelope only adds levels, so such a body is past the line as sent too, and [param why] gets
## [constant _BODY_TOO_DEEP], the refusal [method _body_why] gives.
static func _copy_body(v: Variant, ancestors: Array, at: String, why: Array) -> Variant:
	var t := typeof(v)
	if t != TYPE_DICTIONARY and t != TYPE_ARRAY:
		return v   # a scalar, or a packed array, which is copied by value
	for a in ancestors:
		if is_same(a, v):
			why.append("the body holds itself at %s (an object or array inside itself), which JSON cannot write" % at)
			return null
	if ancestors.size() >= _BODY_MAX_DEPTH:
		why.append(_BODY_TOO_DEEP)
		return null
	ancestors.push_back(v)
	var out = v.duplicate()   # shallow: keeps a typed Array's or Dictionary's type
	if t == TYPE_DICTIONARY:
		for k in v:
			out[k] = _copy_body(v[k], ancestors, str(k) if at == "" else "%s.%s" % [at, k], why)
			if not why.is_empty():
				break
	else:
		for i in v.size():
			out[i] = _copy_body(v[i], ancestors, "%s[%d]" % [at, i], why)
			if not why.is_empty():
				break
	ancestors.pop_back()
	return out

## "" when [param body] can be sent as written, else the refusal, in the TypeScript SDK's words (4.219.2 and 4.219.3),
## for the two bodies the server cannot read as written: one nested more than [constant _BODY_MAX_DEPTH] deep, an object or
## array at the top at 1, the envelope of a bulk or a proposal included (the server's reader of a body takes no more; what it
## stores is held to 16 levels counted from the element a value sits in, refused by the server by name); and one
## holding a NaN or an infinity, named with its place ([code]items[1].element.x_weight[/code]), which [method _compact]
## would write as [code]null[/code], clearing the field without a word. A body with both is refused for its depth.
## Walked with a stack of its own, in the order [method _compact] writes it; a packed array it writes as a list is a
## level, and a [code]PackedFloat64Array[/code]'s items are numbers.
static func _body_why(body: Variant) -> String:
	var non_finite := ""
	var stack: Array = [[body, 0, ""]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var v = top[0]
		var place: String = top[2]
		var t := typeof(v)
		if t == TYPE_FLOAT:
			if non_finite == "" and (is_nan(v) or is_inf(v)):
				var token := "NaN" if is_nan(v) else ("Infinity" if v > 0 else "-Infinity")
				non_finite = "%s at %s" % [token, place if place != "" else "the top"]
			continue
		if not (t in [TYPE_DICTIONARY, TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY,
				TYPE_PACKED_FLOAT64_ARRAY]):
			continue
		var depth: int = top[1] + 1
		if depth > _BODY_MAX_DEPTH:
			return _BODY_TOO_DEEP
		if t == TYPE_DICTIONARY:
			var keys: Array = v.keys()
			for i in range(keys.size() - 1, -1, -1):
				var k := str(keys[i])
				stack.append([v[keys[i]], depth, k if place == "" else "%s.%s" % [place, k]])
		else:
			for i in range(v.size() - 1, -1, -1):
				stack.append([v[i], depth, "%s[%d]" % [place, i]])
	if non_finite != "":
		return ("a request body holds %s, which JSON cannot carry: send a finite number, or null to clear the field. "
			+ "Nothing was sent.") % non_finite
	return ""

## True when a body carries no id to keep: absent, null or "".
static func _no_id(body: Dictionary) -> bool:
	var id = body.get("id")
	return id == null or (id is String and id == "")

static func _element_path(type: String, id: String) -> String:
	return "/%s/%s/" % [_seg("type", type), _seg("id", id)]

## One value of a request path, checked as one segment and escaped. A type is a lower-case word
## ([code]^[a-z][a-z0-9_]*$[/code]); every other value is letters, digits and [code]_ . -[/code], not starting with a
## dot or a dash. The server decodes an escaped slash before it routes (measured on production: [code]/character/abc%2Fhidden/[/code]
## answers as [code]/character/abc/hidden/[/code] does), so the escape alone cannot hold a slash: a value that is not
## one segment is refused, and what passes is escaped as well. GDScript has no exceptions, so a refused value comes back
## as a marked refusal in the path, which [method _request] answers as a refused [Reply] before anything is sent.
## Mirrors the TypeScript SDK's [code]seg()[/code].
static func _seg(name: String, value: String) -> String:
	if _path_type == null:
		_path_type = RegEx.create_from_string("^[a-z][a-z0-9_]*\\z")
		_path_value = RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9_.-]*\\z")
	var shape := _path_type if name == "type" else _path_value
	if shape.search(value) == null:
		return "%s%s %s is not one path segment. Nothing was sent.%s" % [_REFUSED_OPEN, name, JSON.stringify(value), _REFUSED_CLOSE]
	return value.uri_encode()

## A reply whose value is an element, typed as [param type]'s model.
func _element(type: String, r: Reply) -> Reply:
	r = _object(r)
	if r.ok:
		r.value = OWTypes.make(type, r.value)
	return r

# -- The raw request ------------------------------------------------------------------------------------------------------

## Any route of the server's, on this client's own rules: the way to a route no typed call here makes yet. Answers the
## body as served (any JSON value, as Godot's JSON reads it: every number a float, a time the string it was), or null
## for an empty body (a 204). [param method] is [code]GET[/code], [code]POST[/code], [code]PUT[/code], [code]PATCH[/code]
## or [code]DELETE[/code], in capitals; [param path] the route under [member base_url], starting with [code]/[/code]
## ([code]/world/files[/code]), its query in [code]query[/code].
## [br][br]
## [param options], each optional: [code]query[/code] (a String without its [code]?[/code], sent as given: escape its
## values yourself), [code]body[/code] (any JSON value, sent as compact JSON with [code]Content-Type[/code]; never on a
## GET), [code]idempotency_key[/code], [code]if_match[/code] (a [code]change_seq[/code], sent quoted as
## [code]If-Match[/code]), [code]if_none_match[/code] (a tag, sent as given; a 304 then answers null, with the status
## and the headers on [member Reply.response]), [code]write[/code] (a write the server reads [code]X-OW-Agent[/code] on:
## an agent client sends it), [code]element_write[/code] (a write the server reads [code]X-OW-Client[/code] on: the
## client's name goes), [code]proposable[/code] (a write the server may answer 202 with a proposal: the 202 is then an
## error carrying [member OWApiError.proposal], never a body that is not the element), [code]world_read[/code] (a GET
## the server serves an account token or no key with [code]world=[/code]: on a client with [member world] set,
## [code]world=<id>[/code] goes after the query), [code]account_token[/code] ([code]"path"[/code] or
## [code]"world"[/code]: a route the server declares the account token on beside the world key; with
## [code]"world"[/code] its world is named with [code]world=[/code], with [code]"path"[/code] the path names it) and
## [code]auth[/code] (false for a route served with no credential, the health pulse: no key, PIN or Bearer, no
## [code]world=[/code]).
## [br][br]
## What it adds is what every typed call adds: the key as [code]API-Key[/code] or an account token as its Bearer, the
## PIN only where the server checks it (any method but GET, [code]GET /me[/code], and every request of a legacy key),
## and the write headers asked for. An account token and a keyless client are refused here exactly where the typed calls
## refuse them. What it never does: clean the body. The typed writes leave the server's own keys out and refuse a
## known-of stub; this sends the body as given, so the caller owns its shape: prefer the typed calls for elements.
## Refused, nothing sent: another method, a path that is empty, does not start with [code]/[/code] or carries a
## [code]?[/code] or a [code]#[/code], a body on a GET, an unknown option or a value of the wrong type, a body JSON
## cannot carry (a NaN, an infinity, nested past 256). Mirrors the TypeScript SDK's [code]request[/code] and the Unity
## SDK's [code]RequestAsync[/code].
## [codeblock]
## var r := await client.request("GET", "/world/hidden")
## if r.ok:
##     print(r.value)                                               # the body as served
## [/codeblock]
func request(method: String, path: String, options: Dictionary = {}) -> Reply:
	if not _REQUEST_METHODS.has(method):
		return _refused("request: the method is one of %s, in capitals. Nothing was sent." % ", ".join(_REQUEST_METHODS))
	if path == "" or not path.begins_with("/") or path.contains("?") or path.contains("#"):
		return _refused(("request: the path is the route under base_url, starting with '/'; its query goes in the "
			+ "query option. Nothing was sent."))
	var refused := _check(options, _REQUEST_KEYS, "request")
	if refused != "":
		return _refused(refused)
	if options.get("body") != null and method == "GET":
		return _refused("request: a GET carries no body. Nothing was sent.")
	var write: bool = options.get("write") == true
	var named: bool = options.get("element_write") == true
	var tag := _opt(options, "if_none_match")
	return await _request(method, path, [], {
		"raw_query": _opt(options, "query"),
		"body": options.get("body"),
		"idempotency_key": _opt(options, "idempotency_key"),
		"if_match": options.get("if_match"),
		"if_none_match": tag,
		"not_modified": tag != "",
		"write": write and named,
		"agent": write and not named,
		"named": named and not write,
		"proposable": options.get("proposable") == true,
		"world_read": options.get("world_read") == true,
		"account_token": _opt(options, "account_token"),
		"auth": options.get("auth") != false,
		"allow_empty": true,
	})

# -- The one request path -----------------------------------------------------------------------------------------------

## Every call's request: the credential rules, then the send, then the server's envelope on a non-2xx. [param query] is
## [code][name, value][/code] pairs, escaped here. [param how]: [code]world_read[/code] (a GET the server serves an account
## token, or no key, with [code]world=<id>[/code]), [code]account_token[/code] ([code]"world"[/code]: a route the server
## declares the account token on beside the world key, naming its world with [code]world=[/code]),
## [code]auth[/code] (false: no credential at all), [code]if_none_match[/code], [code]not_modified[/code] (a 304 is
## answered, not an error), [code]body[/code] (sent as compact JSON with [code]Content-Type[/code]),
## [code]idempotency_key[/code], [code]if_match[/code] (a [code]change_seq[/code], sent quoted), [code]write[/code] (an
## element write, propose, accept or review: [code]X-OW-Client[/code], and [code]X-OW-Agent[/code] on an agent client, the
## operations the server's document declares both on), [code]agent[/code] ([code]X-OW-Agent[/code] on an agent
## client: the file ticket, the one files route the API document lists it on, which also names the client),
## [code]named[/code] ([code]X-OW-Client[/code]: a raw request's [code]element_write[/code], the AI door's calls and
## the two tickets), [code]raw_query[/code] (a query sent as given, before [param query]'s pairs),
## [code]proposable[/code] (a 202 is a proposal, never the element) and
## [code]allow_empty[/code] (an empty 2xx body answers null). The value is the parsed body. The rule is the Unity
## SDK's [code]RequestWithResponseAsync[/code] and the TypeScript SDK's [code]request()[/code].
func _request(method: String, path: String, query: Array, how: Dictionary = {}) -> Reply:
	var refusal := path.find(_REFUSED_OPEN)
	if refusal >= 0:
		return _refused(path.substr(refusal + 1, path.find(_REFUSED_CLOSE, refusal) - refusal - 1))
	if error != "":
		return _refused("OWClient was not built: %s Nothing was sent." % error)
	var auth: bool = how.get("auth", true)
	var keyless := key_kind == KEY_NONE
	var reads: bool = auth and how.get("world_read", false) and method == "GET"
	var token_route: String = how.get("account_token", "") if auth and key_kind == KEY_ACCOUNT else ""
	if auth and keyless and not (reads and world != ""):
		return _refused(("%s %s needs a key, and this client holds none: without one it reads the world the config's "
			+ "world names through %s only. Nothing was sent.") % [method, path, _WORLD_READS])
	if auth and key_kind == KEY_ACCOUNT and not _is_account_route(path):
		if not reads and token_route == "":
			return _refused(("%s %s needs a world key: an account token sends the /account routes, members and the "
				+ "change feed, and with world set reads a world through %s only. Nothing was sent.")
				% [method, path, _WORLD_READS])
		if (reads or token_route == "world") and world == "":
			return _refused(("%s %s: an account token names the world it reads with the config's world "
				+ "(OWClient.new({\"api_key\": ..., \"world\": ...})); without it, it reads no world (%s), no "
				+ "roster and no change feed. Nothing was sent.") % [method, path, _WORLD_READS])
	var pairs := query.duplicate()
	if (reads or token_route == "world") and world != "":
		pairs.append(["world", world])
	var parts := PackedStringArray()
	var raw: String = how.get("raw_query", "")
	if raw != "":
		parts.append(raw)   # the raw request's query, sent as given
	for p in pairs:
		parts.append(p[0] + "=" + str(p[1]).uri_encode())
	var url := base_url + path
	if not parts.is_empty():
		url += "?" + "&".join(parts)
	var headers := {}
	if not auth or keyless:
		pass   # the health pulse, or a keyless reader's world read: no credential at all
	elif key_kind == KEY_ACCOUNT:
		headers["Authorization"] = "Bearer " + _api_key
	else:
		headers["API-Key"] = _api_key
		# The PIN only where the server checks it: the server verifies a PIN wherever it is sent (argon2, 64 MiB each), and reads
		# sent with one exhausted a server's memory on a cold cache. On every write, on GET /me (the connection test),
		# and on every request of a 10-digit legacy key, which needs it on reads of a world with a PIN.
		var me_route := path == "/me/" or path == "/me"
		if _api_pin != "" and (method != "GET" or me_route or key_kind == KEY_LEGACY):
			headers["API-Pin"] = _api_pin
	var body = how.get("body")
	if body != null:
		headers["Content-Type"] = "application/json"
	var key: String = how.get("idempotency_key", "")
	if key != "":
		headers["Idempotency-Key"] = key
	# Presence is the declaration, the value is never stored; opt-in, and only on the writes the server's document
	# declares it on (write: the element writes, propose, accept and review; agent: the file ticket). The client's name
	# goes on the writes and the two tickets, never on a read.
	var write: bool = how.get("write", false)
	if agent and (write or how.get("agent", false)):
		headers["X-OW-Agent"] = "1"
	if write or how.get("named", false):
		headers["X-OW-Client"] = client_name
	var tag: String = how.get("if_none_match", "")
	if tag != "":
		headers["If-None-Match"] = tag
	var if_match = how.get("if_match")
	if if_match != null:
		headers["If-Match"] = "\"%d\"" % int(if_match)
	if body != null:
		var refused_body := _body_why(body)
		if refused_body != "":
			return _refused(refused_body)
	var flight := await _fly(OWTransport.Request.make(method, url, headers, _compact(body) if body != null else null))
	if flight.stopped:
		return _stopped_out("OnlyWorlds request stopped", method, path)
	var response: OWTransport.Response = flight.response
	if response == null or response.failure != "":
		var why := "no response" if response == null else response.failure
		return Reply.failed(OWApiError.of(OWApiError.TRANSPORT, "OnlyWorlds request failed: %s %s: %s" % [method, path, why]),
			response)
	if how.get("not_modified", false) and response.status == 304:
		return Reply.of(null, response)
	if not response.is_success():
		return Reply.failed(OWApiError.from_response(response.status, response.body, response.headers), response)
	if how.get("proposable", false) and response.status == 202:
		return Reply.failed(_proposed(response, method, path), response)
	if how.get("allow_empty", false) and response.body.strip_edges() == "":
		return Reply.of(null, response)
	var json := JSON.new()
	if response.body.strip_edges() == "" or json.parse(response.body) != OK:
		return Reply.failed(OWApiError.of(OWApiError.ANSWER, "%s %s answered %d with a body that is not JSON"
			% [method, path, response.status], response.status, response.body), response)
	if OWJson.holds_out_of_range(json.data):   # read as an infinity: served wrong, and a patch would send null
		return Reply.failed(OWApiError.of(OWApiError.ANSWER, "%s %s answered %d with a body that cannot be read: %s"
			% [method, path, response.status, OWJson.OUT_OF_RANGE_WHY], response.status, response.body), response)
	return Reply.of(json.data, response)

## A 202 on a write that may become a proposal: kind [constant OWApiError.API], status 202, carrying the row (the Unity
## SDK's [code]OWProposedError[/code]); a 202 whose body holds none is kind [constant OWApiError.ANSWER]: never the
## element, never a made-up proposal.
static func _proposed(response: OWTransport.Response, method: String, path: String) -> OWApiError:
	var json := JSON.new()
	var body = json.data if json.parse(response.body) == OK else null
	var row = body.get("proposal") if body is Dictionary else null
	if not (row is Dictionary):
		return OWApiError.of(OWApiError.ANSWER, ("%s %s answered 202 without a proposal: the write was not applied, and "
			+ "the answer is not an element") % [method, path], 202, response.body)
	var e := OWApiError.of(OWApiError.API, ("%s %s became a proposal (202): this world takes an agent seat's writes "
		+ "as proposals, so the element did not change. error.proposal is the row; the owner or a co-builder accepts or "
		+ "declines it.") % [method, path], 202, response.body)
	e.proposal = row
	return e

## A JSON value as JavaScript's [code]JSON.stringify[/code] writes it, compact: keys in order, a number as
## [method OWJson.number] writes it (an integral float as an integer: Godot reads every JSON number as a float),
## a string escaped as [method OWJson.quote] escapes it. [method OWJson.stringify] is the folder spec's indented form.
static func _compact(v: Variant) -> String:
	match typeof(v):
		TYPE_DICTIONARY:
			var parts := PackedStringArray()
			for k in v:
				parts.append(OWJson.quote(str(k)) + ":" + _compact(v[k]))
			return "{" + ",".join(parts) + "}"
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			var parts := PackedStringArray()
			for x in v:
				parts.append(_compact(x))
			return "[" + ",".join(parts) + "]"
		TYPE_INT:
			return str(v)
		TYPE_FLOAT:
			return OWJson.number(v)
		TYPE_BOOL:
			return "true" if v else "false"
		TYPE_NIL:
			return "null"
	return OWJson.quote(str(v))   # a String, or a value that is no JSON written as its text, as OWJson writes it

## The server's rule for [code]X-OW-Client[/code], exact: lower case letters, digits and hyphens, 1 to 32 characters. Checked
## by hand, as the Unity SDK checks it, so nothing past the name (a trailing newline) gets through.
static func _is_client_name(s: String) -> bool:
	if s.length() < 1 or s.length() > 32:
		return false
	for ch in s:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "-"):
			return false
	return true

## The account routes, [code]/account[/code] and under it, which an account token sends with or without a world.
static func _is_account_route(path: String) -> bool:
	return path == "/account" or path.begins_with("/account/") or path.begins_with("/account?")

## A reply whose value must be a JSON object: any other answer is an [constant OWApiError.ANSWER].
func _object(r: Reply) -> Reply:
	if r.ok and not (r.value is Dictionary):
		return _bad(r, "the answer is not a JSON object")
	return r

func _bad(r: Reply, why: String) -> Reply:
	return Reply.failed(OWApiError.of(OWApiError.ANSWER, why, r.response.status, r.response.body), r.response)

func _refused(why: String) -> Reply:
	return Reply.failed(OWApiError.of(OWApiError.REFUSED, why))

## "" when [param options] holds only [param keys], each of its type; else the refusal.
static func _check(options: Dictionary, keys: Array, call: String) -> String:
	for k in options:
		if not (k is String and keys.has(k)):
			return "%s: unknown option '%s'; the options are %s. Nothing was sent." % [call, k, ", ".join(keys)]
	for k: String in options:
		var v = options[k]
		if v == null:
			continue
		match k:
			"limit":
				if not (v is int):
					return "%s: limit is an int; got %s. Nothing was sent." % [call, type_string(typeof(v))]
			"expand", "fields", "ids", "add", "remove", "components":
				var names_ok: bool = v is PackedStringArray or (v is Array and v.all(func(x): return x is String))
				if not names_ok:
					return "%s: %s is an Array of Strings; got %s. Nothing was sent." % [call, k, var_to_str(v)]
			"if_match":
				# A change_seq: an int, or a whole float as Godot's JSON reads one; never negative.
				var whole: bool = (v is int and v >= 0) or (v is float and v == floorf(v) and v >= 0.0 and v < 9007199254740992.0)
				if not whole:
					return ("%s: if_match is a whole number (an element's change_seq, as read); got %s. Nothing was "
						+ "sent.") % [call, var_to_str(v)]
			"as_of", "budget", "depth":
				var whole_number: bool = v is int or (v is float and v == floorf(v) and absf(v) < 9007199254740992.0)
				if not whole_number:
					return "%s: %s is a whole number; got %s. Nothing was sent." % [call, k, var_to_str(v)]
			"account_token":
				if not (v is String and (v == "path" or v == "world")):
					return "%s: account_token is \"path\" or \"world\"; got %s. Nothing was sent." % [call, var_to_str(v)]
			"body":
				pass   # any JSON value; what JSON cannot carry is refused when it is sent
			"if_none_match":
				if not (v is String and v != ""):
					return ("%s: if_none_match is the etag of an earlier read, a non-empty string; got %s. Nothing was "
						+ "sent.") % [call, "\"\"" if v is String else type_string(typeof(v))]
			"ticket":
				if not (v is Dictionary):
					return ("%s: ticket is a Dictionary, as the ticket call answers it; got %s. Nothing was sent."
						% [call, type_string(typeof(v))])
			"on_progress":
				if not (v is Callable):
					return "%s: on_progress is a Callable; got %s. Nothing was sent." % [call, type_string(typeof(v))]
			"atomic", "create_only", "compact", "write", "element_write", "proposable", "world_read", "auth":
				if not (v is bool):
					return "%s: %s is a bool; got %s. Nothing was sent." % [call, k, type_string(typeof(v))]
			"pin":
				# The account PIN: its digits as a String, or a whole number (as JSON reads one); the server checks the rest.
				var digits: bool = v is String or v is int or (v is float and v == floorf(v) and absf(v) < 9007199254740992.0)
				if not digits:
					return "%s: pin is the account PIN, a String or a whole number; got %s. Nothing was sent." % [call, var_to_str(v)]
			"source", "producer":
				if not (v is Dictionary):
					return "%s: %s is a Dictionary (or null); got %s. Nothing was sent." % [call, k, type_string(typeof(v))]
			"filter":
				if not (v is Dictionary):
					return "%s: filter is a Dictionary of field name to id; got %s. Nothing was sent." % [call, type_string(typeof(v))]
				for f in v:
					if not (f is String):
						return "%s: '%s' is not a field name to filter on. Nothing was sent." % [call, f]
					if v[f] != null and not (v[f] is String):
						return "%s: filter values are Strings (an id, or \"\" for none); %s is %s. Nothing was sent." \
							% [call, f, type_string(typeof(v[f]))]
			_:
				if not (v is String):
					return "%s: %s is a String; got %s. Nothing was sent." % [call, k, type_string(typeof(v))]
	return ""

static func _opt(options: Dictionary, key: String) -> String:
	var v = options.get(key)
	return v if v is String else ""

static func _names(options: Dictionary, key: String) -> PackedStringArray:
	var v = options.get(key)
	return PackedStringArray(v) if v != null else PackedStringArray()

## A schema field's shape ([code]parent_location[/code]): a lowercase letter, then lowercase letters, digits and
## [code]_[/code].
static func _is_field_name(s: String) -> bool:
	if s == "" or s[0] < "a" or s[0] > "z":
		return false
	for ch in s:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true

## A cursor as a String: the server sends some as numbers, which Godot's JSON reads as floats (17.0 is "17"); null is "".
static func _cursor_text(v: Variant) -> String:
	if v == null:
		return ""
	if v is float and v == floorf(v) and absf(v) < 9007199254740992.0:
		return str(int(v))
	return v if v is String else str(v)

static func _text(v: Variant) -> String:
	return v if v is String else ("" if v == null else str(v))
