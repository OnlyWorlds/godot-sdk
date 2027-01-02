extends RefCounted
## OWClient.patch_world, the world's own settings (PATCH /world/), over a fake transport. Ported from the TypeScript
## SDK's patchWorld tests (test/v2-client.test.mjs, test/api-pin.test.mjs, test/world-reads.test.mjs,
## test/proposals.test.mjs) and the Unity SDK's PatchWorldAsync tests (Tests/Editor/OWClientTests.cs,
## OWWorldReadTests.cs): the keys a read body carries that PATCH refuses are left out, extension keys and null pass, the
## PIN goes and the element-write headers do not, the server's owner_only is read, and what an account token, a keyless
## client or a body JSON cannot carry is refused with nothing sent.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"

const ORIGIN := {
	"source": {"server": "https://www.onlyworlds.com", "world": "0f1e2d3c-4b5a-4968-8776-655443322110", "at": "2026-10-23T05:00:00Z"},
	"producer": {"tool": "atlas", "version": "1.82.0", "input": "folder"},
}
const X_NAMES := {"version": 1, "types": {"character": {"one": "Soul", "many": "Souls"}}}

## A GET /world body as the server serves it: every World key, the origin and an extension key.
static func _world_body() -> Dictionary:
	return {
		"id": "w", "name": "V", "description": "", "image_url": "", "time_format_names": [], "time_format_equivalents": [],
		"time_basic_unit": "Year", "time_range_min": null, "time_range_max": null, "time_range_current": null,
		"length_unit": "", "mass_unit": "", "distance_unit": "", "public_read": false, "agent_narrator_rule": false,
		"agent_writes_proposed": false, "owner_character": null, "slug": null,
		"public_page": {"on": false, "palette": null, "hero": "", "sections": [], "pin": null, "index": false},
		"origin": ORIGIN.duplicate(true), "x_names": X_NAMES.duplicate(true), "created_at": "2026-10-01T00:00:00Z",
		"updated_at": "2026-10-23T05:20:00Z",
	}

static func _make(fake, key: Variant = "ow_w_test", pin: Variant = "1234", more := {}) -> OWClient:
	var config := {"base_url": BASE, "transport": fake}
	if key != null:
		config["api_key"] = key
	if pin != null:
		config["api_pin"] = pin
	config.merge(more, true)
	return OWClient.new(config)

static func _sent(fake) -> Variant:
	return JSON.parse_string(fake.last().body) if fake.calls.size() > 0 and fake.last().body is String else null

# npm v2-client.test.mjs:1507 (a getWorld() body sent back); Unity OWClientTests.cs:2390.
func test_a_get_world_body_sent_back_sends_no_origin_and_no_id_and_keeps_x_names(t) -> void:
	var fake = Fake.new()
	fake.body = JSON.stringify(_world_body())
	var r: OWClient.Reply = await _make(fake).patch_world(_world_body())
	t.ok(r.ok, "answered: %s" % [r.error])
	t.eq(fake.calls.size(), 1, "one request")
	if fake.calls.size() != 1:
		t.done()
		return
	t.eq(fake.last().method, "PATCH", "method")
	t.eq(fake.last().url, BASE + "/world/", "the world's own route, no world=")
	var sent: Dictionary = _sent(fake)
	t.ok(not sent.has("origin"), "origin is served, never taken: written as source and producer")
	t.ok(not sent.has("id"), "id is read-only: the server answers it as an unknown key")
	t.eq(sent.get("x_names"), JSON.parse_string(JSON.stringify(X_NAMES)), "the extension key as given (its numbers read back as floats)")
	var keys := sent.keys()
	keys.sort()
	t.eq(keys, ["description", "distance_unit", "image_url", "length_unit", "mass_unit", "name", "owner_character",
		"time_basic_unit", "time_format_equivalents", "time_format_names", "time_range_current", "time_range_max",
		"time_range_min", "x_names"], "only what PATCH takes")
	t.done()

# npm world-reads.test.mjs:197 and v2-client.test.mjs:1519 (counts and, since 4.299.0, came_in, from a keyless read).
func test_the_counts_and_came_in_a_keyless_read_carries_are_never_sent_back(t) -> void:
	var fake = Fake.new()
	var body := _world_body()
	body["counts"] = {"total": 1, "types": {"character": 1}}
	body["came_in"] = {"seat": 1, "before": 0}
	await _make(fake).patch_world(body)
	var sent = _sent(fake)
	t.ok(sent is Dictionary and not sent.has("came_in"), "came_in left out: what a public read says of the world (%s)" % [sent])
	t.ok(sent is Dictionary and not sent.has("counts"), "counts left out: PATCH answers it as an unknown key (%s)" % [sent])
	t.done()

# npm v2-client.test.mjs:1525; Unity OWClientTests.cs:2408 (null clears source or producer, and removes an extension key).
func test_source_producer_and_every_extension_prefix_go_as_given_null_included(t) -> void:
	var fake = Fake.new()
	await _make(fake).patch_world({"source": ORIGIN["source"], "producer": null, "x_names": null, "atlas_view": {"zoom": 2},
		"shadow_note": "kept", "x_tool_setting": [1, "a"]})
	t.eq(fake.last().body if fake.calls.size() == 1 else null,
		"{\"source\":{\"server\":\"https://www.onlyworlds.com\",\"world\":\"0f1e2d3c-4b5a-4968-8776-655443322110\",\"at\":\"2026-10-23T05:00:00Z\"},"
		+ "\"producer\":null,\"x_names\":null,\"atlas_view\":{\"zoom\":2},\"shadow_note\":\"kept\",\"x_tool_setting\":[1,\"a\"]}",
		"every key, its value and its place")
	t.done()

# Unity OWClientTests.cs:2424 (the Python package's two vectors in one body); npm v2-client.test.mjs:1465 and
# proposals.test.mjs:420 (slug, public_page, public_read, agent_narrator_rule, agent_writes_proposed).
func test_the_read_only_keys_the_server_refuses_are_left_out_and_the_extension_keys_kept(t) -> void:
	var fake = Fake.new()
	await _make(fake).patch_world({"id": "w", "name": "W", "public_read": true, "slug": "bells", "public_page": {"on": true},
		"agent_narrator_rule": false, "agent_writes_proposed": false, "owner_character": null,
		"origin": {"source": null, "producer": null}, "x_names": X_NAMES, "x_gone": null, "atlas_calendar": {"months": 12},
		"shadow_note": "n", "updated_at": "2026-10-22T00:00:00Z"})
	t.eq(fake.last().body if fake.calls.size() == 1 else null,
		"{\"name\":\"W\",\"owner_character\":null,\"x_names\":{\"version\":1,\"types\":{\"character\":{\"one\":\"Soul\",\"many\":\"Souls\"}}},"
		+ "\"x_gone\":null,\"atlas_calendar\":{\"months\":12},\"shadow_note\":\"n\"}", "")
	t.done()

# npm v2-client.test.mjs:1442; Unity OWClientTests.cs:2445.
func test_the_units_are_carried_the_server_managed_keys_stripped_and_the_world_answered_as_served(t) -> void:
	var fake = Fake.new()
	fake.body = "{\"id\":\"w\",\"name\":\"W\",\"length_unit\":\"cm\",\"mass_unit\":\"kg\",\"distance_unit\":\"km\"}"
	var r: OWClient.Reply = await _make(fake).patch_world({"length_unit": "cm", "mass_unit": "kg", "distance_unit": "km",
		"world": "x", "change_seq": 3, "type": "world", "created_at": "t", "known_of": false})
	t.eq(fake.last().body if fake.calls.size() == 1 else null,
		"{\"length_unit\":\"cm\",\"mass_unit\":\"kg\",\"distance_unit\":\"km\"}", "")
	t.eq(r.value, {"id": "w", "name": "W", "length_unit": "cm", "mass_unit": "kg", "distance_unit": "km"},
		"the world as the server answers it")
	t.done()

# Unity OWClientTests.cs:2457.
func test_the_callers_body_is_left_alone(t) -> void:
	var fake = Fake.new()
	var body := _world_body()
	body["x_tool"] = {"deep": {"list": [1, 2]}}
	var before := body.duplicate(true)
	await _make(fake).patch_world(body)
	t.eq(fake.calls.size(), 1, "sent")
	t.eq(body, before, "the caller's body keeps its origin, its id and its nested values")
	t.done()

# Unity OWClientTests.cs:2470; npm api-pin.test.mjs:64 (the PIN on a write) and account-worlds' header vector.
func test_the_pin_goes_and_no_agent_or_client_header_even_for_an_agent(t) -> void:
	var fake = Fake.new()
	await _make(fake, "ow_w_test", "1234", {"agent": true, "client": "my-game"}).patch_world({"name": "W"})
	if fake.calls.size() == 1:
		t.eq(fake.last().headers, {"API-Key": "ow_w_test", "API-Pin": "1234", "Content-Type": "application/json"},
			"the key, its PIN and the media type alone: the server reads X-OW-Agent and X-OW-Client on element writes only")
	else:
		t.fail("one request, got %d" % fake.calls.size())
	t.done()

# The rule as the server holds it (keel core/world_api.py patch_world): a co-builder sends every writable field but
# owner_character, plus source, producer and extension keys; the client sends what it is given and the server answers.
func test_a_member_key_sends_what_it_is_given_and_the_server_rules(t) -> void:
	var fake = Fake.new()
	await _make(fake, "ow_w_cobuilder").patch_world({"time_range_current": 1203, "name": "Gela", "x_sim": {"tick": 7}})
	t.eq(fake.last().body if fake.calls.size() == 1 else null,
		"{\"time_range_current\":1203,\"name\":\"Gela\",\"x_sim\":{\"tick\":7}}", "the now, a name and the game's own key, sent")
	t.done()

# npm v2-client.test.mjs:1073; Unity OWClientTests.cs:2485.
func test_a_members_key_refused_is_owner_only_not_not_author(t) -> void:
	var fake = Fake.new()
	fake.status = 403
	fake.body = "{\"error\":{\"type\":\"permission_error\",\"code\":\"owner_only\",\"message\":\"Only the world's owner can change the world's own settings.\"}}"
	var r: OWClient.Reply = await _make(fake).patch_world({"owner_character": "c1"})
	t.ok(r.error != null and r.error.is_owner_only(), "owner_only (%s)" % [r.error])
	if r.error != null:
		t.ok(not r.error.is_not_author(), "not not_author")
		t.ok(not r.error.is_auth_error(), "not an auth error")
		t.eq(r.error.status, 403, "")
	t.done()

# npm world-reads.test.mjs:285 (patchWorld 'refused' on an account token and on no key); Unity OWWorldReadTests.cs:288.
func test_an_account_token_and_a_keyless_client_are_refused_and_nothing_is_sent(t) -> void:
	for config in [["ow_a_acct", null, "w1"], ["ow_a_acct", "1234", ""], [null, null, "w1"]]:
		var fake = Fake.new()
		var more := {"world": config[2]} if config[2] != "" else {}
		var r: OWClient.Reply = await _make(fake, config[0], config[1], more).patch_world({"name": "W"})
		t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "%s: refused" % [config])
		if r.error:
			t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the words say so (%s)" % [config, r.error.message])
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % [config])
	t.done()

# npm v2-client.test.mjs:338-381; Unity OWClientTests.cs:2149 (a cycle), :2231 (an infinity), :2261-2270 (the depth).
func test_a_body_json_cannot_carry_is_refused_and_nothing_is_sent(t) -> void:
	var cyclic := {}
	cyclic["self"] = cyclic
	var nest := func(n: int) -> Variant:
		var v: Variant = 0
		for i in n - 1:
			v = [v]
		return v
	var cases := [
		[{"x_tool": {"scale": [1, 2, INF]}}, "Infinity at x_tool.scale[2]"],
		[{"x_score": NAN}, "NaN at x_score"],
		[{"x_tool": cyclic}, "holds itself"],
		[{"x_tool": nest.call(257)}, "nested more than 256 deep"],
		[{"x_score": NAN, "x_tool": nest.call(257)}, "nested more than 256 deep"],
	]
	for c in cases:
		var fake = Fake.new()
		var r: OWClient.Reply = await _make(fake).patch_world(c[0])
		t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains(c[1]),
			"%s: refused (%s)" % [c[1], r.error])
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % c[1])
	cyclic.erase("self")
	var fake = Fake.new()
	var r: OWClient.Reply = await _make(fake).patch_world({"x_tool": nest.call(256)})
	t.ok(r.ok, "256 deep, counting the body itself, is sent (%s)" % [r.error])
	t.eq(fake.calls.size(), 1, "sent")
	t.done()
