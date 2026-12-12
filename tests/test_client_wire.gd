extends RefCounted
## Every request OWClient's read and write calls make, held to keel's own document, and every key the client's models
## read held to what keel serves. The client tests beside this one assert what the client SENDS, which cannot catch a
## client that sends the wrong thing consistently; this asserts what keel SERVES: the path is one keel has, the method
## one it takes there, every query parameter and header sent one keel declares on that operation, no body on a read and
## a JSON object on a write, every body key one keel declares there (a bulk item's element as its type's create); the
## other way round, every key a model reads is one keel's answer declares, every error code an OWApiError helper
## names is one keel lists, and every key keel's error envelope declares is one OWApiError reads, or is named with why
## it does not. The checks are the Unity SDK's OWWireContractTests, those that apply to these calls.
##
## The fixture is keel's published document as the Unity SDK's tools/refresh_wire.py reduces it, vendored byte for
## byte from unity-sdk (Packages/com.onlyworlds.sdk/Tests/Editor/Fixtures/wire/keel-wire.json at f7bdc3c, fetched
## 2026-12-12T18:12+01:00 from https://www.onlyworlds.com/api/v2/openapi.json): tests/data/keel-wire.json, sha256
## 168a4afca1387434027e8f88e4798f2f07d15df2e4235c79e55a68d10371163b, checked below. A trailing slash is ignored when
## matching (keel serves both spellings). Answer keys go one level down there: data[].name, world.id.

const Fake := preload("res://tests/fake_transport.gd")
const WIRE := "res://tests/data/keel-wire.json"
const WIRE_SHA256 := "168a4afca1387434027e8f88e4798f2f07d15df2e4235c79e55a68d10371163b"
const BASE := "https://example.test/api/v2"

## Never a declared parameter in OpenAPI: a body's media type.
const UNDECLARABLE := ["Content-Type"]

## Writes whose body keel's document declares but its page makes optional (a path's end): a decline's reason.
const OPTIONAL_BODY := ["/decline"]

## Keys a model reads that keel does not serve on that answer, on purpose, each with why. Each must stay absent from
## the document: when keel starts serving one, drop it here.
const NOT_SERVED := {
	"world": "OWElement.world is the folder format's base field (schema base); keel names an element's world by the key, and serves no world key on the body",
}

## Keys a join model reads that keel does not serve on that answer, on purpose, each with why (path, then the key).
const JOIN_NOT_SERVED := {
	"/api/v2/join/preview world.id": "OWJoin.World is shared with OWJoin.Joined, whose world carries the id; a preview's never does (the code is unspent)",
}

## Codes a helper names that keel's document does not list yet, each with why. Each must stay unlisted.
const RESERVED := {
	"world_gone": "OWApiError.is_auth_error names it as reserved, as the Unity and TypeScript SDKs do (keel has no world_gone row yet)",
}

## The error envelope's keys OWApiError reads, each with what surfaces it. Every one is driven through
## OWApiError.from_response below, so a key named here that the code does not read fails. A bulk slot's error is an
## OWApiError built the same way, so it reads them too.
const ERROR_KEYS_READ := {
	"type": "OWApiError.type",
	"code": "OWApiError.code",
	"message": "OWApiError.message",
	"param": "OWApiError.param",
	"doc_url": "OWApiError.doc_url",
	"reason": "OWApiError.resync_reason()",
	"limit": "OWApiError.limit()",
	"target_type": "OWApiError.link_target().type",
	"target_id": "OWApiError.link_target().id",
	"unknown_fields": "OWApiError.fields_refusal().unknown_fields",
	"types_with_field": "OWApiError.fields_refusal().types_with_field",
	"allowed_fields": "OWApiError.fields_refusal().allowed_fields",
}

## Why this SDK does not read an AI use's refused answers (the TypeScript and Unity SDKs read them as refusals).
const NO_AI_CALL := "only a 422 answer_not_parsed carries refusals, and only the AI uses (POST /account/ai/lens, /account/ai/subs-captain) answer it; this SDK makes no AI call"

## Keys keel's error envelope declares that OWApiError does not read, each with why. Each must stay declared: when
## keel drops one, drop it here; when the client reads one, move it to ERROR_KEYS_READ.
const ERROR_KEYS_NOT_READ := {
	"refusals": NO_AI_CALL,
	"refusals[].word": NO_AI_CALL,
	"refusals[].stop_reason": NO_AI_CALL,
	"refusals[].output_tokens": NO_AI_CALL,
}

var _wire: Dictionary

func _doc() -> Dictionary:
	if _wire.is_empty():
		_wire = JSON.parse_string(FileAccess.get_file_as_string(WIRE))
	return _wire

## Every option of the backlinks at once (as npm's wire check drives it), so each query parameter is judged.
const BACKLINKS_EVERY_OPTION := {"source_type": "character", "field": "location", "fields": ["name"], "limit": 1,
	"cursor": "c", "view_as": "public"}

## Every key of the draught's policy at once, so each query parameter is judged (lens beside depth and budget is the
## server's 422, not the wire's concern).
const DRAUGHT_EVERY_KEY := {"components": ["self", "events"], "mode": "act", "as_of": 300, "undated": "exclude",
	"since": "c", "budget": 5, "depth": 0, "compact": true, "lens": "l1"}

## Every write, every option given, with a body that holds each kind of key a write cleans or keeps.
static func _writes(c: OWClient) -> void:
	await c.create("character", {"name": "Ana", "world": "w1", "created_at": "t", "background": null, "x_tool": 1})
	await c.create("character", {"name": "Ana"}, {"idempotency_key": "k1"})
	await c.upsert("character", "c1", {"id": "c1", "name": "Ana", "type": "character", "change_seq": 4.0, "friends": ["c2"],
		"birthplace": null, "level": 3.0})
	await c.patch("character", "c1", {"name": "Bo", "birthplace": "l1"}, {"if_match": 4})
	await c.delete("character", "c1", {"if_match": 4})
	await c.edit_links("character", "c1", "friends", {"add": ["c2"], "remove": ["c3"]}, {"if_match": 4})
	await c.bulk([{"type": "character", "element": {"name": "A", "updated_at": "t"}},
		{"type": "location", "element": {"name": "Port", "parent_location": null}}],
		{"atomic": true, "idempotency_key": "k2", "create_only": true})

## Every proposal call, every option given: nine requests on a world key.
static func _proposals(c: OWClient) -> void:
	await c.propose("character", "c1", {"name": "Bo", "change_seq": 4.0, "x_tool": 1}, "chapter 3",
		{"expires": "2026-12-01T00:00:00Z", "idempotency_key": "k3"})
	await c.list_proposals("character", "c1", {"state": "all", "since": "2026-10-22T00:00:00Z", "limit": 5, "cursor": "c"})
	await c.world_proposals({"state": "open", "since": "2026-10-22T00:00:00Z", "element": "c1", "limit": 5, "cursor": "c"})
	await c.accept_proposal("character", "c1", "p1")
	await c.decline_proposal("character", "c1", "p1", "not canon")
	await c.decline_proposal("character", "c1", "p1")
	await c.withdraw_proposal("character", "c1", "p1")
	await c.review_new_element("character", "c1", "accept")
	await c.review_new_element("character", "c1", "decline", "not canon")

## One answer for every files and images request: a ticket of each kind (for the two-step calls' second request) that
## is also a page of rows.
const TICKETS := "{\"ticket\":\"t.sig\",\"upload_url\":\"https://upload.example/v1/upload\",\"remove_url\":\"https://upload.example/v1/remove\",\"max_bytes\":100,\"data\":[]}"

## Every files and images call, every option given: ten requests to keel (the three two-step calls' tickets among
## them) and three to the upload host, which are not keel's and leave the recording (see [method _record]).
static func _files(c: OWClient) -> void:
	await c.list_files("location", "l1")
	await c.world_files()
	await c.create_file_ticket("location", "l1", "notes.md", 3, {"kind": "md", "label": "description"})
	await c.upload_file("location", "l1", PackedByteArray([1, 2, 3]), {"name": "notes.md", "label": "description",
		"on_progress": func(_a, _b): pass})
	await c.file_download_link("location", "l1", "f1")
	await c.remove_file("location", "l1", "f1")
	await c.create_media_ticket()
	await c.upload_image(PackedByteArray([0x89, 0x50]), {"key": "u/w1/x.png"})
	await c.create_removal_ticket("https://media.onlyworlds.com/u/w1/x.png")
	await c.remove_image("u/w1/x.png")

## The requests the last [method _record] sent to a host that is not keel's (the uploads and the removal).
var _host_calls: Array = []

## Every read call and every write, every option given, on each credential: keel's requests, which the checks below
## judge. An agent client reads too, so a declaration sent on a read would be seen.
func _record() -> Array:
	var fake = Fake.new()
	var clients := [
		OWClient.new({"api_key": "ow_w_test", "api_pin": "0000", "base_url": BASE, "transport": fake}),
		OWClient.new({"api_key": "0123456789", "api_pin": "0000", "base_url": BASE, "transport": fake}),
		OWClient.new({"api_key": "ow_r_test", "base_url": BASE, "transport": fake}),
		OWClient.new({"api_key": "ow_w_seat", "api_pin": "ow_s_x", "agent": true, "client": "wire-test", "base_url": BASE,
			"transport": fake}),
	]
	for c: OWClient in clients:
		fake.body = "{}"
		await _writes(c)
		await c.patch_world(_world_read_body())
		fake.body = "{}"
		await c.health()
		await c.get_world()
		await c.me()
		await c.members()
		fake.body = "{\"data\":[],\"has_more\":false}"
		await c.list("character", {"limit": 5, "cursor": "c", "fields": ["name"], "name": "n", "name_contains": "m",
			"supertype": "s", "subtype": "u", "expand": ["friends"], "ids": ["c1", "c2"], "created_by": "owner",
			"view_as": "public"})
		# Single-link filters: each field must be one keel declares on that list operation.
		await c.list("location", {"filter": {"parent_location": "p1", "zone": ""}})
		await c.list_all("character", {"supertype": "s"})
		fake.body = "{}"
		await c.get_element("character", "c1")
		await c.get_element("character", "c1", {"expand": ["friends"], "fields": ["name"], "view_as": "public"})
		# What links to an element, bare and with every option, so each query parameter is checked.
		fake.body = "{\"data\":[],\"has_more\":false}"
		await c.backlinks("location", "l1")
		await c.backlinks("location", "l1", BACKLINKS_EVERY_OPTION)
		# What one Character knows, bare and with every policy key, so each query parameter is checked.
		fake.body = "{}"
		await c.draught("c1")
		await c.draught("c1", DRAUGHT_EVERY_KEY)
		fake.body = "{\"changes\":[],\"has_more\":false,\"head\":0,\"cursor\":\"0\"}"
		await c.changes({"since": "4:069620b9-0794-708d-8000-42b0ea685f38", "after": "2026-10-22T00:00:00Z"})
		fake.headers = {"etag": "W/\"0:-\""}
		await c.changes_head()
		await c.changes_head()   # sends If-None-Match
		fake.headers = {}
		# The kept place: a walk from it, and the move once it is taken in.
		fake.body = "{\"changes\":[],\"has_more\":false,\"head\":0,\"cursor\":\"t.1\",\"kept\":{\"from\":\"kept\",\"why\":null,\"token\":true}}"
		await c.changes({"since": OWClient.KEPT_PLACE})
		fake.body = "{\"moved\":true,\"why\":null,\"kept_cursor\":\"t.1\"}"
		await c.keep_my_place("c")
		fake.body = "{}"
		await _proposals(c)
		fake.body = TICKETS
		await _files(c)
	# The world reads an account token, or no key, sends with a world: world= beside each read's own query.
	for c: OWClient in [
		OWClient.new({"api_key": "ow_a_test", "api_pin": "0000", "world": "w1", "base_url": BASE, "transport": fake}),
		OWClient.new({"world": "w1", "base_url": BASE, "transport": fake}),
	]:
		fake.body = "{}"
		await c.health()
		await c.get_world()
		await c.get_element("character", "c1", {"expand": ["friends"], "fields": ["name"], "view_as": "public"})
		await c.members()   # the account token's; the keyless client's is refused, nothing sent
		# The feed: the account token's names its world (keel's of 2026-12-01); the keyless client's is refused.
		fake.body = "{\"changes\":[],\"has_more\":false,\"head\":0,\"cursor\":\"0\"}"
		await c.changes({"since": "4:069620b9-0794-708d-8000-42b0ea685f38", "after": "2026-10-22T00:00:00Z"})
		fake.headers = {"etag": "W/\"0:-\""}
		await c.changes_head()
		await c.changes_head()   # sends If-None-Match
		fake.headers = {}
		fake.body = "{\"data\":[],\"has_more\":false}"
		await c.list("character", {"limit": 5, "cursor": "c", "fields": ["name"], "name": "n", "name_contains": "m",
			"supertype": "s", "subtype": "u", "expand": ["friends"], "ids": ["c1"], "created_by": "owner", "view_as": "public"})
		await c.list("location", {"filter": {"parent_location": "p1"}})
		await c.backlinks("location", "l1", BACKLINKS_EVERY_OPTION)
		fake.body = "{}"
		await c.draught("c1", DRAUGHT_EVERY_KEY)
		await _writes(c)   # refused, nothing sent: neither writes
		await _proposals(c)   # refused, nothing sent: neither proposes nor reads the queue
		await _files(c)   # refused, nothing sent: files and images need a world key
		await c.keep_my_place("c")   # refused, nothing sent: an account token keeps no place, and no key has none
		await c.patch_world({"name": "W"})   # refused, nothing sent: the world's settings take a world key
		# A new world on the account, every option given: the account token's; the keyless client's is refused.
		await c.create_account_world("W", {"pin": "4821", "key_name": "k", "source": {"server": "s", "world": "w0", "at": "t"},
			"producer": {"tool": "my-game", "version": "1", "input": "folder"}})
	# Joining is keyless, so it is not on the client; the same transport records it. The redeem passes every option. A
	# person's join goes on an account token.
	fake.body = "{}"
	await OWJoin.preview("ow_j_x", {"transport": fake, "base_url": BASE})
	await OWJoin.redeem("ow_j_x", {"name": "N", "agent_name": "A", "character": "c1", "transport": fake, "base_url": BASE})
	await OWClient.new({"api_key": "ow_a_test", "api_pin": "0000", "base_url": BASE, "transport": fake}).accept_join("ow_j_x")
	_host_calls = fake.calls.filter(func(q): return not q.url.begins_with(BASE))
	return fake.calls.filter(func(q): return q.url.begins_with(BASE))

## A GET /world body as keel's document serves it, every top-level key (null), with an id and an extension key: what a
## game hands back to patch_world after a read.
func _world_read_body() -> Dictionary:
	var body := {}
	for key: String in _doc()["paths"]["/api/v2/world"]["GET"]["response"]:
		if not key.contains("."):
			body[key] = null
	body["id"] = "w"
	body["x_names"] = null
	return body

static func _keel_path(url: String) -> String:
	return "/api/v2" + url.get_slice("?", 0).trim_prefix(BASE).trim_suffix("/")

## [operation, why, document path]: the operation keel serves for this request, or null and why not; the document's
## path the request reaches, or "".
func _find(request) -> Array:
	var path := _keel_path(request.url)
	for key: String in _doc()["paths"]:
		var re := RegEx.create_from_string("^" + _escape(key) + "$")
		if re.search(path) == null:
			continue
		var op = _doc()["paths"][key].get(request.method)
		return [op, "" if op != null else "keel serves %s but not %s there" % [key, request.method], key]
	return [null, "keel serves no path matching %s" % path, ""]

## A document path as a pattern: {name} matches one segment, everything else is literal.
static func _escape(key: String) -> String:
	var out := ""
	var i := 0
	while i < key.length():
		var ch := key[i]
		if ch == "{":
			var end := key.find("}", i)
			out += "[^/]+"
			i = end + 1
			continue
		out += ("\\" + ch) if ".+*?()[]^$|\\".contains(ch) else ch
		i += 1
	return out

func test_the_fixture_is_the_vendored_bytes(t) -> void:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(FileAccess.get_file_as_bytes(WIRE))
	t.eq(ctx.finish().hex_encode(), WIRE_SHA256, "tests/data/keel-wire.json is unity-sdk f7bdc3c's copy, byte for byte")
	t.eq(_doc()["fetched"], "2026-12-12T18:12+01:00", "")
	t.done()

func test_every_call_hits_a_path_and_method_keel_serves(t) -> void:
	for call in await _record():
		var found := _find(call)
		t.ok(found[0] != null, "%s %s: %s" % [call.method, call.url, found[1]])
	t.done()

func test_every_query_parameter_is_one_keel_declares(t) -> void:
	for call in await _record():
		var op = _find(call)[0]
		if op == null or not call.url.contains("?"):
			continue
		for pair in call.url.get_slice("?", 1).split("&"):
			var name: String = pair.get_slice("=", 0).uri_decode()
			t.ok(op["query"].has(name), "%s %s: '%s' is not a query parameter keel declares there (%s)"
				% [call.method, call.url, name, ", ".join(op["query"])])
	t.done()

func test_every_header_is_one_keel_declares(t) -> void:
	var auth: Array = _doc()["auth_headers"].map(func(h): return h.to_lower())
	for call in await _record():
		var op = _find(call)[0]
		if op == null:
			continue
		var declared: Array = op["header"].map(func(h): return h.to_lower())
		for name: String in call.headers:
			var n := name.to_lower()
			t.ok(auth.has(n) or declared.has(n) or UNDECLARABLE.any(func(u): return u.to_lower() == n),
				"%s %s: header '%s' is not one keel declares there" % [call.method, call.url, name])
	t.done()

## The other way from the check above (the TypeScript SDK's wire check, 058a95a): every request the agent client sends
## to an operation keel's document declares X-OW-Agent on carries it, read per operation from the document, so a hand
## list of the writes cannot miss one. Propose, accept and review went without it after keel declared it there
## (2026-12-05). An operation that declares none must not gain it: the check above holds that. The agent client is the
## recording's one with the key ow_w_seat.
func test_an_agent_client_sends_x_ow_agent_wherever_keel_declares_it(t) -> void:
	var held := {}
	var missed := {}
	for call in await _record():
		if call.headers.get("API-Key") != "ow_w_seat":
			continue
		var found := _find(call)
		if found[0] == null or not found[0]["header"].any(func(h): return h.to_lower() == "x-ow-agent"):
			continue
		var operation := "%s %s" % [call.method, found[2]]
		if call.headers.keys().any(func(h): return h.to_lower() == "x-ow-agent"):
			held[operation] = true
		else:
			missed[operation] = true
	for operation: String in missed:
		t.fail("%s: keel declares X-OW-Agent there, and an agent client did not send it" % operation)
	# The check must have held something: the agent client reached operations keel declares the header on, the three of
	# them this addon has (it has no hide or unhide) among them.
	for operation in ["POST /api/v2/{type}/{id}/proposals", "POST /api/v2/{type}/{id}/proposals/{pid}/accept",
			"POST /api/v2/{type}/{id}/review"]:
		t.ok(held.has(operation.replace("{type}", "character")), "%s on the agent client is judged" % operation)
	var names := held.keys()
	names.sort()
	t.eq(held.size(), 10, "the operations keel declares X-OW-Agent on that the agent client reaches: %s" % ", ".join(names))
	t.done()

func test_no_read_sends_a_body_and_every_write_body_is_a_json_object(t) -> void:
	for call in await _record():
		var label := "%s %s" % [call.method, call.url]
		var op = _find(call)[0]
		# A write keel declares no body on (an accept) sends none; one whose body is optional (a decline's reason, by
		# keel's proposals page) may send none.
		var bodiless: bool = op != null and (not op.has("body") or (OPTIONAL_BODY.any(func(p): return _keel_path(call.url).ends_with(p))
			and call.body == null))
		if call.method == "GET" or call.method == "DELETE" or bodiless:
			t.eq(call.body, null, label)
			t.ok(not call.headers.has("Content-Type"), "%s: no body, no media type" % label)
			continue
		t.ok(call.body is String and JSON.parse_string(call.body) is Dictionary, "%s: a JSON object" % label)
		t.eq(call.headers.get("Content-Type"), "application/json", label)
	t.done()

## [top-level keys, patterns] a write operation declares for its body, or for the part under [param prefix].
static func _declared_body(op: Dictionary, prefix := "") -> Array:
	var keys: Array = op.get("body", [])
	return [_below(keys, prefix) if prefix != "" else _top(keys), op.get("body_patterns", [])]

static func _undeclared(body: Dictionary, declared: Array) -> Array:
	var out := []
	for k: String in body:
		if not declared[0].has(k) and not declared[1].any(func(p): return RegEx.create_from_string(p).search(k) != null):
			out.append(k)
	return out

func test_every_body_key_is_one_keel_declares(t) -> void:
	var paths: Dictionary = _doc()["paths"]
	var checked := 0
	for call in await _record():
		var op = _find(call)[0]
		if op == null or not (call.body is String):
			continue
		var label := "%s %s" % [call.method, call.url]
		var body: Dictionary = JSON.parse_string(call.body)
		t.eq(_undeclared(body, _declared_body(op)), [], "%s: every key one keel declares on the body (%s)" % [label, op.get("body")])
		checked += 1
		if not body.has("items"):
			continue
		for item: Dictionary in body["items"]:
			t.eq(_undeclared(item, _declared_body(op, "items[].")), [], "%s: an item's keys" % label)
			var create: Dictionary = paths["/api/v2/" + item["type"]]["POST"]
			t.eq(_undeclared(item["element"], _declared_body(create)), [],
				"%s: a %s item's element, every key one POST /%s/ declares" % [label, item["type"], item["type"]])
			checked += 1
	t.eq(checked, 4 * (7 + 2 + 4 + 4 + 1) + 4, ("six bodies and the world's settings, two bulk items, four proposal bodies, "
		+ "four files and images bodies and the kept place's move on each world key, the three joins and a new world on the "
		+ "account token"))
	t.done()

func test_the_recording_covers_every_read_and_write(t) -> void:
	# An empty recording would pass the checks above with nothing checked.
	var calls := await _record()
	t.eq(calls.size(), 4 * (16 + 8 + 9 + 10 + 2) + 12 + 7 + 3,
		("16 reads (two backlinks, two draughts), 8 writes (the world's settings among them), 9 proposal calls, 10 files "
		+ "and images requests to keel and the kept place's two (a walk and the move) on each world key "
		+ "(list_all one page), 11 reads on an account token (the feed's three among them) and its new world, 7 on no key "
		+ "(its roster and feed refused); neither "
		+ "writes, proposes nor sends a file; the keyless preview and redeem, and a person's join on an account token"))
	var paths := {}
	for c in calls:
		paths[c.method + " " + _keel_path(c.url)] = true
	for p in ["GET /api/v2/health", "GET /api/v2/world", "GET /api/v2/me", "GET /api/v2/members", "GET /api/v2/character",
			"GET /api/v2/location", "GET /api/v2/character/c1", "GET /api/v2/changes", "POST /api/v2/character",
			"PUT /api/v2/character/c1", "PATCH /api/v2/character/c1", "DELETE /api/v2/character/c1",
			"POST /api/v2/character/c1/links/friends", "POST /api/v2/bulk", "POST /api/v2/join/preview",
			"POST /api/v2/join", "POST /api/v2/account/join", "POST /api/v2/character/c1/proposals",
			"GET /api/v2/character/c1/proposals", "GET /api/v2/world/proposals", "POST /api/v2/character/c1/proposals/p1/accept",
			"POST /api/v2/character/c1/proposals/p1/decline", "DELETE /api/v2/character/c1/proposals/p1",
			"POST /api/v2/character/c1/review", "GET /api/v2/location/l1/files", "GET /api/v2/world/files",
			"POST /api/v2/location/l1/files", "GET /api/v2/location/l1/files/f1/download", "DELETE /api/v2/location/l1/files/f1",
			"POST /api/v2/media/ticket", "POST /api/v2/media/remove-ticket", "GET /api/v2/location/l1/backlinks",
			"POST /api/v2/me/kept", "GET /api/v2/character/c1/context", "PATCH /api/v2/world", "POST /api/v2/account/worlds"]:
		t.ok(paths.has(p), "%s is recorded" % p)
	t.eq(calls.filter(func(c): return c.method == "GET" and c.url.contains("/changes/?since=kept&")).size(), 4,
		"a walk from the kept place on each world key")
	t.eq(calls.filter(func(c): return c.url.contains("world=")).size(), 16,
		"the world reads of an account token (its feed's three among them) and of no key")
	t.eq(calls.filter(func(c): return c.url.contains("/changes/") and c.url.contains("world=w1")).size(), 3,
		"the feed on an account token names its world")
	t.ok(calls.any(func(c): return c.headers.has("If-None-Match")), "a tip read with a tag is recorded")
	var create_only := func(c): return c.url.ends_with("/bulk/") and c.body is String and JSON.parse_string(c.body).get("create_only") == true
	t.eq(calls.filter(create_only).size(), 4, "a bulk write with create_only on each world key")
	t.ok(calls.any(func(c): return c.headers.has("API-Pin")), "a PIN is recorded")
	t.ok(calls.any(func(c): return c.headers.has("Authorization")), "a Bearer is recorded")
	t.ok(calls.any(func(c): return c.url.contains("head=true")), "")
	t.ok(calls.any(func(c): return c.url.contains("after=")), "")
	for h in ["If-Match", "Idempotency-Key", "X-OW-Client", "X-OW-Agent", "Content-Type"]:
		t.ok(calls.any(func(c): return c.headers.has(h)), "%s is recorded" % h)
	t.eq(calls.filter(func(c): return c.method == "GET" and c.headers.has("API-Pin") and c.headers.get("API-Key") == "ow_w_seat").size(),
		1, "the agent reads too (its /me alone with the PIN)")
	t.done()

## The Unity SDK's wire vector (OWWireContractTests: a GET /world body handed back), the Python package's before it: a body
## holding every key keel serves on GET /world, handed to patch_world, sends only keys PATCH /world declares or its
## extension pattern takes, so the next read-only key keel adds to the World fails here, not as a game's 422.
func test_a_world_read_handed_back_sends_only_what_patch_world_takes(t) -> void:
	var patch: Dictionary = _doc()["paths"]["/api/v2/world"]["PATCH"]
	t.ok(not patch.get("body_patterns", []).is_empty(), "keel's WorldPatch declares its extension keys by pattern")
	var fake = Fake.new()
	await OWClient.new({"api_key": "ow_w_test", "api_pin": "0000", "base_url": BASE, "transport": fake}).patch_world(_world_read_body())
	t.eq(fake.calls.size(), 1, "sent")
	if fake.calls.size() == 1:
		var sent: Dictionary = JSON.parse_string(fake.last().body)
		t.eq(_undeclared(sent, _declared_body(patch)), [], "patch_world sends only what PATCH /world takes")
		t.ok(sent.has("name") and sent.has("x_names"), "a settings key and an extension key are sent: %s" % [sent.keys()])
	t.done()

func test_the_upload_host_gets_the_ticket_and_nothing_of_the_clients(t) -> void:
	await _record()
	t.eq(_host_calls.size(), 4 * 3, "the two uploads and the removal on each world key")
	for q in _host_calls:
		t.ok(q.url.begins_with("https://upload.example/"), q.url)
		t.eq(q.method, "POST", q.url)
		var names: Array = q.headers.keys()
		names.sort()
		t.eq(names, ["Authorization", "X-Key"] if q.url.ends_with("/upload") and q.body is PackedByteArray and q.body.size() == 2
			else ["Authorization"], "%s: the ticket alone (and an image's X-Key)" % q.url)
		t.eq(q.headers["Authorization"], "Bearer t.sig", q.url)
	t.done()

# -- What the models read ----------------------------------------------------------------------------------------------

static func _top(keys: Array) -> Array:
	return keys.filter(func(k): return not k.contains(".") and not k.contains("[]"))

static func _below(keys: Array, prefix: String) -> Array:
	return keys.filter(func(k): return k.begins_with(prefix)).map(func(k): return k.substr(prefix.length())) \
		.filter(func(k): return not k.contains(".") and not k.contains("[]"))

## Every key an element model reads: the base fields and the type's own, as the generated model names them.
static func _model_keys(type: String) -> Array:
	var keys: Array = OWElement.BASE_FIELDS.keys()
	keys.append_array(OWTypes.SCRIPTS[type].FIELDS.keys())
	return keys

func test_every_key_an_element_model_reads_is_one_keel_serves(t) -> void:
	var paths: Dictionary = _doc()["paths"]
	for type in OWTypes.slugs():
		var list_op: Dictionary = paths["/api/v2/" + type]["GET"]
		var get_op: Dictionary = paths["/api/v2/" + type + "/{id}"]["GET"]
		var listed := _below(list_op["response"], "data[].")
		var got := _top(get_op["response"])
		for key in _model_keys(type):
			if NOT_SERVED.has(key):
				t.ok(not listed.has(key) and not got.has(key), "%s.%s: keel serves it now; drop it from NOT_SERVED" % [type, key])
				continue
			t.ok(listed.has(key), "%s.%s is not a key GET /%s/ serves on a row" % [type, key, type])
			t.ok(got.has(key), "%s.%s is not a key GET /%s/{id} serves" % [type, key, type])
		t.eq(OWClient.Page.KEYS.filter(func(k): return not list_op["response"].has(k)), [],
			"OWClient.Page reads only what GET /%s/ serves" % type)
	t.done()

func test_the_backlinks_options_send_every_query_parameter_keel_declares_world_from_an_account_token_or_no_key(t) -> void:
	# The six options are every key keel's document declares on the backlinks of each of the 22 types, but world: an
	# account token's or a keyless reader's world, sent beside them from those clients with a world, as the TypeScript
	# SDK's backlinks() sends it (4.235.0); a world key reads its own world and sends none. A key keel adds there fails
	# here: add it to the call's options.
	var paths: Dictionary = _doc()["paths"]
	var routes := paths.keys().filter(func(p): return p.ends_with("/{id}/backlinks"))
	t.eq(routes.size(), 22, "keel serves the backlinks of each of the 22 types")
	var declared: Array = paths["/api/v2/location/{id}/backlinks"]["GET"]["query"].duplicate()
	declared.sort()
	for r: String in routes:
		var q: Array = paths[r]["GET"]["query"].duplicate()
		q.sort()
		t.eq(q, declared, r)
	t.ok(declared.has("world"), "keel declares world= on the backlinks")
	var fake = Fake.new()
	fake.body = "{\"data\":[],\"has_more\":false}"
	for config in [{"api_key": "ow_w_test"}, {"api_key": "ow_a_test", "world": "w1"}, {"world": "w1"}]:
		config.merge({"base_url": BASE, "transport": fake})
		await OWClient.new(config).backlinks("location", "l1", BACKLINKS_EVERY_OPTION)
	var sent: Array = fake.calls.map(func(q): return Array(q.url.get_slice("?", 1).split("&")).map(func(p): return p.get_slice("=", 0)))
	t.eq(sent.size(), 3, "three requests")
	t.eq(sent[0], ["source_type", "field", "fields", "limit", "cursor", "as"], "a world key, in the TypeScript SDK's order")
	for i in [1, 2]:
		var s: Array = sent[i].duplicate()
		s.sort()
		t.eq(s, declared, "with a world (%d)" % i)
	t.done()

func test_the_draught_policy_sends_every_query_parameter_keel_declares_world_from_an_account_token_or_no_key(t) -> void:
	# The nine policy keys are every key keel's document declares on the draught, but world: an account token's or a
	# keyless reader's world, sent beside them from those clients with a world, as the TypeScript SDK's draught() sends
	# it; a world key reads its own world and sends none. A key keel adds there fails here: add it to the policy.
	var declared: Array = _doc()["paths"]["/api/v2/character/{id}/context"]["GET"]["query"].duplicate()
	declared.sort()
	t.ok(declared.has("world"), "keel declares world= on the draught")
	var fake = Fake.new()
	for config in [{"api_key": "ow_w_test"}, {"api_key": "ow_a_test", "world": "w1"}, {"world": "w1"}]:
		config.merge({"base_url": BASE, "transport": fake})
		await OWClient.new(config).draught("c1", DRAUGHT_EVERY_KEY)
	var sent: Array = fake.calls.map(func(q): return Array(q.url.get_slice("?", 1).split("&")).map(func(p): return p.get_slice("=", 0)))
	t.eq(sent.size(), 3, "three requests")
	if sent.size() == 3:
		t.eq(sent[0], ["components", "mode", "as_of", "undated", "since", "budget", "depth", "compact", "lens"],
			"a world key, in the TypeScript SDK's order")
		for i in [1, 2]:
			var s: Array = sent[i].duplicate()
			s.sort()
			t.eq(s, declared, "with a world (%d)" % i)
	t.done()

func test_the_backlinks_page_reads_every_key_keel_serves_and_no_other(t) -> void:
	# A page's keys and a row's, held to each type's route both ways, as npm's wire check holds OwBacklinks and
	# OwBacklinkRow (4.235.0): a key keel adds, or one the client renames, fails here.
	var paths: Dictionary = _doc()["paths"]
	var page: Array = OWClient.Backlinks.KEYS.duplicate()
	var row: Array = OWClient.BacklinkRow.KEYS.duplicate()
	page.sort()
	row.sort()
	for r: String in paths.keys().filter(func(p): return p.ends_with("/{id}/backlinks")):
		var served: Array = paths[r]["GET"]["response"]
		var top := _top(served)
		var rows := _below(served, "data[].")
		top.sort()
		rows.sort()
		t.eq(page, top, "%s: OWClient.Backlinks reads every key of the page, and only those" % r)
		t.eq(row, rows, "%s: OWClient.BacklinkRow reads every key of a row, and only those" % r)
	t.done()

func test_the_changes_page_reads_what_keel_serves_and_every_key_of_a_row(t) -> void:
	var served: Array = _doc()["paths"]["/api/v2/changes"]["GET"]["response"]
	t.eq(OWClient.ChangesPage.KEYS.filter(func(k): return not served.has(k)), [], "OWClient.ChangesPage reads only keys keel serves")
	var rows := _below(served, "changes[].")
	var read: Array = OWClient.Change.KEYS.duplicate()
	rows.sort()
	read.sort()
	t.eq(read, rows, "OWClient.Change reads every key of a row, and only those")
	t.done()

## The row above is one-way, so a key keel adds to the kept place would be silent there. The TypeScript SDK's wire gate
## holds OwKept and OwKeptMove to the document both ways (4.251.0): every key keel serves on a walk's kept and on POST
## /me/kept's answer is one the models read, and none more.
func test_the_kept_place_is_read_whole_both_ways(t) -> void:
	var walk: Array = _doc()["paths"]["/api/v2/changes"]["GET"]["response"]
	t.ok(walk.has("kept"), "the walk's page serves kept")
	var served := _below(walk, "kept.")
	var read: Array = OWClient.Kept.KEYS.duplicate()
	served.sort()
	read.sort()
	t.eq(read, served, "OWClient.Kept reads every key keel serves on a walk's kept, and only those")
	var move := _top(_doc()["paths"]["/api/v2/me/kept"]["POST"]["response"])
	read = OWClient.KeptMove.KEYS.duplicate()
	move.sort()
	read.sort()
	t.eq(read, move, "OWClient.KeptMove reads every key keel serves on POST /me/kept, and only those")
	t.done()

func test_the_bulk_result_reads_what_keel_serves_and_every_key_of_a_slot(t) -> void:
	var served: Array = _doc()["paths"]["/api/v2/bulk"]["POST"]["response"]
	t.eq(OWClient.BulkResult.KEYS.filter(func(k): return not served.has(k)), [], "OWClient.BulkResult reads only keys keel serves")
	var slots := _below(served, "items[].")
	var read: Array = OWClient.BulkSlot.KEYS.duplicate()
	slots.sort()
	read.sort()
	t.eq(read, slots, "OWClient.BulkSlot reads every key of a slot, and only those")
	t.done()

func test_a_proposal_row_reads_every_key_keel_serves_on_one_and_only_those(t) -> void:
	# The queue, an element's list, and the {proposal} answers of propose, accept and decline serve one row, the
	# Proposal component: OWProposal reads it whole, both ways, on all 22 types.
	var paths: Dictionary = _doc()["paths"]
	var read: Array = OWProposal.KEYS.duplicate()
	read.sort()
	var answers := [["/api/v2/world/proposals", "GET", "data[]."]]
	for type in OWTypes.slugs():
		var base := "/api/v2/%s/{id}/proposals" % type
		answers.append_array([[base, "GET", "data[]."], [base, "POST", "proposal."],
			[base + "/{pid}/accept", "POST", "proposal."], [base + "/{pid}/decline", "POST", "proposal."]])
	for a in answers:
		var served := _below(paths[a[0]][a[1]]["response"], a[2])
		served.sort()
		t.eq(read, served, "%s %s: OWProposal reads every key of its row, and only those" % [a[1], a[0]])
	for a in [["/api/v2/world/proposals", "GET"], ["/api/v2/character/{id}/proposals", "GET"]]:
		var top := _top(paths[a[0]][a[1]]["response"])
		t.eq(OWProposal.Page.KEYS.filter(func(k): return not top.has(k)), [], "OWProposal.Page reads only what %s serves" % a[0])
	for c in [[OWProposal.Accepted.KEYS, "/api/v2/character/{id}/proposals/{pid}/accept"],
			[OWProposal.Reviewed.KEYS, "/api/v2/character/{id}/review"]]:
		var keys: Array = c[0].duplicate()
		var top := _top(paths[c[1]]["POST"]["response"])
		keys.sort()
		top.sort()
		t.eq(keys, top, "%s: every key of the answer, and only those" % c[1])
	t.done()

func test_every_write_answers_the_element_a_model_reads(t) -> void:
	# create, upsert, patch and edit_links answer the element whole: the keys a model reads are served there too.
	var paths: Dictionary = _doc()["paths"]
	for type in OWTypes.slugs():
		for op in [paths["/api/v2/" + type]["POST"], paths["/api/v2/" + type + "/{id}"]["PUT"],
				paths["/api/v2/" + type + "/{id}"]["PATCH"], paths["/api/v2/" + type + "/{id}/links/{field}"]["POST"]]:
			var served := _top(op["response"])
			for key in _model_keys(type):
				if not NOT_SERVED.has(key):
					t.ok(served.has(key), "%s.%s is not a key a write's answer serves" % [type, key])
	t.done()

func test_the_reading_aids_are_the_packet_owcharter_served_reads(t) -> void:
	# reading_aids beside front_door on /me (and an agent's join answer): OWCharter.served reads
	# {charter, guide, domains, strand}, the packet to_dict writes. keel always serves the strand (serial 100).
	var empty := {"reading_aids": {"charter": null, "guide": null, "domains": [],
		"strand": {"narrative": null, "event": null, "location": null, "character": null, "now": null, "same": null}}}
	var read: Array = OWCharter.served(empty).to_dict().keys()
	read.sort()
	for op in [["/api/v2/me", "GET"], ["/api/v2/join", "POST"]]:
		var served := _below(_doc()["paths"][op[0]][op[1]]["response"], "reading_aids.")
		served.sort()
		t.eq(read, served, "%s %s" % [op[1], op[0]])
	t.done()

func test_every_key_a_join_model_reads_is_one_keel_serves(t) -> void:
	# The join answers, one level down as the fixture lists them: a glimpse's things and links are not listed below
	# that, so their keys are held by the glimpse vector in test_join.gd instead.
	var paths: Dictionary = _doc()["paths"]
	var preview: Array = paths["/api/v2/join/preview"]["POST"]["response"]
	var joined: Array = paths["/api/v2/join"]["POST"]["response"]
	var membership: Array = paths["/api/v2/account/join"]["POST"]["response"]
	for c in [
		[OWJoin.Preview.KEYS, _top(preview), "OWJoin.Preview", ""],
		[OWJoin.World.KEYS, _below(preview, "world."), "a preview's OWJoin.World", "/api/v2/join/preview world."],
		[OWJoin.Pick.KEYS, _below(preview, "characters[]."), "OWJoin.Pick", ""],
		[OWJoin.Glimpse.KEYS, _below(preview, "glimpse."), "OWJoin.Glimpse", ""],
		[OWJoin.Joined.KEYS, _top(joined), "OWJoin.Joined", ""],
		[OWJoin.World.KEYS, _below(joined, "world."), "a join's OWJoin.World", ""],
		[OWJoin.Character.KEYS, _below(joined, "character."), "OWJoin.Character", ""],
		[OWJoin.Seat.KEYS, _below(joined, "seat."), "OWJoin.Seat", ""],
		[OWJoin.JoinedMembership.KEYS, _top(membership), "OWJoin.JoinedMembership", ""],
	]:
		var served: Array = c[1]
		var unserved: Array = c[0].filter(func(k): return not served.has(k) and not JOIN_NOT_SERVED.has(c[3] + k))
		t.eq(unserved, [], "%s reads only keys keel serves (%s)" % [c[2], ", ".join(served)])
	for k: String in JOIN_NOT_SERVED:
		t.ok(not preview.has(k.trim_prefix("/api/v2/join/preview ")), "keel serves %s now; drop it from JOIN_NOT_SERVED" % k)
	t.done()

func test_the_preview_reads_every_key_keel_serves_on_it(t) -> void:
	# The other way round, for the preview alone (the Unity SDK's ThePreview_ReadsEveryKeyKeelServesOnIt; npm's wire
	# check holds OwJoinPreview and its glimpse both ways since 4.189.0): a screen reads a preview whole before anyone
	# joins, so a key keel adds there fails here until it is read.
	var served: Array = _doc()["paths"]["/api/v2/join/preview"]["POST"]["response"]
	var below := {"world.": OWJoin.World.KEYS, "characters[].": OWJoin.Pick.KEYS, "glimpse.": OWJoin.Glimpse.KEYS}
	var unread := []
	for k: String in served:
		var read: Array = OWJoin.Preview.KEYS
		var key := k
		for prefix: String in below:
			if k.begins_with(prefix):
				read = below[prefix]
				key = k.trim_prefix(prefix)
		if not read.has(key):
			unread.append(k)
	t.eq(unread, [], "OWJoin.Preview reads every key keel serves on a preview")
	for k in ["glimpse.things", "glimpse.links", "glimpse.picked_by", "note", "characters[].taken"]:
		t.ok(served.has(k), "keel serves %s on a preview" % k)
	t.done()

func test_the_agents_seat_reads_every_key_keel_serves_on_it(t) -> void:
	# The other way round for an agent's seat (npm's wire gate holds the agent join's seat both ways): a key keel adds
	# there fails here until OWJoin.Seat reads it (4.230.0: ends_at, a visit's end).
	var served := _below(_doc()["paths"]["/api/v2/join"]["POST"]["response"], "seat.")
	var read: Array = OWJoin.Seat.KEYS.duplicate()
	served.sort()
	read.sort()
	t.eq(read, served, "OWJoin.Seat reads every key keel serves on an agent's seat, and only those")
	t.done()

func test_the_members_and_me_answers_serve_what_their_docs_name(t) -> void:
	# members() and me() answer the bodies as served; their doc comments name these keys.
	var members: Array = _below(_doc()["paths"]["/api/v2/members"]["GET"]["response"], "data[].")
	for k in ["id", "kind", "role", "character", "status", "lenses", "lenses_from", "name", "ends_at"]:
		t.ok(members.has(k), "GET /members serves data[].%s" % k)
	var me: Array = _top(_doc()["paths"]["/api/v2/me"]["GET"]["response"])
	for k in ["world", "scope", "kind", "role", "membership", "character", "lenses", "reading_aids", "front_door",
			"ends_at", "kept_cursor"]:
		t.ok(me.has(k), "GET /me serves %s" % k)
	var door := _below(_doc()["paths"]["/api/v2/me"]["GET"]["response"], "front_door.")
	for k in ["charter_text", "charter_text_more"]:
		t.ok(door.has(k), "GET /me serves front_door.%s" % k)
	t.done()

# -- Errors -------------------------------------------------------------------------------------------------------------

func test_every_error_code_a_helper_names_is_one_keel_lists(t) -> void:
	var listed: Dictionary = _doc()["error_codes"]
	var source := FileAccess.get_file_as_string("res://addons/onlyworlds/ow_api_error.gd")
	var named := {}
	for m in RegEx.create_from_string("code == \"([a-z_]+)\"").search_all(source):
		named[m.get_string(1)] = true
	# A match arm: a line of quoted codes alone, ending with its colon.
	for m in RegEx.create_from_string("(?m)^\\t+((?:\"[a-z_]+\", )*\"[a-z_]+\"):$").search_all(source):
		for q in RegEx.create_from_string("\"([a-z_]+)\"").search_all(m.get_string(1)):
			named[q.get_string(1)] = true
	t.ok(named.size() > 5, "the helpers' codes were read: %s" % [named.keys()])
	t.ok(named.has("not_found") and named.has("media_unavailable"), "both forms read, a comparison and a match arm")
	for code in named:
		t.ok(listed.has(code) or RESERVED.has(code), "'%s' is named by an OWApiError helper but keel's document does not list it" % code)
	for m in RegEx.create_from_string("status == (\\d+) and code == \"([a-z_]+)\"").search_all(source):
		var code := m.get_string(2)
		if not listed.has(code):
			continue
		var want = listed[code]
		var statuses: Array = want if want is Array else [want]
		t.ok(statuses.has(float(m.get_string(1))), "'%s': a helper checks status %s, keel lists %s" % [code, m.get_string(1), want])
	for code in RESERVED:
		t.ok(not listed.has(code), "'%s' is listed by keel now; drop it from RESERVED" % code)
	t.done()

func test_every_key_of_the_error_envelope_is_one_owapierror_reads_and_only_those(t) -> void:
	var declared = _doc().get("error_keys")
	t.ok(declared is Array, "the fixture has no error_keys: refresh it with the Unity SDK's tools/refresh_wire.py")
	if not (declared is Array):
		t.done()
		return
	for k in declared:
		t.ok(ERROR_KEYS_READ.has(k) or ERROR_KEYS_NOT_READ.has(k),
			"keel's error envelope declares '%s', which OWApiError does not read: read it, or name it in ERROR_KEYS_NOT_READ with why" % k)
	for k in ERROR_KEYS_READ:
		t.ok(declared.has(k), "'%s' is not in keel's error envelope: drop it from ERROR_KEYS_READ" % k)
	for k in ERROR_KEYS_NOT_READ:
		t.ok(declared.has(k), "'%s' is not in keel's error envelope: drop it from ERROR_KEYS_NOT_READ" % k)
	# Each key named as read is driven through the client's own parser, on the answer that carries it.
	var envelope := func(code: String, param: Variant) -> Dictionary:
		return {"type": "invalid_request", "code": code, "message": "probe message", "param": param,
			"doc_url": "https://example.invalid/e"}
	var parse := func(status: int, error: Dictionary) -> OWApiError:
		return OWApiError.from_response(status, JSON.stringify({"error": error}), {})
	var plain: OWApiError = parse.call(422, {"type": "api_error", "code": "probe_code", "message": "probe message",
		"param": "probe_param", "doc_url": "https://example.invalid/e"})
	var resync: Dictionary = envelope.call("resync_required", "since")
	resync["reason"] = "role"
	var sized: Dictionary = envelope.call("invalid_request", null)
	sized["limit"] = "element_bytes"
	var link: Dictionary = envelope.call("invalid_link", "friends")
	link["target_type"] = "probe-type"
	link["target_id"] = "probe-id"
	var fields: Dictionary = envelope.call("invalid_request", "fields")
	fields["unknown_fields"] = ["probe-name"]
	fields["types_with_field"] = {"probe-name": ["probe-type"]}
	fields["allowed_fields"] = ["probe-allowed"]
	var target = parse.call(400, link).link_target()
	var refusal = parse.call(422, fields).fields_refusal()
	var surfaced := {
		"type": plain.type == "api_error",
		"code": plain.code == "probe_code",
		"message": plain.message == "probe message",
		"param": plain.param == "probe_param",
		"doc_url": plain.doc_url == "https://example.invalid/e",
		"reason": parse.call(409, resync).resync_reason() == "role",
		"limit": parse.call(422, sized).limit() == "element_bytes",
		"target_type": target != null and target.type == "probe-type",
		"target_id": target != null and target.id == "probe-id",
		"unknown_fields": refusal != null and refusal.unknown_fields == ["probe-name"],
		"types_with_field": refusal != null and refusal.types_with_field == {"probe-name": ["probe-type"]},
		"allowed_fields": refusal != null and refusal.allowed_fields == ["probe-allowed"],
	}
	for k in ERROR_KEYS_READ:
		t.ok(surfaced.get(k, false), "'%s' is named as read, but %s does not surface it from an envelope that carries it" % [k, ERROR_KEYS_READ[k]])
	t.done()
