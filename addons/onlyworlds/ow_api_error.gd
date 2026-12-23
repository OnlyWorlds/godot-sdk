class_name OWApiError
extends RefCounted
## Why an [OWClient] call has no value: the server's error envelope, typed, or the client's own word when no answer came or
## nothing was sent. GDScript has no exceptions, so a call answers an [OWClient.Reply] whose [member OWClient.Reply.error]
## is one of these, or null.
##
## [member kind] says which of five it is, since each has another remedy: [constant API] (the server answered and said no:
## branch on [member code], point a person at [member doc_url]), [constant TRANSPORT] (no answer came: offline, a
## timeout), [constant REFUSED] (the client refused the call before sending anything: a caller's mistake, the message
## names it), [constant ANSWER] (a 2xx whose body is not the answer the route documents) and [constant STOPPED] (the
## game ended the call with [method OWClient.stop]). A write that became a
## proposal is kind [constant API] with [member status] 202 and [member proposal] the row a person decides
## ([method is_proposed]): nothing was written. The server's envelope is
## [code]{"error": {type, code, message, param, doc_url}}[/code]; a body without the wrapper is read as the envelope
## itself, and the upload host's [code]{"error": "<code>"}[/code] as its code, as the Unity and TypeScript SDKs read
## them. Mirrors the TypeScript SDK's [code]OwApiError[/code].

## The server (or a proxy in front of it) answered with a status that is not a 2xx, or answered 202 with
## [code]{proposal}[/code] to a write that may become one ([method is_proposed]).
const API := "api"
## No answer came: [member status] is 0.
const TRANSPORT := "transport"
## Nothing was sent: the call or the client's configuration is a caller's mistake.
const REFUSED := "refused"
## A 2xx whose body is not what the route answers (not JSON, or not the documented shape).
const ANSWER := "answer"
## [method OWClient.stop] ended the call: [member status] is 0. A request that had gone out may still have landed (the
## message says so for anything but a read); nothing more was sent.
const STOPPED := "stopped"

var kind := API
## The HTTP status; 0 when no answer came or nothing was sent.
var status := 0
## The broad class, such as [code]invalid_request[/code]; "" when the answer carried none.
var type := ""
## The server's machine-readable code, such as [code]not_found[/code]; "" when the answer carried none.
var code := ""
## The server's message, the body's start when it was not the envelope, or the client's own words.
var message := ""
## The field the error is about, or "".
var param := ""
## The documentation link for [member code], or "".
var doc_url := ""
## The response body as received, for what the envelope does not model.
var raw_body := ""
## Seconds to wait before a retry, from [code]Retry-After[/code] (whole seconds, or an HTTP date read against the
## clock); null when it was absent or unreadable.
var retry_after: Variant = null
## On a write that became a proposal ([method is_proposed]): the proposal row the server answered (a Dictionary, as
## served; [method OWProposal.of] reads it typed); null otherwise.
var proposal: Variant = null

## The server's answer as an error: the envelope read defensively (a gateway's HTML page is a message, never a parse
## error), [code]Retry-After[/code] read from [param headers] by any case. Mirrors the TypeScript SDK's
## [code]errorFromResponse[/code], with the Unity SDK's reading where the two differ (the wrapper's keys before the
## top level's; a body that is not JSON its first 200 characters as the message).
static func from_response(answer_status: int, body: String, headers: Dictionary) -> OWApiError:
	var e := OWApiError.new()
	e.kind = API
	e.status = answer_status
	e.raw_body = body
	for k: String in headers:
		if k.nocasecmp_to("Retry-After") == 0:
			e.retry_after = parse_retry_after(headers[k], int(Time.get_unix_time_from_system()))
	var json := JSON.new()
	var envelope = {} if body.strip_edges() == "" else (json.data if json.parse(body) == OK else null)
	if not (envelope is Dictionary):
		e.message = body if body.length() <= 200 else body.substr(0, 200) + "..."
		return e
	var inner = envelope.get("error")
	var error: Dictionary = inner if inner is Dictionary else envelope
	e.code = _text(error.get("code"))
	if e.code == "" and inner is String:
		e.code = inner
	e.type = _text(error.get("type"))
	e.message = _text(error.get("message"))
	e.param = _text(error.get("param"))
	e.doc_url = _text(error.get("doc_url"))
	return e

## The client's own error: [param what] is [constant TRANSPORT], [constant REFUSED], [constant ANSWER] or
## [constant STOPPED], or
## [constant API] for a 202 proposal (the server's answer, but a row and no envelope: the caller sets [member proposal]).
## Mirrors the TypeScript SDK's [code]OwNetworkError[/code] (no answer) and the [code]TypeError[/code] it throws
## before sending.
static func of(what: String, text: String, answer_status := 0, body := "") -> OWApiError:
	var e := OWApiError.new()
	e.kind = what
	e.status = answer_status
	e.message = text
	e.raw_body = body
	return e

## [code]Retry-After[/code] as seconds: whole seconds as given (past 32 bits, the largest), or an HTTP date
## ([code]Wed, 21 Oct 2026 07:28:00 GMT[/code]) as the seconds from [param now] (Unix seconds) to it, 0 when it has
## passed. Null for anything else, a negative number included. Mirrors the TypeScript SDK's [code]parseRetryAfter[/code].
static func parse_retry_after(value: Variant, now: int) -> Variant:
	if not (value is String):
		return null
	var v: String = value.strip_edges()
	if v == "":
		return null
	if v.is_valid_int() and not v.begins_with("-") and not v.begins_with("+"):
		return mini(v.to_int(), 2147483647) if v.length() < 19 else 2147483647
	var when = _http_date(v)
	if when == null:
		return null
	return maxi(0, when - now)

## An IMF-fixdate ([code]Sun, 06 Nov 1994 08:49:37 GMT[/code]) as Unix seconds, or null.
static func _http_date(v: String) -> Variant:
	var parts := v.split(" ", false)
	if parts.size() != 6 or parts[5] != "GMT" or not parts[0].ends_with(","):
		return null
	var month := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"].find(parts[2]) + 1
	var hms := parts[4].split(":")
	if month == 0 or not parts[1].is_valid_int() or not parts[3].is_valid_int() or hms.size() != 3:
		return null
	for x in hms:
		if not x.is_valid_int():
			return null
	return Time.get_unix_time_from_datetime_dict({"year": parts[3].to_int(), "month": month, "day": parts[1].to_int(),
		"hour": hms[0].to_int(), "minute": hms[1].to_int(), "second": hms[2].to_int()})

static func _text(v: Variant) -> String:
	if v == null:
		return ""
	return v if v is String else str(v)

## The line it prints: [code]OnlyWorlds API 404 [not_found] (field: id): No such character.[/code]
func _to_string() -> String:
	var text := "OnlyWorlds API %d" % status if kind == API else "OnlyWorlds %s" % kind
	if code != "":
		text += " [%s]" % code
	if param != "":
		text += " (field: %s)" % param
	if message != "":
		text += ": " + message
	return text

## The key or PIN is wrong, unknown or revoked ([code]world_gone[/code] is reserved). By code: a 403 such as
## [code]owner_only[/code] comes with a valid key. Mirrors the TypeScript SDK's [code]isAuthError[/code].
func is_auth_error() -> bool:
	return code == "invalid_credentials" or code == "key_revoked" or code == "world_gone"

## The token is over: a 401 [code]key_revoked[/code] (revoked, disconnected, or past its end: the server answers an ended
## token exactly as a revoked one) or [code]invalid_credentials[/code] (a token the server no longer knows). A game holding a
## sign-in ([OWSignIn]) offers it again; nothing in the SDK retries or reopens the browser. Narrower than
## [method is_auth_error], which also takes [code]world_gone[/code], which a new sign-in does not mend.
func needs_sign_in() -> bool:
	return status == 401 and (code == "key_revoked" or code == "invalid_credentials")

## 404 [code]not_found[/code]: no such element or route. A 404 without the code (a proxy's) is not this. Mirrors the
## TypeScript SDK's [code]isNotFound[/code].
func is_not_found() -> bool:
	return status == 404 and code == "not_found"

## A 422 or a 400: the request was read and refused as it stands. Mirrors the TypeScript SDK's
## [code]isValidationError[/code].
func is_validation_error() -> bool:
	return status == 422 or status == 400

## A member key tried what only the world's owner may do (403 [code]owner_only[/code]). Mirrors the TypeScript SDK's
## [code]isOwnerOnly[/code].
func is_owner_only() -> bool:
	return status == 403 and code == "owner_only"

## A list or get sent [code]view_as[/code] with a key that is not the owner's (403 [code]view_as_owner_only[/code]).
## Mirrors the TypeScript SDK's [code]isViewAsOwnerOnly[/code].
func is_view_as_owner_only() -> bool:
	return status == 403 and code == "view_as_owner_only"

## The change feed's position is no longer valid for this key (409 [code]resync_required[/code]): walk again from
## the start. [method resync_reason] says what the local copy keeps. Mirrors the TypeScript SDK's
## [code]isResyncRequired[/code].
func is_resync_required() -> bool:
	return status == 409 and code == "resync_required"

## With [method is_resync_required], why: [code]role[/code] (this key's role or membership moved: keep what the copy
## holds that a walk from the start no longer names) or [code]view[/code] (something left its view: drop it); null
## otherwise. Never empty a copy on your own. Mirrors the TypeScript SDK's [code]resyncReason[/code].
func resync_reason() -> Variant:
	if not is_resync_required():
		return null
	var json := JSON.new()
	var body = json.data if raw_body != "" and json.parse(raw_body) == OK else null
	var inner = body.get("error") if body is Dictionary else null
	var reason = inner.get("reason") if inner is Dictionary else null
	return reason if reason is String and (reason == "role" or reason == "view") else null

## Which size limit a write passed, from the envelope's [code]limit[/code]: a key of the API document's
## [code]info.x-ow-limits[/code], where its number and unit are. Set on a 422 [code]invalid_request[/code] only, and
## only for the limits the server names this way: an element's size, its links, its extension fields, and a world's
## totals ([code]world_elements[/code], [code]world_bytes[/code], [code]world_links[/code]; a world at or past one can
## still be read, changed and made smaller). A world with all its players ([method is_world_full]), a file too large or
## a request body too large keep their own codes. An open String: more values may come. Null for any
## other error, when the server sends none, or when it is not a String. A bulk slot's [member OWClient.BulkSlot.error] reads
## it too. Mirrors the TypeScript SDK's [code]limit[/code].
func limit() -> Variant:
	if status != 422 or raw_body == "":
		return null
	var json := JSON.new()
	var body = json.data if json.parse(raw_body) == OK else null
	var inner = body.get("error") if body is Dictionary else null
	var value = inner.get("limit") if inner is Dictionary else null
	return value if value is String else null

## A write would make the element larger than an element may be (422, [method limit] [code]element_bytes[/code]).
## Nothing is saved. Mirrors the TypeScript SDK's [code]isElementTooLarge[/code].
func is_element_too_large() -> bool:
	return limit() == "element_bytes"

## A write would give the element more link ids, across all its link fields, than it may hold (422, [method limit]
## [code]element_link_ids[/code]). Nothing is saved. Mirrors the TypeScript SDK's [code]isElementTooManyLinks[/code].
func is_element_too_many_links() -> bool:
	return limit() == "element_link_ids"

## A write would put an element's or the World's extension fields past their cap (422, [method limit]
## [code]extensions_bytes[/code]). Nothing is saved. Mirrors the TypeScript SDK's [code]isExtensionsTooLarge[/code].
func is_extensions_too_large() -> bool:
	return limit() == "extensions_bytes"

## What [method fields_refusal] answers: a read's [code]fields[/code] list refused whole, once, with every name in it
## that its type does not have, so a caller corrects the list in one try. Mirrors the TypeScript SDK's
## [code]OwFieldsRefusal[/code].
class FieldsRefusal:
	## Every name in the list that the type does not have, in the order sent (Strings).
	var unknown_fields := []
	## For each unknown name another element type has, those types: a name to an Array of Strings. A name no type has
	## is not a key here.
	var types_with_field := {}
	## The names this type's [code]fields[/code] takes (Strings). An extension field name ([code]x_[/code],
	## [code]atlas_[/code], [code]shadow_[/code]) passes too and is not listed.
	var allowed_fields := []

	## The refusal in the TypeScript SDK's shape: [code]{unknown_fields, types_with_field, allowed_fields}[/code].
	func to_dict() -> Dictionary:
		return {"unknown_fields": unknown_fields, "types_with_field": types_with_field, "allowed_fields": allowed_fields}

## On a 422 whose [member param] is [code]fields[/code], when a read's [code]fields[/code] list (a [code]list[/code]
## or a [code]get_element[/code]) named fields its type does not have: the three keys the server sends inside the envelope's
## [code]error[/code] object, typed ([code]unknown_fields[/code], [code]types_with_field[/code],
## [code]allowed_fields[/code]). Null for any other error, when the server sends no [code]unknown_fields[/code] list, or
## when the body is not JSON. An entry that is not a String is left out, a [code]types_with_field[/code] entry that
## is not an Array is left out, and a key the server left out reads empty. Mirrors the TypeScript SDK's
## [code]fieldsRefusal[/code] and the Unity SDK's [code]FieldsRefusal[/code].
func fields_refusal() -> FieldsRefusal:
	if status != 422 or param != "fields" or raw_body == "":
		return null
	var json := JSON.new()
	var body = json.data if json.parse(raw_body) == OK else null
	var inner = body.get("error") if body is Dictionary else null
	if not (inner is Dictionary) or not (inner.get("unknown_fields") is Array):
		return null
	var r := FieldsRefusal.new()
	r.unknown_fields = _strings(inner["unknown_fields"])
	var held = inner.get("types_with_field")
	if held is Dictionary:
		for name in held:
			if held[name] is Array:
				r.types_with_field[name] = _strings(held[name])
	r.allowed_fields = _strings(inner.get("allowed_fields"))
	return r

## What [method link_target] answers: the element a refused link names. The world may not hold it, or the caller may
## not link to it; the server does not say which. Mirrors the TypeScript SDK's [code]linkTarget[/code].
class LinkTarget:
	## The element's type slug, as a body's [code]type[/code] ([code]character[/code]).
	var type := ""
	## The element's id.
	var id := ""

	## The target in the TypeScript SDK's shape: [code]{type, id}[/code].
	func to_dict() -> Dictionary:
		return {"type": type, "id": id}

## The element a refused link names, from the envelope's [code]target_type[/code] (its type slug) and
## [code]target_id[/code]: set on a 400 [code]invalid_link[/code] only, and only when the server sends both as Strings.
## The server answers alike for an element the world does not hold and one the caller may not link to (hidden from it,
## or a Collective a guest is not in), so this names the element and never says which. Null for any other error. A bulk
## slot's [member OWClient.BulkSlot.error] reads it too. Mirrors the TypeScript SDK's [code]linkTarget[/code].
func link_target() -> LinkTarget:
	if status != 400 or code != "invalid_link" or raw_body == "":
		return null
	var json := JSON.new()
	var body = json.data if json.parse(raw_body) == OK else null
	var inner = body.get("error") if body is Dictionary else null
	if not (inner is Dictionary) or not (inner.get("target_type") is String) or not (inner.get("target_id") is String):
		return null
	var t := LinkTarget.new()
	t.type = inner["target_type"]
	t.id = inner["target_id"]
	return t

## The Strings of [param list] in its order; anything that is not a String is left out, and a value that is no Array
## reads empty.
static func _strings(list: Variant) -> Array:
	var out := []
	if list is Array:
		for s in list:
			if s is String:
				out.append(s)
	return out

## A write became a proposal (an upsert, a patch or a link edit by an agent seat, in a world that takes its writes as
## proposals): kind [constant API], status 202, [member proposal] the row; the element did not change. Not a failure
## to retry: the write waits for a person. Mirrors the TypeScript SDK's [code]isProposed[/code] and the Unity SDK's
## [code]IsProposed[/code] (an [code]OWProposedError[/code], an [code]OWApiError[/code] of status 202).
func is_proposed() -> bool:
	return kind == API and status == 202 and proposal is Dictionary

## A conditional write's [code]If-Match[/code] was stale (412 [code]precondition_failed[/code]: a patch, a link edit
## or a delete): the element changed since the [code]change_seq[/code] sent, and nothing was written. [method current]
## is the element as it is now; decide from it, then send again with its [code]change_seq[/code]. Mirrors the
## TypeScript SDK's [code]isPreconditionFailed[/code].
func is_precondition_failed() -> bool:
	return status == 412 and code == "precondition_failed"

## On a 412, or a 409 [code]stale_proposal[/code] ([method is_stale_proposal]): the [code]current[/code] object the server
## sends beside the envelope, the element as it is now (a Dictionary, as served); null on any other answer, when the server
## sent none, or when the body is not JSON. Mirrors the Unity SDK's [code]Current[/code].
func current() -> Variant:
	if not (status == 412 or is_stale_proposal()) or raw_body == "":
		return null
	var json := JSON.new()
	var body = json.data if json.parse(raw_body) == OK else null
	var now = body.get("current") if body is Dictionary else null
	return now if now is Dictionary else null

## On a 409 [code]stale_proposal[/code] ([method is_stale_proposal]): each proposed field that moved since the
## proposal was made, an [OWProposal.Conflict] with its value then ([member OWProposal.Conflict.base]) and now
## ([member OWProposal.Conflict.current]), in the server's order. Empty on any other error, when the server sent none, or when the
## body is not JSON; an item without a field name is left out. A change to a field the proposal does not name does not
## count. Mirrors the Unity SDK's [code]Conflicts[/code].
func conflicts() -> Array:
	var out := []
	if not is_stale_proposal() or raw_body == "":
		return out
	var json := JSON.new()
	var body = json.data if json.parse(raw_body) == OK else null
	var items = body.get("conflicts") if body is Dictionary else null
	if not (items is Array):
		return out
	for item in items:
		if item is Dictionary and item.get("field") is String:
			var c := OWProposal.Conflict.new()
			c.field = item["field"]
			c.base = item.get("base")
			c.current = item.get("current")
			out.append(c)
	return out

## [method OWClient.propose] named a field this key's view of the element does not hold (422
## [code]field_not_visible[/code]: one a known-of stub withholds). Mirrors the Unity SDK's [code]IsFieldNotVisible[/code].
func is_field_not_visible() -> bool:
	return status == 422 and code == "field_not_visible"

## [method OWClient.propose]: the proposer holds five open proposals on this element, or fifty in the world (422
## [code]too_many_open[/code]); lapsed rows do not count. Mirrors the Unity SDK's [code]IsTooManyOpen[/code].
func is_too_many_open() -> bool:
	return status == 422 and code == "too_many_open"

## [method OWClient.accept_proposal]: a proposed field moved since the proposal was made (409
## [code]stale_proposal[/code]), and nothing was written; the row stays open. [method conflicts] names each moved
## field, [method current] is the element now. Mirrors the Unity SDK's [code]IsStaleProposal[/code].
func is_stale_proposal() -> bool:
	return status == 409 and code == "stale_proposal"

## An agent seat, while the world takes its writes as proposals, tried to decide one, to delete what it did not
## create, or to review the mark it is named in (403 [code]proposed_only[/code]). Mirrors the Unity SDK's
## [code]IsProposedOnly[/code].
func is_proposed_only() -> bool:
	return status == 403 and code == "proposed_only"

## A keeper tried to accept or decline its own proposal (403 [code]own_proposal[/code]): another keeper decides it.
## Mirrors the Unity SDK's [code]IsOwnProposal[/code].
func is_own_proposal() -> bool:
	return status == 403 and code == "own_proposal"

## [method OWClient.review_new_element] on an element that carries no mark (422 [code]not_proposed[/code]): never
## marked, or an accept already landed. Mirrors the Unity SDK's [code]IsNotProposed[/code].
func is_not_proposed() -> bool:
	return status == 422 and code == "not_proposed"

## A review mark ([code]x_review_proposed[/code] or [code]x_review_checked[/code]) whose [code]by[/code] is not the
## writer's own membership id, from a key below co-builder, on a write or a proposal's fields (403
## [code]review_by_another[/code]). Mirrors the Unity SDK's [code]IsReviewByAnother[/code].
func is_review_by_another() -> bool:
	return status == 403 and code == "review_by_another"

## A write carried an empty review mark (422 [code]review_mark_empty[/code]: [code]""[/code], white space alone,
## [code][][/code] or [code]{}[/code]); an empty mark reads as none, so the server refuses to store one. Mirrors the Unity
## SDK's [code]IsReviewMarkEmpty[/code].
func is_review_mark_empty() -> bool:
	return status == 422 and code == "review_mark_empty"

## The id is taken (409 [code]id_conflict[/code]): a create whose element carried its id and already landed, so the
## element is there. Mirrors the TypeScript SDK's [code]isIdConflict[/code].
func is_id_conflict() -> bool:
	return status == 409 and code == "id_conflict"

## This world deleted the element with this id (409 [code]id_deleted[/code]), and only the world's owner, a co-builder or
## whoever deleted it can put it back: a create under its id wrote nothing. Leave the element out, or ask one of them.
## Never send it again under a new id: that makes a copy of what was deleted. [code]/bulk[/code] answers it in the item's
## slot, and an item that links to a refused one is refused with it. A guest, and a member the element was hidden from,
## reads a 404 instead. Mirrors the TypeScript SDK's [code]isIdDeleted[/code].
func is_id_deleted() -> bool:
	return status == 409 and code == "id_deleted"

## The same [code]Idempotency-Key[/code] came with another body (409 [code]idempotency_error[/code]): a key is for
## one write and its retries only. Mirrors the TypeScript SDK's [code]isIdempotencyConflict[/code].
func is_idempotency_conflict() -> bool:
	return status == 409 and code == "idempotency_error"

## The server refused a known-of stub's key on a write (422 [code]known_of_not_writable[/code]). This client refuses a stub
## before sending and leaves the key out of every other body, so the server should not answer it this. Mirrors the
## TypeScript SDK's [code]isKnownOfNotWritable[/code].
func is_known_of_not_writable() -> bool:
	return status == 422 and code == "known_of_not_writable"

## A write carried [code]x_served_trimmed[/code] (422 [code]served_trimmed_not_writable[/code]), the server's mark on a
## body it served with ids the reader's key may not see left out: the mark is never written, and nothing was. The typed
## element writes leave it out themselves ([constant OWClient.READ_ONLY_FIELDS]), so this is met only on a hand-made
## [method OWClient.request]. Drop the mark and send again: a trimmed list sent back loses nobody the writer cannot see,
## because the server keeps, after what was sent, the ids the writer's key cannot see at the write. Keep the same read's
## [code]left_out_seal[/code] in it: that keeps a link the copy left out and that was shown since. Mirrors the
## TypeScript SDK's [code]isServedTrimmedNotWritable[/code] and the Unity SDK's [code]IsServedTrimmedNotWritable[/code].
func is_served_trimmed_not_writable() -> bool:
	return status == 422 and code == "served_trimmed_not_writable"

## [method OWJoin.redeem] on a table: the picked Character is one a live seat in the world already plays (422
## [code]character_taken[/code], [member param] [code]character[/code]). Pick another from a fresh
## [method OWJoin.preview], whose characters mark each taken. The code is not spent. Mirrors the TypeScript SDK's
## [code]isCharacterTaken[/code].
func is_character_taken() -> bool:
	return status == 422 and code == "character_taken"

## The [code]character[/code] sent was refused (422 [code]invalid_request[/code], [member param]
## [code]character[/code]): on [method OWJoin.redeem] at a table, the pick is off the link's list, hidden or deleted
## since, missing, or sent to a table that lists none (send a name instead); one answer for all, so read the preview
## again. Never true for another param's 422, nor for [method is_character_taken]. Mirrors the TypeScript SDK's
## [code]isCharacterInvalid[/code].
func is_character_invalid() -> bool:
	return status == 422 and code == "invalid_request" and param == "character"

## [method OWJoin.redeem]: the world already has its 50 live players (422 [code]world_full[/code]), at any player
## link. Nothing is spent; a place frees when the owner removes a player. Mirrors the TypeScript SDK's
## [code]isWorldFull[/code].
func is_world_full() -> bool:
	return status == 422 and code == "world_full"

## [method OWClient.accept_join]: the account is already a member of that world (409 [code]already_member[/code]). The
## code is not spent. Mirrors the TypeScript SDK's [code]isAlreadyMember[/code].
func is_already_member() -> bool:
	return status == 409 and code == "already_member"

## The account has no PIN yet, and a member writes with their own (409 [code]pin_required[/code]); accepting a link
## needs none, a write key for the membership does. Mirrors the TypeScript SDK's [code]isPinRequired[/code].
func is_pin_required() -> bool:
	return status == 409 and code == "pin_required"

## A contributor's key changed an element someone else made (403 [code]not_author[/code]): the file ticket's refusal
## among others. Retrying will not help: the element is not theirs, unless it is the Character they play and the
## owner gave them the right to change it ([code]may_change_character[/code] on [method OWClient.me]'s body); that
## right never covers its delete, which answers this same 403 ("You can change this Character, never delete it.").
## Owners and co-builders never see it. Mirrors the TypeScript SDK's [code]isNotAuthor[/code].
func is_not_author() -> bool:
	return status == 403 and code == "not_author"

## A daily allowance is used up (429 [code]quota_exceeded[/code]): the world's image or file tickets (200 a day), or
## the account's asks. Wait [member retry_after] seconds. Mirrors the TypeScript SDK's [code]isQuotaExceeded[/code].
func is_quota_exceeded() -> bool:
	return status == 429 and code == "quota_exceeded"

## [method OWClient.create_file_ticket] and [method OWClient.upload_file]: the file is over the 25 MB a file may be
## (413 [code]file_too_large[/code], [member param] [code]size[/code]); the message gives both sizes. Nothing was
## issued. Not the upload host's 413 [code]too_large[/code] (bytes past a ticket's [code]max_bytes[/code]). Mirrors
## the TypeScript SDK's [code]isFileTooLarge[/code].
func is_file_too_large() -> bool:
	return status == 413 and code == "file_too_large"

## [method OWClient.create_file_ticket] and [method OWClient.upload_file]: the world's files have no room for this one
## (403 [code]files_full[/code]: 250 MB a world); the message gives the world's use, its cap and the file's size.
## Remove a file, or ask the owner. Nothing was issued. Mirrors the TypeScript SDK's [code]isFilesFull[/code].
func is_files_full() -> bool:
	return status == 403 and code == "files_full"

## Worth sending again later: a 429 or a 5xx, and the three 409s that clear by themselves; never a used-up allowance
## or a service turned off. Mirrors the Unity SDK's [code]IsRetryable[/code] (the TypeScript SDK has none: it names
## each code, [code]isBusy[/code], [code]isRateLimited[/code], [code]isIdempotencyInFlight[/code]).
func is_retryable() -> bool:
	match code:
		"idempotency_in_flight", "upload_pending", "removal_in_flight":
			return status == 409
		"quota_exceeded", "ask_unavailable", "media_unavailable":
			return false
	return status == 429 or status >= 500
