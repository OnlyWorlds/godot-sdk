extends RefCounted
## OWApiError.link_target through a fake transport (tests/fake_transport.gd): a 400 invalid_link names the element the
## refused link points at in the envelope's target_type and target_id. The TypeScript SDK's test
## (test/v2-client.test.mjs, 4.237.0) ported, with a bulk slot's case and the code at another status beside it.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"
const ID := "b1d0c0de-0000-4000-8000-000000000001"

static func _envelope(code: String, target_type: Variant = null, target_id: Variant = null) -> Dictionary:
	var inner := {"type": "invalid_request", "code": code, "message": "m", "param": "friends",
		"doc_url": "https://example.test/e"}
	if target_type != null:
		inner["target_type"] = target_type
	if target_id != null:
		inner["target_id"] = target_id
	return {"error": inner}

static func _client(fake) -> OWClient:
	return OWClient.new({"api_key": "ow_w_test", "api_pin": "0000", "base_url": BASE, "transport": fake})

## The error a create of a Character answers when the server says [param answer_status] with [param body].
func _create_refused(answer_status: int, body: Dictionary) -> OWApiError:
	var fake = Fake.new()
	fake.then(answer_status, JSON.stringify(body, "", false))
	var r: OWClient.Reply = await _client(fake).create("character", {"name": "K"})
	return r.error

func test_link_target_names_the_element_a_400_invalid_link_refused_and_nothing_else(t) -> void:
	var e: OWApiError = await _create_refused(400, _envelope("invalid_link", "location", ID))
	var target := e.link_target()
	t.ok(target != null, "a 400 invalid_link with both keys")
	if target != null:
		t.eq(target.to_dict(), {"type": "location", "id": ID}, "its type and id")
	# one of the two missing: none
	t.eq((await _create_refused(400, _envelope("invalid_link", "location"))).link_target(), null, "target_id missing")
	t.eq((await _create_refused(400, _envelope("invalid_link", null, ID))).link_target(), null, "target_type missing")
	# another code carrying the keys: none
	t.eq((await _create_refused(400, _envelope("invalid_request", "location", "x"))).link_target(), null, "another code")
	# the code at another status, or a key that is not a String: none
	t.eq((await _create_refused(422, _envelope("invalid_link", "location", "x"))).link_target(), null, "another status")
	t.eq((await _create_refused(400, _envelope("invalid_link", "location", 7))).link_target(), null, "an id that is no String")
	# the client's own refusal, which sends nothing
	t.eq(OWApiError.of(OWApiError.REFUSED, "no").link_target(), null, "the client's own refusal")
	t.done()

func test_link_target_is_on_a_bulk_slots_error(t) -> void:
	var fake = Fake.new()
	fake.then(200, JSON.stringify({"errors": true, "items": [{"status": 201, "id": "a"},
		{"status": 400, "error": _envelope("invalid_link", "character", "c1")["error"]}]}, "", false))
	var r: OWClient.Reply = await _client(fake).bulk([{"type": "character", "element": {"name": "A"}},
		{"type": "character", "element": {"name": "B", "friends": ["c1"]}}])
	t.ok(r.ok, "the bulk answered: %s" % [r.error])
	if r.ok:
		var result: OWClient.BulkResult = r.value
		t.eq(result.items[0].error, null, "the created slot has no error")
		var slot: OWClient.BulkSlot = result.items[1]
		t.eq(slot.error.code, "invalid_link", "its code")
		var target := slot.error.link_target()
		t.ok(target != null, "the failed slot names its target")
		if target != null:
			t.eq(target.to_dict(), {"type": "character", "id": "c1"}, "its type and id")
	t.done()
