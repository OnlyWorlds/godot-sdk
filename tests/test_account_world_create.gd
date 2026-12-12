extends RefCounted
## OWClient.create_account_world (POST /account/worlds), a new world on a signed-in account, over a fake transport.
## Ported from the TypeScript SDK's test/account-worlds.test.mjs and test/api-pin.test.mjs, and the Unity SDK's
## Tests/Editor/OWAccountWorldTests.cs: the Bearer alone, a body of the name and only the options given, in the server's
## spelling; the PIN dance an account with no PIN goes through; the 201 answered as served; and what any other key, or
## an option the call does not take, gets: a refusal, nothing sent.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://keel.test/api/v2"
const TOKEN := "ow_a_acct"

## The 201 as the server builds it: the world's row as the account's list shows it, plus the full key once.
const CREATED := {
	"id": "018f0000-0000-7000-8000-0000000000w1", "name": "Ostvik", "role": "owner", "public_read": false,
	"keys": [{"name": "my-game", "last4": "abcd", "scope": "WRITE", "revoked": false, "ended": false}],
	"key": "ow_w_fullwritekeyabcd",
}
const SOURCE := {"server": "https://www.onlyworlds.com", "world": "w0", "at": "2026-10-23T08:00:00Z"}
const PRODUCER := {"tool": "my-game", "version": "1.0.0", "input": "folder"}
const SOURCE_JSON := "{\"server\":\"https://www.onlyworlds.com\",\"world\":\"w0\",\"at\":\"2026-10-23T08:00:00Z\"}"
const PRODUCER_JSON := "{\"tool\":\"my-game\",\"version\":\"1.0.0\",\"input\":\"folder\"}"

static func _client(fake, key: Variant = TOKEN, more := {}) -> OWClient:
	var config := {"base_url": BASE, "transport": fake}
	if key != null:
		config["api_key"] = key
	config.merge(more, true)
	return OWClient.new(config)

static func _made(status := 201) -> Variant:
	var fake = Fake.new()
	fake.status = status
	fake.body = JSON.stringify(CREATED)
	return fake

# npm account-worlds.test.mjs:46; Unity OWAccountWorldTests.cs:49.
func test_it_sends_post_account_worlds_with_the_bearer_and_the_name_alone_and_answers_the_201_as_served(t) -> void:
	var fake = _made()
	var r: OWClient.Reply = await _client(fake, TOKEN, {"world": "w9"}).create_account_world("Ostvik")
	t.ok(r.ok, "made: %s" % [r.error])
	t.eq(fake.calls.size(), 1, "one request")
	if fake.calls.size() == 1:
		var q: OWTransport.Request = fake.calls[0]
		t.eq(q.method, "POST", "method")
		t.eq(q.url, BASE + "/account/worlds", "no world=, even on a client that names one")
		t.eq(q.headers, {"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"}, "the Bearer and the media type alone")
		t.eq(q.body, "{\"name\":\"Ostvik\"}", "the name alone")
	if r.ok:
		t.eq(r.value, CREATED, "the 201 as served, a Dictionary as list_account_worlds' rows are")
		t.eq(r.value["key"], "ow_w_fullwritekeyabcd", "the full write key, this once")
	t.done()

# npm account-worlds.test.mjs:58; Unity OWAccountWorldTests.cs:86 and :94.
func test_each_option_alone_is_sent_in_the_servers_spelling_and_nothing_else_beside_the_name(t) -> void:
	var cases := [
		[{"pin": "4821"}, "\"pin\":\"4821\""],
		[{"pin": 4821}, "\"pin\":4821"],
		[{"key_name": "my-game · windows"}, "\"key_name\":\"my-game · windows\""],
		[{"key_name": null}, "\"key_name\":null"],
		[{"source": SOURCE}, "\"source\":" + SOURCE_JSON],
		[{"source": null}, "\"source\":null"],
		[{"producer": PRODUCER}, "\"producer\":" + PRODUCER_JSON],
		[{"producer": null}, "\"producer\":null"],
	]
	for c in cases:
		var fake = _made()
		await _client(fake).create_account_world("Ostvik", c[0])
		t.eq(fake.last().body if fake.calls.size() == 1 else null, "{\"name\":\"Ostvik\"," + c[1] + "}", JSON.stringify(c[0]))
	var all = _made()
	await _client(all).create_account_world("Ostvik", {"producer": PRODUCER, "source": SOURCE, "key_name": "k", "pin": "4821"})
	t.eq(all.last().body if all.calls.size() == 1 else null,
		"{\"name\":\"Ostvik\",\"pin\":\"4821\",\"key_name\":\"k\",\"source\":" + SOURCE_JSON
		+ ",\"producer\":" + PRODUCER_JSON + "}", "all four, in the server's order")
	t.done()

# npm account-worlds.test.mjs:85 and api-pin.test.mjs:68 (an account token: never the PIN); Unity OWAccountWorldTests.cs:175.
func test_an_agent_client_with_a_name_and_a_pin_sends_no_pin_no_agent_no_client_and_no_idempotency_key(t) -> void:
	var fake = _made()
	await _client(fake, TOKEN, {"agent": true, "client": "my-game", "api_pin": "1234"}).create_account_world("Ostvik")
	t.eq(fake.last().headers if fake.calls.size() == 1 else null,
		{"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"}, "the Bearer and the media type alone")
	t.done()

# npm account-worlds.test.mjs:91; Unity OWAccountWorldTests.cs:198-204.
func test_the_pin_dance_a_fresh_accounts_422_names_the_pin_and_the_retry_with_it_makes_the_world(t) -> void:
	var fake = Fake.new()
	fake.then(422, JSON.stringify({"error": {"type": "invalid_request_error", "code": "invalid_request", "param": "pin",
		"message": "Your account has no PIN yet. Provide 'pin' (4 digits, 1000-9999) with your first world; it becomes your account PIN and the write wall on all your worlds."}}))
	fake.then(201, JSON.stringify(CREATED))
	var c := _client(fake)
	var first: OWClient.Reply = await c.create_account_world("Ostvik", {"key_name": "k"})
	t.ok(first.error != null and first.error.kind == OWApiError.API, "an API error (%s)" % [first.error])
	if first.error:
		t.eq(first.error.status, 422, "")
		t.eq(first.error.code, "invalid_request", "")
		t.eq(first.error.param, "pin", "the PIN is what it asks for")
		t.ok(first.error.is_validation_error(), "")
	var made: OWClient.Reply = await c.create_account_world("Ostvik", {"key_name": "k", "pin": "4821"})
	t.ok(made.ok, "made: %s" % [made.error])
	if made.ok:
		t.eq(made.value["key"], CREATED["key"], "")
	t.eq(fake.calls.map(func(q): return q.body), ["{\"name\":\"Ostvik\",\"key_name\":\"k\"}",
		"{\"name\":\"Ostvik\",\"pin\":\"4821\",\"key_name\":\"k\"}"], "the two bodies")
	t.done()

# npm account-worlds.test.mjs:113 (an unknown option, a world key); Unity OWAccountWorldTests.cs:216-224.
func test_an_unknown_option_or_a_value_of_the_wrong_kind_is_refused_and_nothing_is_sent(t) -> void:
	var cases := [
		[{"keyName": "k"}, "unknown option 'keyName'"],
		[{"pn": "4821"}, "unknown option 'pn'"],
		[{"name": "Other"}, "unknown option 'name'"],
		[{"idempotency_key": "k1"}, "unknown option 'idempotency_key'"],
		[{"pin": 48.21}, "pin is"],
		[{"pin": true}, "pin is"],
		[{"key_name": 7}, "key_name is a String"],
		[{"source": "https://x"}, "source is a Dictionary"],
		[{"producer": ["atlas"]}, "producer is a Dictionary"],
	]
	for c in cases:
		var fake = _made()
		var r: OWClient.Reply = await _client(fake).create_account_world("Ostvik", c[0])
		t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains(c[1]),
			"%s: refused, '%s' (%s)" % [JSON.stringify(c[0]), c[1], r.error])
		if r.error:
			t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the words say so" % JSON.stringify(c[0]))
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % JSON.stringify(c[0]))
	t.done()

# npm account-worlds.test.mjs:121 and world-reads.test.mjs:341 ('account'); Unity OWAccountWorldTests.cs:220-224 and
# OWWorldReadTests.cs:329.
func test_any_key_but_an_account_token_is_refused_and_nothing_is_sent(t) -> void:
	for key in ["ow_r_read", "ow_w_write", "0000000001", null]:
		var fake = _made()
		var c := _client(fake, key, {"world": "w1"} if key == null else {"api_pin": "1234"})
		var r: OWClient.Reply = await c.create_account_world("Ostvik")
		t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "%s: refused" % [key])
		if r.error:
			t.ok(r.error.message.contains("account token"), "%s: names what it needs (%s)" % [key, r.error.message])
			t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the words say so" % [key])
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % [key])
	t.done()

# The name and the key's name are the server's to judge, as in the TypeScript SDK (createAccountWorld checks only that
# a name is given): a blank name goes as given and comes back the server's 422 naming it.
func test_a_blank_name_is_sent_as_given_and_the_servers_422_names_it(t) -> void:
	var fake = Fake.new()
	fake.status = 422
	fake.body = "{\"error\":{\"type\":\"invalid_request_error\",\"code\":\"invalid_request\",\"message\":\"name is required.\",\"param\":\"name\"}}"
	var r: OWClient.Reply = await _client(fake).create_account_world("  ", {"key_name": ""})
	t.eq(fake.last().body if fake.calls.size() == 1 else null, "{\"name\":\"  \",\"key_name\":\"\"}", "sent as given")
	t.eq(r.error.param if r.error else "", "name", "the server's answer, its param read")
	t.done()

# The caller's own source and producer are copied, not held, and one that holds itself is refused (as every write's body).
func test_the_callers_options_are_left_alone_and_a_source_that_holds_itself_is_refused(t) -> void:
	var fake = _made()
	var source := SOURCE.duplicate(true)
	var options := {"source": source, "pin": "4821"}
	await _client(fake).create_account_world("Ostvik", options)
	t.eq(options, {"source": SOURCE, "pin": "4821"}, "the options as given")
	var cyclic := {"server": "https://x"}
	cyclic["self"] = cyclic
	var none = _made()
	var r: OWClient.Reply = await _client(none).create_account_world("Ostvik", {"source": cyclic})
	t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains("holds itself"), "%s" % [r.error])
	t.eq(none.calls.size(), 0, "nothing sent")
	cyclic.erase("self")
	t.done()
