extends RefCounted
## OWClient.draught: what one Character knows, GET /character/{id}/context, through a fake transport. What it sends with
## and without its policy, that the packet comes back as served (the fixed shape and the compact one), and what is
## refused before anything is sent. The world reads of an account token and of no key are test_client.gd's sweep; the
## query keys held to the server's document are test_client_wire.gd's. Mirrors the TypeScript SDK's draught
## (test/v2-client.test.mjs) and the Unity SDK's DraughtAsync (OWDraughtRouteTests), each test naming the one it follows.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"

## A packet: the frame, one section, a null kept (style), and a time that must stay the string it was.
const PACKET := ("{\"world\":{\"id\":\"w1\",\"name\":\"Ostvik\",\"description\":null},\"calendar\":null,\"as_of\":300,"
	+ "\"now\":\"2026-10-31T05:00:00.123456+00:00\",\"mode\":\"voice\",\"reader\":\"owner\","
	+ "\"policy\":{\"components\":[\"self\",\"events\"]},\"style\":null,"
	+ "\"events\":[{\"via\":[\"characters\"],\"her_links\":2,\"grade\":\"whole\",\"dated\":true,"
	+ "\"element\":{\"id\":\"e1\",\"type\":\"event\",\"name\":\"The flood\"}}]}")

## An agent client with its own name and a PIN: a read must leave the PIN and both write headers out.
func _make(fake, key := "ow_w_test", pin := "1234") -> OWClient:
	return OWClient.new({"api_key": key, "api_pin": pin, "base_url": BASE, "transport": fake, "agent": true,
		"client": "atlas"})

static func _header_names(request) -> Array:
	var names: Array = request.headers.keys()
	names.sort()
	return names

static func _refused(t, r: OWClient.Reply, words: String, label: String) -> void:
	t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains(words),
		"%s: refused, '%s' (got %s)" % [label, words, r.error.message if r.error != null else "no error"])
	if r.error != null:
		t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the refusal says so (%s)" % [label, r.error.message])

## OWDraughtRouteTests.Draught_NoPolicy_GetsTheContext_CompactFalseAlone_TheKeyAlone_AndAnswersThePacketAsServed, and
## the TypeScript SDK's "draught sends the seven policy keys" (its bare call, compact=false alone).
func test_no_policy_gets_the_context_compact_false_alone_the_key_alone_and_answers_the_packet_as_served(t) -> void:
	var fake = Fake.new()
	fake.body = PACKET
	var r: OWClient.Reply = await _make(fake).draught("c1")
	t.ok(r.ok, "answered (%s)" % r.error)
	t.eq(fake.calls.size(), 1, "one request")
	var a = fake.last()
	t.eq(a.method, "GET", "")
	t.eq(a.url, BASE + "/character/c1/context?compact=false", "compact=false alone")
	t.eq(a.body, null, "no body")
	t.eq(_header_names(a), ["API-Key"], "a read: no PIN, no write header")
	t.ok(r.value is Dictionary, "the packet, a Dictionary")
	t.eq(r.value, JSON.parse_string(PACKET), "the packet as served")
	if r.value is Dictionary:
		t.eq(r.value.get("now"), "2026-10-31T05:00:00.123456+00:00", "a time stays the string it was")
		t.ok(r.value.has("style") and r.value["style"] == null, "a null is an answer")
		t.ok(not r.value.has("knowledge"), "an absent section stays absent")
	t.done()

## OWDraughtRouteTests.Draught_EveryPolicyKey_IsSentInTheTypeScriptSDKsOrder_UnderKeelsNames, and the TypeScript SDK's
## "draught sends the seven policy keys to /character/{id}/context" and "lens is sent as lens=<id>".
func test_every_policy_key_is_sent_in_the_typescript_sdks_order_under_the_servers_names(t) -> void:
	var fake = Fake.new()
	await _make(fake).draught("c1", {"lens": "l/1", "compact": false, "depth": 0, "budget": 20, "since": "4:0196 x",
		"undated": "exclude", "as_of": -300, "mode": "act", "components": ["self", "events", "messages"]})
	t.eq(fake.last().url, BASE + "/character/c1/context?components=self%2Cevents%2Cmessages&mode=act&as_of=-300"
		+ "&undated=exclude&since=4%3A0196%20x&budget=20&depth=0&compact=false&lens=l%2F1",
		"in the TypeScript SDK's order whatever the policy's, each value escaped, depth 0 and compact false kept")
	await _make(fake).draught("c1", {"components": ["self", "events"], "mode": "act", "as_of": 453, "undated": "exclude",
		"since": "cur", "budget": 5, "depth": 0})
	t.eq(fake.last().url, BASE + "/character/c1/context?components=self%2Cevents&mode=act&as_of=453&undated=exclude"
		+ "&since=cur&budget=5&depth=0&compact=false", "the TypeScript SDK's seven keys, compact false after them")
	await _make(fake).draught("c1", {"lens": "l1", "compact": true})
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=true&lens=l1", "lens after compact")
	await _make(fake).draught("c1", {"components": PackedStringArray(["room", "proposed"])})
	t.eq(fake.last().url, BASE + "/character/c1/context?components=room%2Cproposed&compact=false", "a PackedStringArray too")
	await _make(fake).draught("c1", {"components": [], "mode": "", "since": "", "lens": "", "undated": ""})
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=false", "empty sends nothing, compact false")
	await _make(fake).draught("c1", {"as_of": 300.0, "budget": 7.0, "depth": 1.0})
	t.eq(fake.last().url, BASE + "/character/c1/context?as_of=300&budget=7&depth=1&compact=false",
		"a whole number read from JSON (a float) sent as the integer")
	await _make(fake).draught("c1", {"mode": null, "compact": null})
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=false", "null is left out")
	t.done()

## OWDraughtRouteTests.Draught_Compact_IsSentAsTrueOrFalse_AndLeftOut_FalseIsSent, and the TypeScript SDK's "draught:
## compact is sent as true or false and nothing else; absent, false is sent". Both shapes answer as served.
func test_compact_is_sent_as_true_or_false_and_left_out_false_is_sent(t) -> void:
	var fake = Fake.new()
	fake.body = "{\"world\":{\"id\":\"w\"},\"character\":null}"
	var r: OWClient.Reply = await _make(fake).draught("c1", {"compact": true})
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=true", "")
	t.eq(r.value, {"world": {"id": "w"}, "character": null}, "the compact packet as served")
	await _make(fake).draught("c1", {"compact": false})
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=false", "")
	await _make(fake).draught("c1", {})
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=false", "left out, false is sent")
	await _make(fake).draught("c1", {"components": ["room", "proposed"]})
	t.eq(fake.last().url, BASE + "/character/c1/context?components=room%2Cproposed&compact=false",
		"beside other keys, in its place")
	t.eq(fake.calls.size(), 4, "")
	_refused(t, await _make(fake).draught("c1", {"compact": "yes"}), "compact is a bool", "compact a String")
	_refused(t, await _make(fake).draught("c1", {"compact": 1}), "compact is a bool", "compact an int")
	t.eq(fake.calls.size(), 4, "a refused compact sends nothing")
	t.done()

## OWDraughtRouteTests.Draught_NoCharacter_OrAComponentThatIsEmptyOrHoldsAComma_IsRefused_NothingSent, and the
## TypeScript SDK's options fence (test/options.test.mjs, draught#1; "unknown parameter 'lenses'").
func test_no_character_a_bad_component_or_an_unknown_key_is_refused_nothing_sent(t) -> void:
	var fake = Fake.new()
	var c := _make(fake)
	_refused(t, await c.draught(""), "not one path segment", "no Character")
	_refused(t, await c.draught("c/1"), "not one path segment", "an id that is not one segment")
	for bad in ["", "self,events"]:
		_refused(t, await c.draught("c1", {"components": ["role", bad]}), "each component is one section's name",
			"component %s" % JSON.stringify(bad))
	_refused(t, await c.draught("c1", {"components": "self"}), "components is an Array of Strings", "components a String")
	_refused(t, await c.draught("c1", {"components": ["self", 3]}), "components is an Array of Strings", "a component an int")
	_refused(t, await c.draught("c1", {"lenses": ["l1"]}), "unknown option 'lenses'", "a misspelt lens")
	_refused(t, await c.draught("c1", {"asOf": 1200}), "unknown option 'asOf'", "the TypeScript SDK's own spelling")
	for key in ["as_of", "budget", "depth"]:
		_refused(t, await c.draught("c1", {key: "5"}), "%s is a whole number" % key, "%s a String" % key)
		_refused(t, await c.draught("c1", {key: 2.5}), "%s is a whole number" % key, "%s a fraction" % key)
	for key in ["mode", "undated", "since", "lens"]:
		_refused(t, await c.draught("c1", {key: 1}), "%s is a String" % key, "%s an int" % key)
	t.eq(fake.calls.size(), 0, "nothing sent")
	t.done()

## OWDraughtRouteTests.Draught_ALegacyKeySendsItsPin_AReadKeyNone: a read, so a legacy key sends its PIN on every
## request (v1 parity), a read key none.
func test_a_legacy_key_sends_its_pin_a_read_key_none(t) -> void:
	var fake = Fake.new()
	await _make(fake, "0123456789").draught("c1")
	t.eq(fake.last().url, BASE + "/character/c1/context?compact=false", "the draught's route")
	t.eq(fake.last().headers.get("API-Pin"), "1234", "a legacy key's PIN")
	await _make(fake, "ow_r_test", "").draught("c1")
	t.eq(_header_names(fake.last()), ["API-Key"], "a read key: the key alone")
	t.done()
