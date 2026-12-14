class_name OWEdit
extends RefCounted
## An edit session over one element: begin on an element you read, change it, and [method commit] patches only the
## fields that changed.
##
## A patch replaces every key it sends ([method OWClient.patch]), so sending only what changed is not an optimisation: a
## whole element patched an hour after it was read silently undoes whatever anyone else wrote in that hour. The session
## keeps a deep copy of the element's data at [method begin] and compares the data now against it, so it works the same
## on a typed model ([OWCharacter], ...) and on the served Dictionary, and needs nothing from either.
##
## What goes: a key whose value changed, a key added, and a key cleared to [code]null[/code] (sent as an explicit null:
## left out, the clear would be lost). What never goes: the server's own keys and the platform's marks
## ([constant OWClient.READ_ONLY_FIELDS]); a key taken out of the element (a change to its shape, never a clear the
## caller asked for); a text field moving between [code]null[/code], [code]""[/code] and absent (one unset state,
## schema-dist's
## [code]string-empty-is-unset[/code]). Values compare by value, deep, and a number read as a float is the same number
## set as an int ([code]3[/code] against [code]3.0[/code]: JSON numbers arrive in Godot as floats). A patch that sends
## anything also carries the read's [code]left_out_seal[/code], unchanged, as the API document asks of a write made from
## a read, so a link hidden from this reader at the read is not removed by the save; the seal is never counted as a
## change. Mirrors the Unity SDK's [code]OWEdit[/code].
##
## [codeblock]
## var ana: OWCharacter = (await client.get_element("character", ana_id)).value
## var edit := OWEdit.begin(ana)                      # right after the read
## ana.name = "Ana of the Tides"
## ana.level = 3
## var r := await edit.commit(client)                 # patches name and level, nothing else
## [/codeblock]

## The key the server serves with a copy that left links out for this reader, sent back with any write made from it.
const _SEAL := "left_out_seal"

## The element being edited, as given to [method begin]: an [OWElement] or a Dictionary.
var element: Variant:
	get: return _element

## The element's id, as read at [method begin]; "" when it had none.
var id: String:
	get: return _id

## Why [method begin] refused the element, else "". A refused session builds an empty patch, and its [method commit]
## answers this refusal, nothing sent.
var error: String:
	get: return _error

var _element: Variant = null
var _id := ""
var _error := ""
var _baseline: Dictionary = {}

## Start a session on [param element], an [OWElement] or the served Dictionary, right after reading it: what it holds
## now is what a commit compares against, so a change made before this call is never sent. Refused, in
## [member error]: a known-of stub ([code]known_of: true[/code]), whose empty fields are not the element's, so a patch
## built on them edits an element nobody read (folder format section 4.4, rule 3; read the element whole first); and a
## value that is neither an element nor a Dictionary.
static func begin(element: Variant) -> OWEdit:
	var edit := OWEdit.new()
	edit._element = element
	if not (element is OWElement or element is Dictionary):
		edit._error = "OWEdit.begin: the element is a Dictionary or an OWElement; got %s." % (
			"null" if element == null else type_string(typeof(element)))
		return edit
	var data := edit._data()
	var stub: Variant = data.get("known_of")
	if stub is bool and stub:
		edit._error = ("OWEdit.begin: element %s is a known-of stub (known_of: true), not the element: its empty fields "
			+ "are not its values, so it is never edited or written back. Edit a whole copy.") % str(data.get("id", ""))
		return edit
	var why := []
	edit._baseline = edit._snapshot(why)
	if not why.is_empty():
		edit._error = "OWEdit.begin: %s." % why[0]
		return edit
	var read_id: Variant = edit._baseline.get("id")
	edit._id = read_id if read_id is String else ""
	return edit

## The fields that changed since [method begin] (or the last [method commit] or [method rebase]), as a patch body: empty
## when nothing changed, and a copy, so a later change to the element does not reach it. The read's
## [code]left_out_seal[/code] rides along when anything else is sent.
func build_patch() -> Dictionary:
	if _error != "":
		return {}
	return _patch_of(_snapshot([]))

## The patch from [param current], a snapshot of the element, against the baseline.
func _patch_of(current: Dictionary) -> Dictionary:
	var patch := {}
	var kinds := _kinds()
	for key in current:
		var name := str(key)
		if OWClient.READ_ONLY_FIELDS.has(name):
			continue
		var now: Variant = current[key]
		if _baseline.has(key) and _same(_baseline[key], now):
			continue
		if kinds.get(name) == "scalar_str" and _unset_text(_baseline.get(key)) and _unset_text(now):
			continue   # null, "" and absent: one unset text field, and sending it would move updated_at for nothing
		patch[key] = now
	var seal: Variant = current.get(_SEAL)
	if not patch.is_empty() and seal is String:
		patch[_SEAL] = seal
	return patch

## True when at least one field would be sent.
func has_changes() -> bool:
	return not build_patch().is_empty()

## The names of the fields a commit would send, the seal left out (it rides along; it is no edit). For logging and
## confirmations.
func changed_fields() -> PackedStringArray:
	var out := PackedStringArray()
	for key in build_patch():
		if str(key) != _SEAL:
			out.append(str(key))
	return out

## Patch the changed fields through [param client] ([method OWClient.patch]). Once the patch lands, the session starts
## again from the element as it was when the patch was built (what was sent, the read's seal as it was read), never as
## it is when the answer comes: a change made while the patch is in flight is still to send, and a second commit sends
## only what changed after this one was built. Sends nothing when nothing changed (a
## patch that changes nothing still moves [code]updated_at[/code], a false edit in everyone's change feed) and answers
## the element as it is. [param type] is the element's type slug; left out, the model's own type, or the served
## Dictionary's [code]type[/code]. Answers the client's [OWClient.Reply]: the server's element on success; on a
## failure, or a 202 proposal, the edits stay pending. Refused, nothing sent: a session [method begin] refused, an
## element with no id (create it first), no type, no client.
func commit(client: OWClient, type: String = "") -> OWClient.Reply:
	if _error != "":
		return _refused(_error)
	if client == null:
		return _refused("OWEdit.commit: needs a client.")
	if type == "":
		type = _own_type()
	if type == "":
		return _refused("OWEdit.commit: needs the element's type: the element names none, so pass it.")
	if _id == "":
		return _refused("OWEdit.commit: the element has no id, so there is nothing to patch. Create it first.")
	var sent := _snapshot([])
	var patch := _patch_of(sent)
	if patch.is_empty():
		return OWClient.Reply.of(_element)
	var r: OWClient.Reply = await client.patch(type, _id, patch)
	if r.ok:
		_baseline = sent
	return r

## Take the element as it is now as the new start, dropping what was pending.
func rebase() -> void:
	if _error != "":
		return
	_baseline = _snapshot([])

# -- inside ------------------------------------------------------------------------------------------------------------

func _data() -> Dictionary:
	if _element is OWElement:
		return _element.to_dict()
	return _element if _element is Dictionary else {}

## A deep copy of the element's data (the client's own copy, which refuses a body that holds itself).
func _snapshot(why: Array) -> Dictionary:
	var copy: Variant = OWClient._copy_body(_data(), [], "", why)
	return copy if copy is Dictionary else {}

func _own_type() -> String:
	if _element is OWElement:
		return String(_element.get_type())
	var t: Variant = _data().get("type")
	return String(t) if t is String or t is StringName else ""

## Field name -> kind for the element's type: the base fields, and the type's own when it is one of the 22.
func _kinds() -> Dictionary:
	var out := {}
	for k: String in OWElement.BASE_FIELDS:
		out[k] = OWElement.BASE_FIELDS[k][0]
	var script = OWTypes.SCRIPTS.get(_own_type())
	if script != null:
		for k: String in script.FIELDS:
			out[k] = script.FIELDS[k][0]
	return out

static func _unset_text(v: Variant) -> bool:
	return v == null or ((v is String or v is StringName) and String(v) == "")

## One value, compared deep: a number by its value whether int or float (never a bool), text by its characters
## (a String or a StringName), a packed array as the list it is written as, an object key by key, a list item by item.
static func _same(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	if (ta == TYPE_INT or ta == TYPE_FLOAT) and (tb == TYPE_INT or tb == TYPE_FLOAT):
		return a == b
	if (ta == TYPE_STRING or ta == TYPE_STRING_NAME) and (tb == TYPE_STRING or tb == TYPE_STRING_NAME):
		return String(a) == String(b)
	if ta >= TYPE_PACKED_BYTE_ARRAY:
		a = Array(a)
		ta = TYPE_ARRAY
	if tb >= TYPE_PACKED_BYTE_ARRAY:
		b = Array(b)
		tb = TYPE_ARRAY
	if ta != tb:
		return false
	if ta == TYPE_DICTIONARY:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _same(a[k], b[k]):
				return false
		return true
	if ta == TYPE_ARRAY:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	return a == b

static func _refused(why: String) -> OWClient.Reply:
	return OWClient.Reply.failed(OWApiError.of(OWApiError.REFUSED, why + " Nothing was sent."))
