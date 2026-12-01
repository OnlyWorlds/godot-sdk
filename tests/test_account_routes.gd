extends RefCounted
## The two account routes a signed-in game sends with its token: its worlds ([method OWClient.list_account_worlds]) and
## its own revoke ([method OWClient.revoke_account_token]), over a fake transport. Ported from the Unity SDK's
## OWAccountRouteTests (ListAccountWorlds, RevokeAccountToken and their refusals), with the worlds-only token's row,
## which carries no keys (keel's list of worlds for such a token).

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://keel.test/api/v2"
const TOKEN := "ow_a_acct"

static func _client(fake, key: Variant = TOKEN, world: Variant = null) -> OWClient:
	var config := {"base_url": BASE, "transport": fake}
	if key != null:
		config["api_key"] = key
	if world != null:
		config["world"] = world
	return OWClient.new(config)

func test_list_account_worlds_sends_get_account_worlds_with_the_bearer_alone(t) -> void:
	var fake = Fake.new()
	fake.body = JSON.stringify({"data": [
		{"id": "w1", "name": "Sikelia", "role": "owner", "public_read": false},
		{"id": "w2", "name": "Gela", "role": "collaborator", "member_role": "guest", "keys": [{"name": "k", "last4": "a1b2"}]},
		"not a row"]})
	var r: OWClient.Reply = await _client(fake, TOKEN, "w9").list_account_worlds()
	t.ok(r.ok, "listed: %s" % [r.error])
	t.eq(fake.calls.size(), 1, "one request")
	if fake.calls.size() == 1:
		var q: OWTransport.Request = fake.calls[0]
		t.eq(q.method, "GET", "method")
		t.eq(q.url, BASE + "/account/worlds", "no world=, even on a client that names one")
		t.eq(q.headers, {"Authorization": "Bearer " + TOKEN}, "the Bearer alone")
	if r.ok:
		t.eq(r.value.size(), 2, "the rows, as served; anything that is no row left out")
		t.eq(r.value[0], {"id": "w1", "name": "Sikelia", "role": "owner", "public_read": false},
			"a worlds-only token's row has no keys, and is read whole")
		t.eq(r.value[1]["member_role"], "guest", "a shared world's row as served")
	t.done()

func test_list_account_worlds_reads_no_rows_as_an_empty_list(t) -> void:
	for body in ["{\"data\":[]}", "{\"data\":null}", "{}"]:
		var fake = Fake.new()
		fake.body = body
		var r: OWClient.Reply = await _client(fake).list_account_worlds()
		t.ok(r.ok, body)
		t.eq(r.value, [], "%s: no rows" % body)
	t.done()

func test_revoke_account_token_sends_delete_with_the_bearer_alone(t) -> void:
	var fake = Fake.new()
	fake.status = 204
	fake.body = ""
	var id := "0196f0a2-0000-7000-8000-0000000000a1"
	var r: OWClient.Reply = await _client(fake).revoke_account_token(id)
	t.ok(r.ok, "revoked: %s" % [r.error])
	t.eq(r.value, null, "no value")
	if fake.calls.size() == 1:
		var q: OWTransport.Request = fake.calls[0]
		t.eq(q.method, "DELETE", "method")
		t.eq(q.url, BASE + "/account/tokens/" + id, "the token's own row")
		t.eq(q.headers, {"Authorization": "Bearer " + TOKEN}, "the Bearer alone")
		t.eq(q.body, null, "no body")
	t.done()

func test_both_are_an_account_tokens_and_refused_on_any_other_key(t) -> void:
	for key in ["ow_r_read", "ow_w_write", "0000000001", null]:
		var fake = Fake.new()
		var c := _client(fake, key, "w1" if key == null else null)
		var listed: OWClient.Reply = await c.list_account_worlds()
		var revoked: OWClient.Reply = await c.revoke_account_token("t1")
		for r: OWClient.Reply in [listed, revoked]:
			t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "%s: refused" % [key])
			if r.error:
				t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the words say so: %s" % [key, r.error.message])
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % [key])
	t.done()

func test_revoke_refuses_an_id_that_is_not_one_path_segment(t) -> void:
	for id in ["", "a/b", ".."]:
		var fake = Fake.new()
		var r: OWClient.Reply = await _client(fake).revoke_account_token(id)
		t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "%s: refused" % JSON.stringify(id))
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % JSON.stringify(id))
	t.done()

func test_a_token_that_ends_halfway_through_a_walk_answers_its_error_and_no_half_list(t) -> void:
	var fake = Fake.new()
	fake.then(200, JSON.stringify({"data": [{"id": "0196f0a2-0000-7000-8000-0000000000c1", "name": "Ada"}],
		"has_more": true, "next_cursor": "c2"}))
	fake.then(401, "{\"error\":{\"code\":\"key_revoked\",\"message\":\"This key has been revoked.\"}}")
	var r: OWClient.Reply = await _client(fake, TOKEN, "w1").list_all("character")
	t.ok(not r.ok, "the walk failed")
	t.eq(r.value, null, "no half list")
	t.ok(r.error != null and r.error.needs_sign_in(), "the game offers the sign-in again")
	t.eq(fake.calls.size(), 2, "two pages asked")
	t.done()
