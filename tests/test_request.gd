extends RefCounted
## OWClient.request, the raw request: any route of the server's, on the client's own rules, through a fake transport. What
## it adds (the key, the PIN where the server checks it, world=, the write headers it is asked for), what it never adds
## (a cleaned body), how it answers, and what is refused before anything is sent. Mirrors the TypeScript SDK's request
## (public from 4.0.0; test/api-pin.test.mjs, test/world-reads.test.mjs, test/v2-client.test.mjs) and the Unity SDK's
## RequestAsync (OWRequestRouteTests), each test naming the one it follows.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"

## An agent client with its own name and a PIN: every header a write could carry, so a request that must leave one out
## is seen leaving it out.
func _make(fake, key: Variant = "ow_w_test", pin: Variant = "1234", world: Variant = null) -> OWClient:
	var config := {"api_key": key, "api_pin": pin, "base_url": BASE, "transport": fake, "agent": true, "client": "atlas"}
	if world != null:
		config["world"] = world
	return OWClient.new(config)

static func _header_names(request) -> Array:
	var names: Array = request.headers.keys()
	names.sort()
	return names

static func _refused(t, r: OWClient.Reply, words: String, label: String) -> void:
	t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains(words),
		"%s: refused, '%s' (got %s)" % [label, words, r.error.message if r.error != null else "no error"])
	if r.error != null:
		t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the refusal says so (%s)" % [label, r.error.message])

## OWRequestRouteTests.Request_AGet_SendsTheKeyWithoutItsPin_TheQueryAsGiven_AndAnswersTheBodyAsServed: the base URL,
## the path, the query as given; a read, so the key without its PIN; the body as served.
func test_a_get_sends_the_key_without_its_pin_the_query_as_given_and_answers_the_body_as_served(t) -> void:
	var served := "{\"data\":[{\"at\":\"2026-10-31T05:00:00.5+00:00\"}],\"used_bytes\":3}"
	var fake = Fake.new()
	fake.body = served
	var r: OWClient.Reply = await _make(fake).request("GET", "/world/files", {"query": "a=1&b=x%20y"})
	t.ok(r.ok, "answered (%s)" % r.error)
	t.eq(fake.calls.size(), 1, "one request")
	var a = fake.last()
	t.eq(a.method, "GET", "")
	t.eq(a.url, BASE + "/world/files?a=1&b=x%20y", "the query as given, not escaped again")
	t.eq(a.body, null, "no body")
	t.eq(_header_names(a), ["API-Key"], "a read: no PIN, no write header")
	t.eq(r.value, JSON.parse_string(served), "the body as served")
	t.eq(r.value["data"][0]["at"], "2026-10-31T05:00:00.5+00:00", "a time stays the string it was")
	t.done()

## OWRequestRouteTests.Request_AWrite_SendsTheBodyAsGiven_ThePin_AndTheWriteHeadersAsAsked: the body exactly as given
## (nothing cleaned: no read-only key left out, a null stays null), the PIN on a write, and the write headers as asked:
## write is X-OW-Agent on an agent client, element_write X-OW-Client.
func test_a_write_sends_the_body_as_given_the_pin_and_the_write_headers_as_asked(t) -> void:
	var body := {"id": "c1", "name": null, "created_at": "2026-01-01", "x_tool": 1}
	var given := body.duplicate(true)
	var fake = Fake.new()
	var r: OWClient.Reply = await _make(fake).request("PATCH", "/character/c1/", {"body": body, "write": true,
		"element_write": true, "if_match": 7, "idempotency_key": "k1"})
	t.ok(r.ok, "answered (%s)" % r.error)
	var a = fake.last()
	t.eq(a.method, "PATCH", "")
	t.eq(a.url, BASE + "/character/c1/", "")
	t.eq(a.body, "{\"id\":\"c1\",\"name\":null,\"created_at\":\"2026-01-01\",\"x_tool\":1}", "as given, nothing cleaned")
	t.eq(body, given, "the caller's body is not changed")
	t.eq(_header_names(a), ["API-Key", "API-Pin", "Content-Type", "Idempotency-Key", "If-Match", "X-OW-Agent",
		"X-OW-Client"], "every header a write could carry")
	t.eq(a.headers.get("API-Pin"), "1234", "")
	t.eq(a.headers.get("If-Match"), "\"7\"", "quoted")
	t.eq(a.headers.get("Idempotency-Key"), "k1", "")
	t.eq(a.headers.get("X-OW-Agent"), "1", "")
	t.eq(a.headers.get("X-OW-Client"), "atlas", "")
	await _make(fake).request("POST", "/character/c1/files", {"body": {}, "write": true})
	t.eq(_header_names(fake.last()), ["API-Key", "API-Pin", "Content-Type", "X-OW-Agent"], "write alone")
	await _make(fake).request("POST", "/character/c1/proposals/p1/accept", {"element_write": true})
	t.eq(_header_names(fake.last()), ["API-Key", "API-Pin", "X-OW-Client"], "element_write alone")
	await _make(fake).request("DELETE", "/character/c1/hidden")
	t.eq(_header_names(fake.last()), ["API-Key", "API-Pin"], "neither: no write header")
	await _make(fake).request("PUT", "/me/lenses", {"body": [1, 2]})
	t.eq(fake.last().body, "[1,2]", "any JSON value, a list included")
	t.done()

## The TypeScript SDK's test/api-pin.test.mjs, "API-Pin is derived from the method": a GET to any path but /me carries
## none, any other method does.
func test_the_pin_is_derived_from_the_method_a_get_but_me_carries_none_any_other_method_does(t) -> void:
	var fake = Fake.new()
	var c := OWClient.new({"api_key": "ow_w_test", "api_pin": "1234", "base_url": BASE, "transport": fake})
	var reads := ["/world/", "/members/", "/character/x/", "/account/allowance", "/me/character", "/mex", "/x/me/",
		"/future/route/"]
	for path in reads:
		await c.request("GET", path)
	for i in reads.size():
		t.ok(not fake.calls[i].headers.has("API-Pin"), "GET %s" % reads[i])
	await c.request("GET", "/me")
	await c.request("GET", "/me/")
	t.eq(fake.calls[reads.size()].headers.get("API-Pin"), "1234", "GET /me")
	t.eq(fake.calls[reads.size() + 1].headers.get("API-Pin"), "1234", "GET /me/")
	var writes := [["POST", "/future/route/"], ["PATCH", "/world/"], ["PUT", "/x/"], ["DELETE", "/x/"]]
	for w in writes:
		await c.request(w[0], w[1])
	for i in writes.size():
		t.eq(fake.calls[reads.size() + 2 + i].headers.get("API-Pin"), "1234", "%s %s" % writes[i])
	t.eq(fake.calls.size(), reads.size() + 2 + writes.size(), "each sent")
	t.done()

## OWRequestRouteTests.Request_OnAnAccountToken_KeepsTheClientsRules, with the TypeScript SDK's test/world-reads.test.mjs
## "request(), the escape hatch, on an account client": an /account route with its Bearer alone; any other route refused
## unless it is a world read (world_read, world= from the config's world) or a route the server declares the account
## token on (account_token); "world" without a world refused; auth false with no credential.
func test_an_account_token_keeps_the_clients_rules(t) -> void:
	var fake = Fake.new()
	var r: OWClient.Reply = await _make(fake, "ow_a_acct").request("GET", "/account/tokens")
	t.ok(r.ok, "an account route (%s)" % r.error)
	t.eq(_header_names(fake.last()), ["Authorization"], "the Bearer alone")
	t.eq(fake.last().headers.get("Authorization"), "Bearer ow_a_acct", "")
	_refused(t, await _make(fake, "ow_a_acct").request("GET", "/world/"), "needs a world key", "a world route unmarked")
	_refused(t, await _make(fake, "ow_a_acct").request("GET", "/world/", {"world_read": true}), "names the world",
		"a world read needs the config's world")
	_refused(t, await _make(fake, "ow_a_acct").request("PUT", "/me/lenses", {"account_token": "world"}), "names the world",
		"account_token world needs the config's world")
	for case in [["GET", "/future/route/", {}], ["POST", "/character/", {"world_read": true}],
			["PATCH", "/world/", {"world_read": true}], ["GET", "/accounts/x", {}], ["GET", "/world/account/", {}]]:
		_refused(t, await _make(fake, "ow_a_acct", null, "w9").request(case[0], case[1], case[2]), "needs a world key",
			"%s %s" % [case[0], case[1]])
	t.eq(fake.calls.size(), 1, "nothing sent by the refusals")
	await _make(fake, "ow_a_acct", null, "w9").request("GET", "/character/", {"world_read": true, "query": "limit=5"})
	t.eq(fake.last().url, BASE + "/character/?limit=5&world=w9", "world= after the query as given")
	await _make(fake, "ow_a_acct", null, "w9").request("PUT", "/me/lenses", {"body": {"lenses": null},
		"account_token": "world"})
	t.eq(fake.last().url, BASE + "/me/lenses?world=w9", "")
	t.eq(fake.last().body, "{\"lenses\":null}", "")
	await _make(fake, "ow_a_acct", null, "w9").request("GET", "/world/w1/lenses", {"account_token": "path"})
	t.eq(fake.last().url, BASE + "/world/w1/lenses", "the path names the world: no world=")
	await _make(fake, "ow_a_acct", null, "w9").request("GET", "/account")
	t.eq(fake.last().url, BASE + "/account", "an account route: no world=")
	await _make(fake, "ow_a_acct", null, "w9").request("GET", "/health/", {"auth": false})
	t.eq(fake.last().headers, {}, "auth false: no credential")
	t.eq(fake.last().url, BASE + "/health/", "auth false: no world=")
	t.done()

## OWRequestRouteTests.Request_OnAKeylessClient_ReadsTheWorldItNames_AndIsRefusedAnythingElse.
func test_a_keyless_client_reads_the_world_it_names_and_is_refused_anything_else(t) -> void:
	var fake = Fake.new()
	var keyless := OWClient.new({"world": "w1", "base_url": BASE, "transport": fake})
	var r: OWClient.Reply = await keyless.request("GET", "/world/", {"world_read": true})
	t.ok(r.ok, "a world read (%s)" % r.error)
	t.eq(fake.last().url, BASE + "/world/?world=w1", "")
	t.eq(fake.last().headers, {}, "no credential")
	_refused(t, await keyless.request("GET", "/me/"), "holds none", "a route that needs a key")
	_refused(t, await keyless.request("POST", "/character/", {"body": {}, "world_read": true}), "holds none",
		"a world read is a GET")
	_refused(t, await keyless.request("GET", "/world/w1/lenses", {"account_token": "path"}), "holds none",
		"account_token is the account token's")
	t.eq(fake.calls.size(), 1, "nothing sent by the refusals")
	t.done()

## OWRequestRouteTests.Request_Answers_A202ProposalWhenProposable_NullForNoBody_AndKeelsRefusalAsAnError.
func test_it_answers_a_202_proposal_when_proposable_null_for_no_body_and_the_servers_refusal_as_an_error(t) -> void:
	var fake = Fake.new()
	fake.status = 202
	fake.body = "{\"proposal\":{\"id\":\"p1\",\"state\":\"open\"}}"
	var r: OWClient.Reply = await _make(fake).request("PATCH", "/character/c1/", {"body": {"name": "x"},
		"proposable": true})
	t.ok(r.error != null and r.error.status == 202 and r.error.proposal is Dictionary, "a proposal, not the element")
	if r.error != null and r.error.proposal is Dictionary:
		t.eq(r.error.proposal.get("id"), "p1", "")
	r = await _make(fake).request("PATCH", "/character/c1/", {"body": {}})
	t.ok(r.ok, "not proposable: answered (%s)" % r.error)
	t.eq(r.value, {"proposal": {"id": "p1", "state": "open"}}, "not proposable: the 202's body as served")
	fake = Fake.new()
	fake.status = 204
	fake.body = ""
	r = await _make(fake).request("DELETE", "/character/c1/")
	t.ok(r.ok and r.value == null, "a 204: null (%s)" % r.error)
	fake.status = 200
	r = await _make(fake).request("POST", "/x")
	t.ok(r.ok and r.value == null, "an empty 200: null (%s)" % r.error)
	fake.body = "[1,2]"
	r = await _make(fake).request("GET", "/x")
	t.eq(r.value, [1.0, 2.0], "any JSON value, as served")
	fake.status = 404
	fake.body = "{\"error\":{\"type\":\"not_found\",\"code\":\"not_found\",\"message\":\"No.\"}}"
	r = await _make(fake).request("GET", "/character/c9/")
	t.ok(r.error != null and r.error.is_not_found(), "the server's refusal (%s)" % r.error)
	t.done()

## The TypeScript SDK's ifNoneMatch: the tag sent exactly as given. A 304 answers null with the response beside it (its
## status and headers), as npm's request answers one to a caller that reads the tag (onEtag); a Reply always carries the
## response, so the tag is read there.
func test_if_none_match_is_sent_as_given_and_a_304_answers_null_with_the_response(t) -> void:
	var fake = Fake.new()
	fake.then(304, "", {"etag": "W/\"9\""})
	var r: OWClient.Reply = await _make(fake).request("GET", "/world/files", {"if_none_match": "W/\"8\""})
	t.eq(fake.last().headers.get("If-None-Match"), "W/\"8\"", "as given, nothing quoted")
	t.ok(r.ok and r.value == null, "a 304: null (%s)" % r.error)
	t.eq(r.response.status, 304, "the status beside it")
	t.eq(r.response.header("etag"), "W/\"9\"", "the tag beside it")
	fake.then(304, "")
	r = await _make(fake).request("GET", "/world/files")
	t.ok(r.error != null and r.error.status == 304, "a 304 without a tag sent is an error (%s)" % r.error)
	t.done()

## OWRequestRouteTests.Request_AMethodOrPathItCannotSend_IsRefused_NothingSent, with the TypeScript SDK's options fence
## (test/options.test.mjs, request#2: an unknown option) and its accountToken check (test/v2-client.test.mjs, "accountToken
## is 'path' or 'world'").
func test_a_method_path_or_option_it_cannot_send_is_refused_nothing_sent(t) -> void:
	var fake = Fake.new()
	var c := _make(fake)
	for method in ["", "get", "Post", "HEAD", "OPTIONS"]:
		_refused(t, await c.request(method, "/world/"), "the method is one of GET, POST, PUT, PATCH, DELETE",
			"method %s" % JSON.stringify(method))
	for path in ["", "world/", "/world/?a=1", "/world/#x", "https://evil.example/x"]:
		_refused(t, await c.request("GET", path), "the path is the route under base_url", "path %s" % JSON.stringify(path))
	_refused(t, await c.request("GET", "/world/", {"body": {}}), "a GET carries no body", "a body on a GET")
	_refused(t, await c.request("DELETE", "/character/c1/", {"if_match": -1}), "if_match is a whole number", "If-Match -1")
	_refused(t, await c.request("GET", "/character/", {"worldRead": true}), "unknown option 'worldRead'", "an unknown option")
	for bad in [true, "query", 1, ""]:
		_refused(t, await c.request("GET", "/world/w1/lenses", {"account_token": bad}), "account_token is \"path\" or \"world\"",
			"account_token %s" % var_to_str(bad))
	for opt in ["write", "element_write", "proposable", "world_read", "auth"]:
		_refused(t, await c.request("POST", "/x", {opt: "yes"}), "%s is a bool" % opt, opt)
	for opt in ["query", "idempotency_key", "if_none_match"]:
		_refused(t, await c.request("GET", "/x", {opt: 3}), opt, opt)
	_refused(t, await c.request("POST", "/x", {"body": {"w": INF}}), "Infinity", "a body JSON cannot carry")
	t.eq(fake.calls.size(), 0, "nothing sent")
	var unbuilt := OWClient.new({"api_key": "ow_w_test", "page_size": "many", "transport": fake})
	_refused(t, await unbuilt.request("GET", "/world/"), "OWClient was not built", "a client not built")
	t.eq(fake.calls.size(), 0, "nothing sent")
	t.done()
