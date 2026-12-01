extends RefCounted
## OWSignIn without sockets, over a fake keel (tests/fake_keel.gd): PKCE, the authorize URL, the return addresses keel
## can match, the exchange's body and answer, keel's refusals, the games' read-only check and its revoke, and that no
## secret reaches a printed form. Ported from the Unity SDK's OWSignInTests (the OAuth half; the AI-use cases do not
## port: the games' entry refuses them), with the games' entry's own cases. Nothing here reaches onlyworlds.com.

const Keel := preload("res://tests/fake_keel.gd")
const BASE := Keel.BASE
const REDIRECT := "http://127.0.0.1:49152/signin/callback"

static func _begin(t, scope: Variant = null) -> OWSignIn.Begun:
	var r := OWSignIn.begin(OWSignIn.GAMES_CLIENT_ID, REDIRECT, {"base_url": BASE, "scope": scope})
	t.ok(r != null and r.ok, "begin answered: %s" % [r.error if r != null else "null"])
	return r.value if r != null and r.ok else null

static func _return(b: OWSignIn.Begun, code := "c1") -> String:
	return REDIRECT + "?code=" + code + "&state=" + b.state

static func _complete(keel, b: OWSignIn.Begun, url: String, more := {}) -> OWClient.Reply:
	var options := {"transport": keel, "base_url": BASE}
	options.merge(more)
	return await OWSignIn.complete(b, url, options)

static func _error(r: OWClient.Reply) -> OWSignIn.SignInError:
	return r.error as OWSignIn.SignInError if r != null else null

func test_pkce_matches_rfc_7636_appendix_b(t) -> void:
	t.eq(OWSignIn.pkce_challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
		"the S256 challenge")
	t.done()

func test_base64url_writes_bytes_as_pkce_wants_them(t) -> void:
	t.eq(OWSignIn.base64url(PackedByteArray([251, 255])), "-_8", "the two characters base64 writes otherwise")
	t.eq(OWSignIn.base64url(PackedByteArray([1, 2, 3])), "AQID", "no padding to strip")
	t.eq(OWSignIn.base64url(PackedByteArray([1])), "AQ", "the padding stripped")
	t.eq(OWSignIn.base64url(PackedByteArray()), "", "nothing")
	t.done()

func test_begin_writes_the_authorize_url_as_a_browser_writes_it(t) -> void:
	var b := _begin(t, OWSignIn.READ_SCOPE)
	if b == null:
		t.done()
		return
	t.eq(b.state.length(), 43, "the state: 32 bytes in base64url")
	t.eq(b.verifier.length(), 43, "the verifier: 32 bytes in base64url")
	t.ok(b.state != b.verifier, "drawn separately")
	t.eq(b.url, "https://keel.test/signin/authorize?client_id=worlds-only-games"
		+ "&redirect_uri=http%3A%2F%2F127.0.0.1%3A49152%2Fsignin%2Fcallback&state=" + b.state
		+ "&code_challenge=" + OWSignIn.pkce_challenge(b.verifier) + "&code_challenge_method=S256&scope=world%3Aread",
		"the URL byte for byte, on the site's origin, the scope last")
	t.ok(not b.url.contains(b.verifier), "the verifier never goes in it")
	t.eq(b.client_id, OWSignIn.GAMES_CLIENT_ID, "client id")
	t.eq(b.redirect_uri, REDIRECT, "return address")
	t.eq(b.scope, OWSignIn.READ_SCOPE, "the scope asked")
	t.ok(b.pending, "pending")
	var again := _begin(t)
	if again != null:
		t.ok(again.state != b.state and again.verifier != b.verifier, "fresh for every sign-in")
		t.ok(again.url.ends_with("&code_challenge_method=S256"), "no scope asked: no scope sent")
		t.eq(again.scope, null, "no scope")
	t.done()

func test_begin_refuses_what_keel_cannot_match_and_sends_nothing(t) -> void:
	var refused := [
		["", REDIRECT, null, "no client id"],
		[OWSignIn.GAMES_CLIENT_ID, REDIRECT, "world:write", "a scope that is not world:read"],
		[OWSignIn.GAMES_CLIENT_ID, "http://localhost:49152/signin/callback", null, "localhost"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1/signin/callback", null, "a loopback without its port"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:0/signin/callback", null, "port 0"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:65536/signin/callback", null, "a port past 65535"],
		[OWSignIn.GAMES_CLIENT_ID, "http://u@127.0.0.1:49152/signin/callback", null, "userinfo"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:49152/signin/callback?a=b", null, "a query"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:49152/signin/callback#f", null, "a fragment"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:49152/signin/../callback", null, "a dot segment"],
		[OWSignIn.GAMES_CLIENT_ID, "http://example.com:49152/signin/callback", null, "http on a host that is not loopback"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:49152", null, "no path"],
		[OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:49152/sign in", null, "white space"],
		[OWSignIn.GAMES_CLIENT_ID, "javascript://x", null, "a reserved scheme"],
	]
	for c in refused:
		var r := OWSignIn.begin(c[0], c[1], {"base_url": BASE, "scope": c[2]})
		t.ok(r != null and not r.ok, "%s: refused" % c[3])
		if r != null and not r.ok:
			t.eq(r.error.kind, OWApiError.REFUSED, "%s: kind" % c[3])
			t.ok(r.error.message.ends_with("Nothing was sent."), "%s: the words say so (%s)" % [c[3], r.error.message])
	for ok in ["http://[::1]:5/cb", "https://tool.example/cb", "obsidian://onlyworlds-signin"]:
		var r := OWSignIn.begin("a-tool", ok, {"base_url": BASE})
		t.ok(r != null and r.ok, "%s: taken, as the Unity SDK takes it" % ok)
	t.done()

func test_the_begun_record_prints_no_verifier(t) -> void:
	var b := _begin(t)
	if b != null:
		t.ok(not str(b).contains(b.verifier), "str() leaves the verifier out: %s" % str(b))
		t.ok(str(b).contains(OWSignIn.GAMES_CLIENT_ID), "it says whose sign-in it is")
	t.done()

func test_complete_trades_the_code_once_with_the_five_keys(t) -> void:
	var keel := Keel.new()
	keel.grant()
	var b := _begin(t, OWSignIn.READ_SCOPE)
	if b == null:
		t.done()
		return
	var r := await _complete(keel, b, _return(b))
	t.ok(r.ok, "signed in: %s" % [r.error])
	t.eq(keel.calls.size(), 1, "one request")
	if keel.calls.size() == 1:
		var q: OWTransport.Request = keel.calls[0]
		t.eq(q.method, "POST", "method")
		t.eq(q.url, BASE + "/auth/token", "the exchange's address")
		t.eq(q.headers, {"Content-Type": "application/json"}, "Content-Type and nothing else: no Authorization")
		t.eq(q.body, "{\"grant_type\":\"authorization_code\",\"code\":\"c1\",\"code_verifier\":\"%s\",\"client_id\":\"worlds-only-games\",\"redirect_uri\":\"%s\"}"
			% [b.verifier, REDIRECT], "the five keys exactly: no ai_uses, no scope")
	t.ok(not b.pending, "spent")
	t.eq(r.response, null, "the reply carries no response: its body is the token")
	if r.ok:
		var v: OWSignIn.Result = r.value
		t.eq(v.token, Keel.TOKEN, "token")
		t.eq(v.token_id, "t1", "token id")
		t.eq(v.token_type, "bearer", "token type")
		t.eq(v.expires_at, "2026-12-30T20:50:00.123456+00:00", "the end as served")
		t.eq(v.expires_at_unix, 1798663800, "the end as a Unix time")
		t.eq(v.account.id, "u1", "account id")
		t.eq(v.account.username, "ann", "the person's name, from the exchange")
		t.eq(v.scope, OWSignIn.READ_SCOPE, "scope")
	t.done()

func test_complete_reads_the_code_and_state_as_a_browser_does(t) -> void:
	var keel := Keel.new()
	keel.grant()
	var b := _begin(t)
	if b == null:
		t.done()
		return
	var r := await _complete(keel, b, REDIRECT + "?state=" + b.state + "&code=c%2F1+x&code=second")
	t.ok(r.ok, "signed in")
	if keel.calls.size() == 1:
		t.ok(keel.calls[0].body.contains("\"code\":\"c/1 x\""), "form-decoded, the first value: %s" % keel.calls[0].body)
	t.done()

func test_expires_at_is_read_with_its_fraction_and_its_offset(t) -> void:
	var cases := [
		["2026-12-30T20:50:00+00:00", 1798663800],
		["2026-12-30T20:50:00.123456+00:00", 1798663800],
		["2026-12-30T20:50:00Z", 1798663800],
		["2026-12-30T21:50:00.5+01:00", 1798663800],
		["2026-12-30T15:50:00-05:00", 1798663800],
		["2026-12-30", 0],
		["not a time", 0],
		["", 0],
	]
	for c in cases:
		var keel := Keel.new()
		keel.grant({"expires_at": c[0]})
		var b := _begin(t)
		var r := await _complete(keel, b, _return(b))
		t.ok(r.ok, "%s: signed in" % c[0])
		if r.ok:
			t.eq(r.value.expires_at, c[0], "%s: as served" % c[0])
			t.eq(r.value.expires_at_unix, c[1], "%s: as a Unix time" % c[0])
	for drop in [true, false]:
		var keel := Keel.new()
		if drop:
			keel.grant({}, ["expires_at"])
		else:
			keel.grant({"expires_at": 5})
		var b := _begin(t)
		var r := await _complete(keel, b, _return(b))
		if r.ok:
			t.eq(r.value.expires_at, "", "absent or not a string: none")
			t.eq(r.value.expires_at_unix, 0, "none: 0")
			t.ok(not r.value.is_expired(9999999999), "a token with no end never reads as ended")
	t.done()

func test_is_expired_compares_the_end_with_the_clock(t) -> void:
	var v := OWSignIn.Result.new()
	v.expires_at_unix = 1798663800
	t.ok(not v.is_expired(1798663799), "a second before")
	t.ok(v.is_expired(1798663800), "at the end")
	t.ok(v.is_expired(1798663801), "after")
	t.done()

func test_a_token_id_absent_is_null(t) -> void:
	var keel := Keel.new()
	keel.grant({}, ["token_id"])
	var b := _begin(t)
	var r := await _complete(keel, b, _return(b))
	t.ok(r.ok, "signed in")
	if r.ok:
		t.eq(r.value.token_id, null, "null")
	t.done()

func test_a_return_with_another_state_leaves_the_sign_in_pending(t) -> void:
	var keel := Keel.new()
	keel.grant()
	var b := _begin(t)
	var forged := await _complete(keel, b, REDIRECT + "?code=c9&state=another")
	t.eq(_error(forged).reason if forged.error else "", OWSignIn.STATE_MISMATCH, "refused")
	t.ok(b.pending, "still pending: a forged return does not end a sign-in in flight")
	t.eq(keel.calls.size(), 0, "nothing sent")
	var none := await _complete(keel, b, REDIRECT + "?code=c9")
	t.eq(_error(none).reason if none.error else "", OWSignIn.STATE_MISMATCH, "no state: refused")
	t.ok(b.pending, "still pending")
	var real := await _complete(keel, b, _return(b))
	t.ok(real.ok, "the real return then signs in")
	t.eq(keel.calls.size(), 1, "one exchange")
	var spent := await _complete(keel, b, _return(b))
	t.eq(_error(spent).reason if spent.error else "", OWSignIn.STATE_MISMATCH, "a spent sign-in is not completed twice")
	t.eq(keel.calls.size(), 1, "still one exchange")
	t.done()

func test_the_page_is_compared_exactly(t) -> void:
	for wrong in ["http://127.0.0.1:49153/signin/callback", "http://127.0.0.1:49152/signin/other",
			"http://127.0.0.1:49152/signin/callback/", "https://127.0.0.1:49152/signin/callback"]:
		var keel := Keel.new()
		keel.grant()
		var b := _begin(t)
		var r := await _complete(keel, b, wrong + "?code=c1&state=" + b.state)
		t.eq(_error(r).reason if r.error else "", OWSignIn.STATE_MISMATCH, "%s: refused" % wrong)
		t.ok(not b.pending, "%s: this sign-in's state came back, so it is spent" % wrong)
		t.eq(keel.calls.size(), 0, "%s: nothing sent" % wrong)
	t.done()

func test_keels_cancel_is_cancelled_and_sends_nothing(t) -> void:
	var keel := Keel.new()
	keel.grant()
	var b := _begin(t)
	var r := await _complete(keel, b, REDIRECT + "?error=access_denied&state=" + b.state)
	t.eq(_error(r).reason if r.error else "", OWSignIn.CANCELLED, "cancelled")
	t.ok(not b.pending, "the sign-in has ended")
	var other := _begin(t)
	var failed := await _complete(keel, other, REDIRECT + "?error=server_error&state=" + other.state)
	t.eq(_error(failed).reason if failed.error else "", OWSignIn.FAILED, "another error: failed")
	t.eq(failed.error.code if failed.error else "", "server_error", "its code kept")
	t.eq(keel.calls.size(), 0, "nothing sent")
	t.done()

func test_keels_refusals_each_have_their_reason(t) -> void:
	var cases := [
		[400, "{\"error\":{\"code\":\"invalid_grant\",\"message\":\"The code is used.\"}}", {}, OWSignIn.INVALID_GRANT, OWApiError.API],
		[429, "{\"error\":{\"code\":\"rate_limited\"}}", {"retry-after": "120"}, OWSignIn.RATE_LIMITED, OWApiError.API],
		[500, "oops", {}, OWSignIn.FAILED, OWApiError.API],
		[422, "{\"error\":{\"code\":\"invalid_request\",\"param\":\"ai_uses\"}}", {}, OWSignIn.FAILED, OWApiError.API],
		[200, "{\"token_type\":\"bearer\"}", {}, OWSignIn.FAILED, OWApiError.ANSWER],
	]
	for c in cases:
		var keel := Keel.new()
		keel.route("POST", "/auth/token", c[0], c[1], c[2])
		var b := _begin(t)
		var r := await _complete(keel, b, _return(b))
		var e := _error(r)
		t.ok(e != null, "%d: refused" % c[0])
		if e != null:
			t.eq(e.reason, c[3], "%d: reason" % c[0])
			t.eq(e.kind, c[4], "%d: kind" % c[0])
			t.eq(e.status, c[0], "%d: status" % c[0])
			t.eq(e.raw_body, "", "%d: no body kept" % c[0])
			if c[0] == 429:
				t.eq(e.retry_after, 120, "Retry-After")
			if c[0] == 422:
				t.eq(e.param, "ai_uses", "the field keel named")
		t.eq(r.response, null, "%d: no response kept" % c[0])
	var keel := Keel.new()
	keel.route_fail("POST", "/auth/token", "cannot connect")
	var b := _begin(t)
	var r := await _complete(keel, b, _return(b))
	t.eq(_error(r).reason if r.error else "", OWSignIn.OFFLINE, "no answer: offline")
	t.eq(r.error.kind if r.error else "", OWApiError.TRANSPORT, "kind")
	t.done()

func test_neither_the_code_nor_the_verifier_nor_the_token_reaches_a_printed_form(t) -> void:
	var b := _begin(t)
	if b == null:
		t.done()
		return
	var code := "c-secret-code"
	var said := "Code %s with %s and %s is no good." % [code, b.verifier, Keel.TOKEN]
	var keel := Keel.new()
	keel.route("POST", "/auth/token", 400, JSON.stringify({"error": {"code": "invalid_grant", "message": said, "param": code}}))
	var r := await _complete(keel, b, _return(b, code))
	var e := _error(r)
	t.ok(e != null, "refused")
	if e != null:
		for secret in [code, b.verifier, Keel.TOKEN]:
			for shown in [str(e), e.message, e.code, e.param, e.raw_body, str([e]), str({"e": e})]:
				t.ok(not shown.contains(secret), "no secret in %s" % shown)
	t.eq(r.response, null, "no response kept")
	var ok_keel := Keel.new()
	ok_keel.grant()
	var b2 := _begin(t)
	var ok := await _complete(ok_keel, b2, _return(b2))
	if ok.ok:
		for shown in [str(ok.value), str([ok.value]), str({"r": ok.value})]:
			t.ok(not shown.contains(Keel.TOKEN) and not shown.contains("ow_a_"), "no token, nor its start, in %s" % shown)
		t.ok(str(ok.value).contains("ann"), "it says whose it is: %s" % str(ok.value))
	t.done()

func test_layer_a_answers_the_scope_granted(t) -> void:
	for c in [[null, OWSignIn.READ_SCOPE], ["world:read", OWSignIn.READ_SCOPE], ["world:write", null]]:
		var keel := Keel.new()
		if c[0] == null:
			keel.grant({}, ["scope"])
		else:
			keel.grant({"scope": c[0]})
		var b := _begin(t, OWSignIn.READ_SCOPE)
		var r := await _complete(keel, b, _return(b))
		t.ok(r.ok, "%s: layer A takes the answer" % [c[0]])
		if r.ok:
			t.eq(r.value.scope, null if c[0] == null else c[1], "%s: the scope granted" % [c[0]])
		t.eq(keel.calls.size(), 1, "%s: no revoke on layer A" % [c[0]])
	t.done()

func test_the_games_policy_refuses_an_answer_that_is_not_read_only_and_ends_its_token(t) -> void:
	var keel := Keel.new()
	keel.grant({}, ["scope"])
	keel.route("DELETE", "/account/tokens/t1", 204, "")
	var b := _begin(t, OWSignIn.READ_SCOPE)
	b._require_read_only = true
	var r := await _complete(keel, b, _return(b))
	var e := _error(r)
	t.eq(e.reason if e else "", OWSignIn.NOT_READ_ONLY, "not read-only")
	t.eq(e.kind if e else "", OWApiError.ANSWER, "kind: the answer is not what this entry answers")
	t.eq(r.value, null, "no token handed back")
	t.eq(keel.calls.size(), 2, "the exchange, then one revoke")
	if keel.calls.size() == 2:
		var q: OWTransport.Request = keel.calls[1]
		t.eq(q.method, "DELETE", "method")
		t.eq(q.url, BASE + "/account/tokens/t1", "its own revoke")
		t.eq(q.headers.get("Authorization"), "Bearer " + Keel.TOKEN, "the token as its own bearer")
	if e:
		t.ok(e.message.contains("The game did not take it") and e.message.contains("asked OnlyWorlds to end it"),
			"the words say what is known: %s" % e.message)
		t.ok(not str(e).contains(Keel.TOKEN), "no token in it")
	var other := Keel.new()
	other.grant({"scope": "world:write"})
	other.route("DELETE", "/account/tokens/t1", 204, "")
	var b2 := _begin(t, OWSignIn.READ_SCOPE)
	b2._require_read_only = true
	var r2 := await _complete(other, b2, _return(b2))
	t.eq(_error(r2).reason if r2.error else "", OWSignIn.NOT_READ_ONLY, "another scope: the same")
	t.done()

func test_with_no_token_id_nothing_is_revoked(t) -> void:
	var keel := Keel.new()
	keel.grant({}, ["scope", "token_id"])
	var b := _begin(t, OWSignIn.READ_SCOPE)
	b._require_read_only = true
	var r := await _complete(keel, b, _return(b))
	var e := _error(r)
	t.eq(e.reason if e else "", OWSignIn.NOT_READ_ONLY, "not read-only")
	t.eq(keel.calls.size(), 1, "no revoke tried")
	if e:
		t.ok(e.message.contains("could not end it"), "the words say the game could not end it: %s" % e.message)
		t.ok(not e.message.contains("asked OnlyWorlds"), "and never claim it did")
	t.done()

func test_a_revoke_that_fails_or_stalls_changes_nothing(t) -> void:
	for how in ["500", "transport", "held"]:
		var keel := Keel.new()
		keel.grant({}, ["scope"])
		match how:
			"500": keel.route("DELETE", "/account/tokens/t1", 500, "{\"error\":{\"message\":\"ow_a_new\"}}")
			"transport": keel.route_fail("DELETE", "/account/tokens/t1", "connection reset")
			"held": keel.route_held("DELETE", "/account/tokens/t1", 204, "")
		var b := _begin(t, OWSignIn.READ_SCOPE)
		b._require_read_only = true
		var t0 := Time.get_ticks_msec()
		var r := await _complete(keel, b, _return(b), {"_test_revoke_ms": 200})
		var ms := Time.get_ticks_msec() - t0
		var e := _error(r)
		t.eq(e.reason if e else "", OWSignIn.NOT_READ_ONLY, "%s: not read-only, whatever the revoke did" % how)
		t.eq(keel.sent("DELETE", "/account/tokens/t1").size(), 1, "%s: one revoke, no retry" % how)
		t.ok(ms < 3000, "%s: within the deadline (%d ms)" % [how, ms])
		if e:
			t.ok(not str(e).contains(Keel.TOKEN), "%s: no token in it" % how)
	t.done()

func test_complete_refuses_without_a_pending_sign_in_or_an_address(t) -> void:
	var keel := Keel.new()
	keel.grant()
	var r := await _complete(keel, null, "http://127.0.0.1:1/x?code=c&state=s")
	t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "no pending sign-in")
	var b := _begin(t)
	var empty := await _complete(keel, b, "")
	t.eq(empty.error.kind if empty.error else "", OWApiError.REFUSED, "no address")
	t.ok(b.pending, "still pending")
	t.eq(keel.calls.size(), 0, "nothing sent")
	t.done()

func test_the_games_entry_is_keels_live_one(t) -> void:
	t.eq(OWSignIn.GAMES_CLIENT_ID, "worlds-only-games", "the games' client id")
	t.eq(OWSignIn.GAMES_RETURN_PATH, "/signin/callback", "the games' return path")
	t.eq(OWSignIn.READ_SCOPE, "world:read", "the scope")
	t.done()

func test_needs_sign_in_is_a_token_that_is_over(t) -> void:
	var cases := [
		[401, "{\"error\":{\"code\":\"key_revoked\"}}", true],
		[401, "{\"error\":{\"code\":\"invalid_credentials\"}}", true],
		[401, "{\"error\":{\"code\":\"world_gone\"}}", false],
		[403, "{\"error\":{\"code\":\"permission_error\"}}", false],
		[401, "", false],
		[403, "{\"error\":{\"code\":\"key_revoked\"}}", false],
	]
	for c in cases:
		t.eq(OWApiError.from_response(c[0], c[1], {}).needs_sign_in(), c[2], "%d %s" % [c[0], c[1]])
	t.done()
