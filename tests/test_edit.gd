extends RefCounted
## OWEdit, the edit session: begin on an element read, change it, and a patch sends only what changed (a cleared field
## as an explicit null, the server's own keys never, the read's left_out_seal riding along), then the session starts
## again from what was sent. Through a fake transport (tests/fake_transport.gd): no test touches the network. The rules
## are the Unity SDK's OWEdit, held as its OWEditTests hold them (each test names the one it follows); the tests after
## those hold what Godot's shape adds: a number read as a float, the served Dictionary beside the typed model, values
## compared deep.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"
const ID := "11111111-2222-4333-8444-555555555555"
const SEAL := "AAECAwQFBgcICQoLDA0ODw"
const CHARACTER := ('{"id":"11111111-2222-4333-8444-555555555555","name":"Ana","type":"character","world":"w-1",'
	+ '"change_seq":42,"supertype":"Cartographer","height":180,"weight":null,"charisma":null,"x_atlas_pinned":true}')

func _make(fake) -> OWClient:
	return OWClient.new({"api_key": "ow_w_test", "api_pin": "0000", "base_url": BASE, "transport": fake})

## The character as the server serves it, read as JSON reads it (every number a float).
static func _served() -> Dictionary:
	return JSON.parse_string(CHARACTER)

static func _load() -> OWCharacter:
	return OWTypes.make("character", _served()) as OWCharacter

static func _body(request) -> Variant:
	return JSON.parse_string(request.body) if request.body is String else null

static func _sorted(names: PackedStringArray) -> Array:
	var out := Array(names)
	out.sort()
	return out

## A transport whose one answer waits until the test calls [method release]: a patch in flight.
class Held extends OWTransport:
	signal released
	var calls: Array = []
	var body := "{}"
	func send(request: OWTransport.Request) -> OWTransport.Response:
		calls.append(request)
		await released
		var r := OWTransport.Response.new()
		r.status = 200
		r.body = body
		return r
	func release() -> void:
		released.emit()

static func _go(box: Dictionary, work: Callable) -> void:
	box["value"] = await work.call()
	box["done"] = true

static func _until(t, box: Dictionary, ms := 5000) -> void:
	var until := Time.get_ticks_msec() + ms
	while not box.get("done", false) and Time.get_ticks_msec() < until:
		await t.tree.process_frame

static func _refused(t, r: OWClient.Reply, fake, words: String, label: String) -> void:
	t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains(words),
		"%s: refused, '%s' (got %s)" % [label, words, r.error.message if r.error != null else "no error"])
	if r.error != null:
		t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the refusal says so (%s)" % [label, r.error.message])
	t.eq(fake.calls.size(), 0, "%s: nothing sent" % label)

# -- The core promise (the Unity SDK's OWEditTests) ------------------------------------------------------------------

## OWEditTests.UntouchedElement_ProducesAnEmptyPatch.
func test_an_untouched_element_gives_an_empty_patch(t) -> void:
	var edit := OWEdit.begin(_load())
	t.eq(edit.error, "", "a whole element begins")
	t.ok(not edit.has_changes(), "nothing changed")
	t.eq(edit.build_patch().size(), 0,
		"nothing changed, so nothing may be sent: a patch that changes nothing still moves updated_at")
	t.eq(OWEdit.begin(_served()).build_patch().size(), 0, "the served Dictionary, untouched, the same")
	t.done()

## OWEditTests.OnlyChangedFields_AreSent.
func test_only_the_changed_fields_are_sent(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "Ana the Cartographer"
	var patch := edit.build_patch()
	t.eq(patch.keys(), ["name"], "one field changed, so exactly one field is sent")
	t.eq(patch.get("name"), "Ana the Cartographer", "its new value")
	t.ok(not patch.has("height"),
		"an unchanged field never rides along: a patch replaces what it sends, so a stale local value would overwrite the server's")
	t.done()

## OWEditTests.ClearingAField_SendsExplicitNull_NotOmission.
func test_clearing_a_field_sends_an_explicit_null(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.height = null
	var patch := edit.build_patch()
	t.ok(patch.has("height"), "clearing a field is a change")
	t.eq(patch.get("height", "absent"), null, "sent as an explicit null: left out, the clear would be lost")
	t.done()

## OWEditTests.SettingAFieldToZero_IsDistinctFromClearingIt.
func test_setting_a_field_to_zero_is_not_clearing_it(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.height = 0
	t.eq(edit.build_patch().get("height", "absent"), 0, "a deliberate 0 and an unset field are different claims")
	t.done()

## OWEditTests.SettingAnAlreadyNullFieldToNull_IsNotAChange.
func test_setting_a_null_field_to_null_is_no_change(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.weight = null
	t.ok(not edit.has_changes(), "assigning the value a field already had is not an edit")
	t.done()

## OWEditTests.AScalarStringMovingBetweenNullAndEmpty_IsNotAChange (schema-dist's string-empty-is-unset). Godot's text
## views read an absent key as unset too, and setting one writes "", so absent counts as the same state here.
func test_a_text_field_between_null_empty_and_absent_is_no_change(t) -> void:
	var ana := OWTypes.make("character", JSON.parse_string(
		'{"id":"11111111-2222-4333-8444-555555555555","name":"Ana","description":null,"subtype":""}')) as OWCharacter
	var edit := OWEdit.begin(ana)
	ana.description = ""
	ana.set_value("subtype", null)
	ana.background = ana.background   # absent, read as "", written back as ""
	t.ok(not edit.has_changes(), "null, \"\" and absent are one state for a text field (got %s)" % [edit.build_patch()])
	t.done()

## OWEditTests.ClearingAScalarString_ReachesTheWireAsEmpty.
func test_clearing_a_text_field_reaches_the_wire_as_empty(t) -> void:
	var fake = Fake.new()
	fake.body = CHARACTER
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.set_value("supertype", null)   # "Cartographer", cleared
	await edit.commit(_make(fake), "character")
	t.eq(fake.calls.size(), 1, "a cleared text field is a change")
	if fake.calls.size() == 1:
		t.eq(_body(fake.last()).get("supertype", "absent"), "", "on the wire it is \"\": the server has no null to store")
	t.done()

## OWEditTests.ServerOwnedFields_AreNeverInThePatch, stronger: each read-only key is moved as well, so the diff alone
## would send it.
func test_the_servers_own_keys_are_never_in_the_patch(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "changed"
	for f: String in OWClient.READ_ONLY_FIELDS:
		ana.to_dict()[f] = "moved"
	var patch := edit.build_patch()
	for f: String in OWClient.READ_ONLY_FIELDS:
		t.ok(not patch.has(f), "%s is the server's and is never written" % f)
	t.eq(patch.keys(), ["name"], "the edit alone")
	t.done()

## OWEditTests.ExtensionFields_AreNotResent_WhenUnchanged.
func test_an_untouched_extension_field_is_not_resent(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "changed"
	t.ok(not edit.build_patch().has("x_atlas_pinned"),
		"an untouched extension field survives on the server by not being mentioned")
	t.done()

## OWEditTests.TheReadsSeal_RidesAPatchThatSendsAnything_AndNothingElse: the API document's left_out_seal, "send it back
## in the PATCH, PUT or /bulk item that sends those values". It never changes between the read and the edit, so a diff
## alone would leave it out, and a link hidden at the read and shown since would be lost.
func test_the_reads_seal_rides_a_patch_that_sends_anything_and_nothing_else(t) -> void:
	var sealed := _served()
	sealed["left_out_seal"] = SEAL
	var ana := OWTypes.make("character", sealed) as OWCharacter
	var edit := OWEdit.begin(ana)
	t.eq(edit.build_patch().size(), 0, "nothing changed: nothing is sent, the seal neither")
	ana.name = "changed"
	var patch := edit.build_patch()
	t.eq(patch.get("left_out_seal"), SEAL, "the read's seal rides the patch")
	t.eq(patch.get("name"), "changed", "with the edit")
	t.ok(not patch.has("x_atlas_pinned"), "the seal is the one unchanged key that goes back")
	t.eq(_sorted(edit.changed_fields()), ["name"], "the seal rides along but is not an edit")
	var plain := _load()
	var plain_edit := OWEdit.begin(plain)
	plain.name = "changed"
	t.ok(not plain_edit.build_patch().has("left_out_seal"), "a copy served with no seal sends none")
	t.done()

## The seal reaches the wire through commit, not only the built patch.
func test_commit_sends_the_reads_seal(t) -> void:
	var fake = Fake.new()
	fake.body = CHARACTER
	var sealed := _served()
	sealed["left_out_seal"] = SEAL
	var edit := OWEdit.begin(sealed)
	sealed["name"] = "changed"
	await edit.commit(_make(fake), "character")
	t.eq(fake.calls.size(), 1, "one patch")
	if fake.calls.size() == 1:
		t.eq(_body(fake.last()), {"name": "changed", "left_out_seal": SEAL}, "the edit and the read's seal")
	t.done()

## OWEditTests.ChangedFields_AreNameable.
func test_the_changed_fields_are_nameable(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "a"
	ana.height = 190
	t.eq(_sorted(edit.changed_fields()), ["height", "name"], "the names of what a commit would send")
	t.done()

# -- Commit ----------------------------------------------------------------------------------------------------------

## OWEditTests.Commit_SendsAPatchWithOnlyTheChangedFields.
func test_commit_sends_a_patch_of_only_the_changed_fields(t) -> void:
	var fake = Fake.new()
	fake.body = CHARACTER
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "Renamed"
	var r: OWClient.Reply = await edit.commit(_make(fake), "character")
	t.ok(r.ok, "the answer (%s)" % [r.error.message if r.error != null else ""])
	t.eq(fake.calls.size(), 1, "one request")
	if fake.calls.size() == 1:
		t.eq([fake.last().method, fake.last().url], ["PATCH", BASE + "/character/%s/" % ID], "a patch of the element")
		t.eq(_body(fake.last()), {"name": "Renamed"}, "the changed field and nothing else")
	t.ok(r.value is OWCharacter, "the server's answer, in its type's model")
	t.done()

## OWEditTests.Commit_WithNothingChanged_SendsNothingAtAll.
func test_commit_with_nothing_changed_sends_nothing(t) -> void:
	var fake = Fake.new()
	var ana := _load()
	var r: OWClient.Reply = await OWEdit.begin(ana).commit(_make(fake), "character")
	t.eq(fake.calls.size(), 0, "the request never sent is the one that cannot make a false edit")
	t.ok(r.ok and is_same(r.value, ana), "answers the element as it is")
	t.done()

## OWEditTests.Commit_RebaselinesSoASecondCommitIsClean.
func test_commit_starts_the_session_again(t) -> void:
	var fake = Fake.new()
	fake.body = CHARACTER
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "First"
	await edit.commit(_make(fake), "character")
	t.ok(not edit.has_changes(), "after a commit, the session starts from what was sent")
	ana.name = "Second"
	t.ok(edit.has_changes(), "a later edit is seen")
	t.eq(_sorted(edit.changed_fields()), ["name"], "and only it")
	t.done()

## OWEditTests.Commit_KeepsAChangeMadeWhileThePatchIsInFlight. A game can change the element while its patch is in flight
## (a frame later, another system): the session starts again from the element as it was sent, never as it is when the
## answer comes, so that change is still to send. The read's seal rode the patch and is kept as it was read.
func test_a_change_made_while_the_patch_is_in_flight_stays_pending(t) -> void:
	var held := Held.new()
	held.body = CHARACTER
	var sealed := _served()
	sealed["left_out_seal"] = SEAL
	var ana := OWTypes.make("character", sealed) as OWCharacter
	var edit := OWEdit.begin(ana)
	ana.name = "First"
	var box := {}
	_go(box, func(): return await edit.commit(_make(held), "character"))
	var until := Time.get_ticks_msec() + 5000
	while held.calls.is_empty() and Time.get_ticks_msec() < until:
		await t.tree.process_frame
	t.eq(held.calls.size(), 1, "the patch is in flight")
	t.ok(not box.get("done", false), "not answered yet")
	t.eq(_sorted(edit.changed_fields()), ["name"], "pending until the patch lands")
	ana.height = 190
	held.release()
	await _until(t, box)
	var r: OWClient.Reply = box.get("value")
	t.ok(r != null and r.ok, "the patch landed")
	if held.calls.size() == 1:
		t.eq(_body(held.calls[0]), {"name": "First", "left_out_seal": SEAL}, "what was sent: the name and the seal")
	t.eq(_sorted(edit.changed_fields()), ["height"], "the name landed; the height, set while it was in flight, is still to send")
	t.eq(edit.build_patch().get("left_out_seal"), SEAL, "and the read's seal rides that next patch, as it was read")
	t.done()

## OWEditTests.Commit_WithoutAnId_Refuses.
func test_commit_without_an_id_is_refused(t) -> void:
	var fake = Fake.new()
	var orphan := OWTypes.make("character", {"name": "No id"}) as OWCharacter
	var edit := OWEdit.begin(orphan)
	orphan.name = "still no id"
	_refused(t, await edit.commit(_make(fake), "character"), fake, "no id", "no id")
	t.done()

## OWEditTests.Rebase_DiscardsPendingChanges.
func test_rebase_discards_pending_changes(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "changed"
	edit.rebase()
	t.ok(not edit.has_changes(), "the element as it is now is the new start")
	t.done()

## OWKnownOfTests.OWEdit_RefusesAStub_AtBegin: no patch is made from a known-of stub (folder format section 4.4, rule
## 3), even one that would send only what changed: its empty fields are not the element's.
func test_a_known_of_stub_is_refused_at_begin(t) -> void:
	var fake = Fake.new()
	var stub := OWTypes.make("character", {"id": "c1", "name": "Ana", "known_of": true}) as OWCharacter
	var edit := OWEdit.begin(stub)
	t.ok(edit.error.contains("known-of stub"), "refused at begin (got '%s')" % edit.error)
	stub.name = "changed"
	t.eq(edit.build_patch().size(), 0, "a refused session builds nothing")
	t.ok(not edit.has_changes(), "and has nothing to send")
	_refused(t, await edit.commit(_make(fake), "character"), fake, "known-of stub", "commit")
	t.eq(OWEdit.begin({"id": "c1", "known_of": true}).error.contains("known-of stub"), true, "a stub Dictionary the same")
	t.eq(OWEdit.begin(_load()).error, "", "a whole copy begins")
	t.done()

# -- Godot's shape -----------------------------------------------------------------------------------------------------

## JSON numbers arrive as floats: 180 read is 180.0, and an int set back is the same number, at any depth.
func test_a_number_read_as_a_float_is_the_same_number_set_as_an_int(t) -> void:
	var served := _served()
	served["x_tool"] = {"b": 2.0, "list": [1.0, 2.5]}
	var ana := OWTypes.make("character", served) as OWCharacter
	var edit := OWEdit.begin(ana)
	ana.height = 180
	ana.set_value("x_tool", {"b": 2, "list": [1, 2.5]})
	t.ok(not edit.has_changes(), "3 against 3.0 is no change (got %s)" % [edit.build_patch()])
	ana.set_value("x_tool", {"b": 2.5, "list": [1, 2.5]})
	t.eq(edit.build_patch().keys(), ["x_tool"], "another number is")
	ana.set_value("x_atlas_pinned", 1)
	t.ok(edit.build_patch().has("x_atlas_pinned"), "a bool is no number: true against 1 is a change")
	t.done()

## The served Dictionary and its typed model are edited alike: the session diffs the data either holds.
func test_a_dictionary_and_a_model_give_the_same_patch(t) -> void:
	var served := _served()
	var ana := _load()
	var by_dict := OWEdit.begin(served)
	var by_model := OWEdit.begin(ana)
	served["name"] = "Bo"
	served["height"] = null
	served["x_new"] = [1]
	ana.name = "Bo"
	ana.height = null
	ana.set_value("x_new", [1])
	t.eq(by_dict.build_patch(), by_model.build_patch(), "one patch")
	t.eq(_sorted(by_dict.changed_fields()), ["height", "name", "x_new"], "the three edits")
	t.eq(by_dict.id, ID, "the id, as read")
	t.ok(is_same(by_dict.element, served) and is_same(by_model.element, ana), "each holds the element it was given")
	t.done()

## A key the read did not hold is a change; a key taken out of the element is not (a change to the element's shape,
## never a clear the caller asked for).
func test_a_key_added_is_sent_and_a_key_taken_out_is_not(t) -> void:
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.set_value("x_mood", "calm")
	ana.birthplace = "l1"
	ana.to_dict().erase("charisma")
	ana.to_dict().erase("height")
	t.eq(_sorted(edit.changed_fields()), ["birthplace", "x_mood"], "the added keys, and no null for the removed ones")
	t.done()

## A link array or an object compares by value, deep: rebuilt the same it is no change; changed in place at any depth
## it is, and goes whole (a patch replaces the array it sends). The read is held as a deep copy, so a change made in
## place is seen, and a built patch is a copy too.
func test_link_arrays_and_objects_compare_deep(t) -> void:
	var served := _served()
	served["friends"] = ["f1", "f2"]
	served["x_tool"] = {"a": {"b": 1.0}, "tags": ["t"]}
	var ana := OWTypes.make("character", served) as OWCharacter
	var edit := OWEdit.begin(ana)
	ana.friends = PackedStringArray(["f1", "f2"])
	ana.set_value("x_tool", {"a": {"b": 1}, "tags": ["t"]})
	t.ok(not edit.has_changes(), "rebuilt the same is no change (got %s)" % [edit.build_patch()])
	ana.to_dict()["friends"].append("f3")
	ana.to_dict()["x_tool"]["a"]["b"] = 2
	var patch := edit.build_patch()
	t.eq(patch.get("friends"), ["f1", "f2", "f3"], "an id added in place: the array whole")
	t.eq(patch.get("x_tool"), {"a": {"b": 2}, "tags": ["t"]}, "a value changed two deep: the object whole")
	ana.to_dict()["friends"].append("f4")
	t.eq(patch.get("friends"), ["f1", "f2", "f3"], "a built patch is a copy: a later change does not reach it")
	ana.friends = PackedStringArray(["f2", "f1"])
	t.eq(edit.build_patch().get("friends"), ["f2", "f1"], "the same ids in another order are a change")
	t.done()

## A failed commit leaves the session as it was: the edits are still to send.
func test_a_failed_commit_keeps_the_edits(t) -> void:
	var fake = Fake.new()
	fake.status = 500
	fake.body = "{}"
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "changed"
	var r: OWClient.Reply = await edit.commit(_make(fake), "character")
	t.ok(not r.ok, "the server's failure is the answer")
	t.eq(_sorted(edit.changed_fields()), ["name"], "the edit is still pending")
	t.done()

## The type a commit writes is the model's own, or the served Dictionary's "type", when none is given.
func test_commit_takes_the_elements_own_type(t) -> void:
	var fake = Fake.new()
	fake.body = CHARACTER
	var ana := _load()
	var edit := OWEdit.begin(ana)
	ana.name = "changed"
	await edit.commit(_make(fake))
	t.eq(fake.last().url if fake.calls.size() > 0 else "", BASE + "/character/%s/" % ID, "the model's type")
	var served := _served()
	var by_dict := OWEdit.begin(served)
	served["name"] = "changed"
	await by_dict.commit(_make(fake))
	t.eq(fake.calls.size(), 2, "the served Dictionary's type")
	var bare := {"id": "c1", "name": "Ana"}
	var untyped := OWEdit.begin(bare)
	bare["name"] = "changed"
	var none = Fake.new()
	_refused(t, await untyped.commit(_make(none)), none, "needs the element's type", "no type")
	t.done()

## What begin is given is a Dictionary or an OWElement.
func test_begin_refuses_what_is_not_an_element(t) -> void:
	for v in ["Ana", null, 3]:
		var edit := OWEdit.begin(v)
		t.ok(edit.error.contains("a Dictionary or an OWElement"), "%s: refused (got '%s')" % [v, edit.error])
		t.eq(edit.build_patch().size(), 0, "%s: nothing to send" % v)
	var fake = Fake.new()
	_refused(t, await OWEdit.begin("Ana").commit(_make(fake), "character"), fake, "a Dictionary or an OWElement", "commit")
	t.done()

## schema-dist's multi-link order cases (serial 161, rulings.yaml multi-link-order-is-value): a list that holds the same
## ids in another order is another value, and a tool that decides whether a list has changed compares it place by place.
const ORDER_CASES := "res://codegen/schema-dist/fixtures/folder-reader/multi-link-order.cases.json"
const READER_FIXTURES := "res://codegen/schema-dist/fixtures/folder-reader/"

func test_the_multi_link_order_cases_are_the_dists(t) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://codegen/schema-dist/MANIFEST.json"))["files"]
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ORDER_CASES))
	t.eq(doc["version"], 1.0, "the cases' version")
	var rels := ["multi-link-order.cases.json"]
	for row: Dictionary in doc["folders"]:
		for side in ["a", "b"]:
			rels.append(row[side] + "/world.json")
			for type in ["character", "trait"]:
				for name in DirAccess.get_files_at(READER_FIXTURES + row[side] + "/elements/" + type):
					rels.append(row[side] + "/elements/" + type + "/" + name)
	t.eq(rels.size(), 11, "the cases and the ten files of their two folders")
	for rel: String in rels:
		t.eq(FileAccess.get_sha256(READER_FIXTURES + rel), manifest.get("fixtures/folder-reader/" + rel, ""),
			"%s's bytes are the dist's" % rel)
	t.done()

## Each pair: a session begun on a and given b's traits sends the list, in b's order. The folder pair through the folder
## reader (an element whose two bodies are the same sends nothing, and the folders are equal only when no element sends),
## each body pair through a typed model.
func test_a_multi_link_holding_the_same_ids_in_another_order_is_sent(t) -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ORDER_CASES))
	var rows := 0
	for row: Dictionary in doc["folders"]:
		rows += 1
		var a := OWWorld.read_folder(READER_FIXTURES + row["a"])
		var b := OWWorld.read_folder(READER_FIXTURES + row["b"])
		t.ok(a != null and b != null, "%s: both folders read" % row["name"])
		if a == null or b == null:
			continue
		t.eq(a.elements.size(), b.elements.size(), "%s: the same elements" % row["name"])
		var sent := []
		for ea: OWElement in a.elements:
			var eb := b.get_element(ea.get_value("id"))
			if eb == null or eb.get_type() != ea.get_type():
				sent.append("%s: not in b" % ea.get_value("id"))
				continue
			if ea.to_dict() == eb.to_dict():
				continue
			for key in _patch_for(t, ea.to_dict(), eb.to_dict()):
				sent.append("%s's %s" % [ea.get_value("name"), key])
		t.eq(sent.is_empty(), row["equal"], "folders: %s: sent %s" % [row["name"], sent])
		t.eq(sent, ["Kassad's traits"], "folders: %s: what differs" % row["name"])
	for row: Dictionary in doc["bodies"]:
		rows += 1
		var patch := _patch_for(t, row["a"], row["b"])
		t.eq(patch.is_empty(), row["equal"], "bodies: %s: sent %s" % [row["name"], patch])
	t.eq(rows, 3, "one pair of folders and two pairs of bodies")
	t.done()

## Begins a session on body [param a] as its typed Character, gives it body [param b]'s traits, and answers what it would
## send; the two bodies differ in their traits alone, and a patch carries b's list in b's order.
func _patch_for(t, a: Dictionary, b: Dictionary) -> Dictionary:
	var with_traits_of_b := a.duplicate(true)
	with_traits_of_b["traits"] = b["traits"].duplicate()
	t.eq(with_traits_of_b, b, "the case's two bodies differ in their traits alone")
	var kassad := OWTypes.make("character", a.duplicate(true)) as OWCharacter
	var edit := OWEdit.begin(kassad)
	kassad.traits = PackedStringArray(b["traits"])
	var patch := edit.build_patch()
	if not patch.is_empty():
		t.eq(Array(patch.get("traits", [])), Array(b["traits"]), "the list is sent in b's order")
	return patch
