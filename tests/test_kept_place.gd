extends RefCounted
## The kept place through a fake transport (tests/fake_transport.gd): no test touches the network. A walk from it
## (OWClient.changes with since OWClient.KEPT_PLACE) and its page's kept, and OWClient.keep_my_place's request, answer
## and refusals. The vector is the TypeScript SDK's 4.251.0 (80a4a78: keepMyPlace in v2-client.test.mjs, and its
## refused row in world-reads.test.mjs), as the Unity SDK ports it (fea3dee, OWClientRouteTests).

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"
const MOVE := "{\"moved\":false,\"why\":\"nothing_past_kept\",\"kept_cursor\":\"k1\"}"

func _make(fake, key: Variant = "ow_w_test", pin: Variant = "1234", more := {}) -> OWClient:
	var config := {"api_key": key, "api_pin": pin, "base_url": BASE, "transport": fake}
	config.merge(more, true)
	return OWClient.new(config)

## POST /me/kept with {cursor} and the PIN, no query, the answer as served; keel's document declares no header there, so
## neither X-OW-Agent nor X-OW-Client goes, an agent's client included. Kills: the wrong verb, path or body key, a query
## added, the PIN left off, a write header sent, or an answer misread.
func test_keep_my_place_sends_post_me_kept_the_cursor_with_the_pin_and_answers_the_move_as_served(t) -> void:
	var fake = Fake.new()
	fake.body = MOVE
	var r: OWClient.Reply = await _make(fake).keep_my_place("t.abc")
	t.ok(r.ok, "answered (%s)" % r.error)
	var move: OWClient.KeptMove = r.value
	t.eq(move.moved, false, "moved: false is an answer")
	t.eq(move.why, "nothing_past_kept", "")
	t.eq(move.kept_cursor, "k1", "")
	t.eq(fake.calls.size(), 1, "one request")
	var q = fake.last()
	t.eq(q.method, "POST", "")
	t.eq(q.url, BASE + "/me/kept", "the path, no query")
	t.eq(q.body, "{\"cursor\":\"t.abc\"}", "the body")
	var names: Array = q.headers.keys()
	names.sort()
	t.eq(names, ["API-Key", "API-Pin", "Content-Type"], "the key, its PIN and the body's type, nothing else")
	t.eq(q.headers.get("API-Key"), "ow_w_test", "")
	t.eq(q.headers.get("API-Pin"), "1234", "")

	fake.body = "{\"moved\":true,\"why\":null,\"kept_cursor\":null}"
	var moved: OWClient.KeptMove = (await _make(fake).keep_my_place("t.def")).value
	t.eq(moved.moved, true, "")
	t.eq(moved.why, null, "")
	t.eq(moved.kept_cursor, null, "")

	var agent := _make(fake, "ow_w_seat", "ow_s_x", {"agent": true, "client": "my-game"})
	await agent.keep_my_place("t.abc")
	t.ok(not fake.last().headers.has("X-OW-Agent") and not fake.last().headers.has("X-OW-Client"),
		"an agent's client sends neither")
	t.done()

## The same vector's refusals: an empty cursor, an account token (with world or without: it keeps no place) and a
## keyless client, each before anything is sent. Kills: the cursor's check dropped, or the route opened to an account
## token.
func test_keep_my_place_with_no_cursor_on_an_account_token_or_no_key_is_refused_nothing_sent(t) -> void:
	var fake = Fake.new()
	fake.body = MOVE
	var r: OWClient.Reply = await _make(fake).keep_my_place("")
	t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains("cursor of the last page of a walk"),
		"an empty cursor refused (%s)" % r.error)
	for c in [[_make(fake, "ow_a_test", null), "needs a world key"], [_make(fake, "ow_a_test", null, {"world": "w1"}), "needs a world key"],
			[_make(fake, null, null, {"world": "w1"}), "needs a key"]]:
		var refused: OWClient.Reply = await c[0].keep_my_place("t.abc")
		t.ok(refused.error != null and refused.error.kind == OWApiError.REFUSED and refused.error.message.contains(c[1]),
			"%s, world '%s': refused, '%s' (got %s)" % [c[0].key_kind, c[0].world, c[1], refused.error])
		if refused.error != null:
			t.ok(refused.error.message.ends_with("Nothing was sent."), "the refusal says so")
	t.eq(fake.calls.size(), 0, "a refused call sends nothing")
	t.done()

## A walk: changes with since OWClient.KEPT_PLACE sends since=kept, and the page's kept is read into
## ChangesPage.kept; a page without it (any other read) leaves kept null. Kills: the constant spelled otherwise, the key
## unread or misnamed.
func test_changes_from_the_kept_place_sends_since_kept_and_reads_the_pages_kept(t) -> void:
	t.eq(OWClient.KEPT_PLACE, "kept", "")
	var fake = Fake.new()
	fake.body = ("{\"changes\":[],\"cursor\":\"t.1\",\"has_more\":false,\"head\":7,\"epoch\":null,"
		+ "\"kept\":{\"from\":\"newest\",\"why\":\"nothing_kept\",\"token\":true}}")
	var r: OWClient.Reply = await _make(fake).changes({"since": OWClient.KEPT_PLACE})
	t.ok(r.ok, "answered (%s)" % r.error)
	t.eq(fake.last().method, "GET", "")
	t.ok(fake.last().url.get_slice("?", 1).split("&").has("since=kept"), "since=kept: %s" % fake.last().url)
	var page: OWClient.ChangesPage = r.value
	t.ok(page.kept != null, "a walk's page carries kept")
	if page.kept != null:
		t.eq(page.kept.from, "newest", "")
		t.eq(page.kept.why, "nothing_kept", "")
		t.eq(page.kept.token, true, "")
	t.eq(page.cursor, "t.1", "")

	fake.body = "{\"changes\":[],\"cursor\":\"t.2\",\"has_more\":false,\"head\":7,\"epoch\":null,\"kept\":{\"from\":\"kept\",\"why\":null,\"token\":false}}"
	var after: OWClient.ChangesPage = (await _make(fake).changes({"since": "t.1"})).value
	t.eq([after.kept.from, after.kept.why, after.kept.token], ["kept", null, false], "a later page of the walk")

	fake.body = "{\"changes\":[],\"cursor\":\"5\",\"has_more\":false,\"head\":7,\"epoch\":null}"
	t.eq((await _make(fake).changes({"since": "4"})).value.kept, null, "any other read: no kept")
	t.done()
