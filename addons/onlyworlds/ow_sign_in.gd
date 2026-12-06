class_name OWSignIn
extends RefCounted
## Sign in with OnlyWorlds from a game: the person presses Sign in, their browser opens on onlyworlds.com, they press
## Continue, and the game holds a token that reads their worlds (the list of them, a world, its elements) for 30 days.
## The token writes nothing; writing stays a key's (an agent seat's invite, or a key and PIN the person gives).
##
## [codeblock]
## # On the person's own press of a Sign in button, never on a timer, a 401 or the game's start:
## var r := await OWSignIn.sign_in({"on_listening": func(url): show_fallback_address(url)})
## if r.ok:
##     var signed: OWSignIn.Result = r.value          # keep signed.token and signed.token_id: the SDK keeps nothing
##     print("Signed in as ", signed.account.username)
##     var me := OWClient.new({"api_key": signed.token})
##     var worlds := await me.list_account_worlds()    # rows: id, name, role
##     var reader := OWClient.new({"api_key": signed.token, "world": worlds.value[0].id})
## elif r.error.reason == OWSignIn.CANCELLED:
##     show("Sign-in cancelled. Nothing was shared.")
## [/codeblock]
##
## [method sign_in] does the whole desktop sign-in: it listens on 127.0.0.1 (never another interface) on a port the
## system picks, opens the browser on the games' entry ([constant GAMES_CLIENT_ID]) with
## [code]scope=world:read[/code], takes the browser's return on that port, and exchanges the code once. The person's
## page names no game: OnlyWorlds cannot tell which game is asking, so the browser must open only on the person's own
## press. The token ends 720 hours after the sign-in ([member Result.expires_at]) and is not refreshed: offer the
## sign-in again ([method Result.is_expired] before using a kept token, [method OWApiError.needs_sign_in] on a reply).
## Revoke it on sign-out ([method OWClient.revoke_account_token] with [member Result.token_id]), or tokens named
## "A game" pile up on the person's account page.
##
## [method begin] and [method complete] are the two calls under it, the Unity and TypeScript SDKs' own: begin sends
## nothing, complete exchanges a return's code. They take any registered return address, for a tool with an entry of
## its own. Every call answers an [OWClient.Reply]: [member OWClient.Reply.value] on success, else a [SignInError] whose
## [member SignInError.reason] is one of this class's reason words. A token, a code or a PKCE verifier is never in an
## error, a printed form ([code]str()[/code]) or a log; the reply carries no transport response, since the exchange's
## body is the token.
##
## [method sign_in] waits on the [SceneTree]'s frames, so it needs one running: inside a SceneTree script's
## [code]_init[/code], await one [signal SceneTree.process_frame] first. It answers [constant NO_LISTENER] at once on the
## web, Android and iOS, where a game cannot take the browser's return this way.

## The games' entry on onlyworlds.com: one client id for every game made with the engine packages.
const GAMES_CLIENT_ID := "worlds-only-games"
## The games' return path, on 127.0.0.1 and any port.
const GAMES_RETURN_PATH := "/signin/callback"
## The one scope there is: a read-only token. The games' sign-in always asks it.
const READ_SCOPE := "world:read"
## How long [method sign_in] waits for the browser's return, in seconds.
const DEFAULT_TIMEOUT_SEC := 300
## The page the browser shows after a return with a code. It is served before the exchange answers, so it says nothing
## of success: the game says that.
const RETURN_PAGE_DONE := ("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><title>OnlyWorlds</title></head>"
	+ "<body><p>Back to the game: you can close this tab.</p></body></html>")
## The page the browser shows after the person pressed Cancel.
const RETURN_PAGE_CANCELLED := ("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><title>OnlyWorlds</title>"
	+ "</head><body><p>Sign-in cancelled. Nothing was shared. You can close this tab.</p></body></html>")

## The person pressed Cancel on onlyworlds.com. Nothing was shared; put them back where they were.
const CANCELLED := "cancelled"
## [method complete]: no sign-in pending, a return with another state or none, or another page than its return
## address. A return with another state leaves the sign-in pending.
const STATE_MISMATCH := "state_mismatch"
## The server's 400: the code was used, expired (it lives 60 seconds), or made for another client. Start again.
const INVALID_GRANT := "invalid_grant"
## Too many sign-ins from this address; [member OWApiError.retry_after] when the server sent it.
const RATE_LIMITED := "rate_limited"
## onlyworlds.com was not reached.
const OFFLINE := "offline"
## Anything else: a refused call (kind [constant OWApiError.REFUSED]), an answer the server gave, or a sign-in that could not
## be made safe.
const FAILED := "failed"
## [method sign_in]: no return came within the timeout.
const TIMED_OUT := "timed_out"
## [method sign_in]: the game called [method Session.stop].
const STOPPED := "stopped"
## [method sign_in]: this platform cannot take the browser's return here (the web, Android, iOS), or the port named
## is taken.
const NO_LISTENER := "no_listener"
## [method sign_in]: the browser could not be opened and no [code]on_listening[/code] was given to show the address.
const NO_BROWSER := "no_browser"
## [method sign_in]: onlyworlds.com answered a token that is not read-only. The game did not take it.
const NOT_READ_ONLY := "not_read_only"

const _ADDRESS := "127.0.0.1"
const _SIGN_IN_KEYS := ["port", "timeout_sec", "on_listening", "on_started", "on_browser_failed",
	"open_url", "transport", "base_url", "_test_random", "_test_tree", "_test_head_ms", "_test_revoke_ms"]
const _BEGIN_KEYS := ["scope", "base_url", "_test_random"]
const _COMPLETE_KEYS := ["transport", "base_url", "_test_revoke_ms"]
## The longest request head the listener reads, in bytes.
const _MAX_HEAD_BYTES := 8192
## How long a connection may take to send its request head, in milliseconds.
const _HEAD_MS := 10000
## The most connections served at once; more wait, unaccepted, until one is done.
const _MAX_CONNECTIONS := 16
## How long the revoke of a token that is not read-only is waited for, in milliseconds. A revoke past it is left to
## the token's own end.
const _REVOKE_MS := 10000
## The most bytes read past an answer before closing, so closing does not reset the connection before the answer.
const _DRAIN_BYTES := 65536
const _DRAIN_MS := 200
const _HEADER_OK := ("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\n"
	+ "Cache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n")
const _NOT_FOUND := "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"

static var _time: RegEx

## The account a sign-in's token belongs to.
class Account:
	var id := ""
	## The account's username, from the exchange's answer: the name to greet the person by. Empty when none was sent.
	var username := ""

	func _to_string() -> String:
		return "OWSignIn.Account(%s)" % username

## A sign-in begun with [method OWSignIn.begin] and not yet completed: open [member url] in the browser, keep this
## until the return reaches the game, then hand both to [method OWSignIn.complete]. [member verifier] is a secret:
## never log it, store it or pass the record to [code]var_to_str[/code], which prints every member.
class Begun:
	## The authorize address on the site, carrying the PKCE challenge, never the verifier.
	var url := ""
	## The state the return must carry back, 32 random bytes in base64url.
	var state := ""
	var client_id := ""
	## The return address, as given.
	var redirect_uri := ""
	## The PKCE verifier, 32 random bytes in base64url. A secret.
	var verifier := ""
	## True until a return carries this sign-in's state; a return with another state leaves it pending.
	var pending := true
	## The scope asked, [constant OWSignIn.READ_SCOPE] or null.
	var scope: Variant = null
	# Set by sign_in only: complete then refuses an answer that is not read-only, and ends its token.
	var _require_read_only := false

	func _to_string() -> String:
		return "OWSignIn.Begun(%s, %s, %s)" % [client_id, redirect_uri, "pending" if pending else "spent"]

## A sign-in's answer: the account token, shown only here. Keep [member token] as you keep a password: the SDK writes
## none, and its printed form ([code]str()[/code]) leaves it out, but [code]var_to_str[/code] prints every member, the
## token included: never serialise a Result whole.
class Result:
	## An [code]ow_a_[/code] account token. Use it as [code]api_key[/code] on an [OWClient].
	var token := ""
	## The token's id, for its revoke on sign-out ([method OWClient.revoke_account_token]); null when the server sent none.
	var token_id: Variant = null
	## [code]bearer[/code].
	var token_type := "bearer"
	## When the token stops working, ISO 8601 as served; "" when the server sent none.
	var expires_at := ""
	## [member expires_at] as Unix seconds, its offset honoured; 0 when none or unreadable.
	var expires_at_unix := 0
	var account: Account = null
	## [constant OWSignIn.READ_SCOPE] when the server granted a read-only token, else null. Always set by [method OWSignIn.sign_in].
	var scope: Variant = null

	## True once [param now_unix] (Unix seconds, [code]int(Time.get_unix_time_from_system())[/code]) has reached
	## [member expires_at_unix]: offer the sign-in again instead of sending. False when there is no end. No margin is
	## built in: pass [code]now + margin[/code] for one.
	func is_expired(now_unix: int) -> bool:
		return expires_at_unix > 0 and now_unix >= expires_at_unix

	func _to_string() -> String:
		var who := account.username if account != null else ""
		return "OWSignIn.Result(%s, until %s)" % [who, expires_at if expires_at != "" else "no end"]

## A refused or ended sign-in: [member reason] is one of [OWSignIn]'s reason words, the one to branch on. Beside it,
## what [OWApiError] carries: [member OWApiError.status] and [member OWApiError.code] when the server answered,
## [member OWApiError.retry_after] for [constant OWSignIn.RATE_LIMITED]. It holds no body ([member OWApiError.raw_body]
## is empty), and no token, code or verifier in any member or its message.
class SignInError extends OWApiError:
	var reason := ""

	func _to_string() -> String:
		var text := "OnlyWorlds sign-in %s" % reason
		if status != 0:
			text += " (%d)" % status
		if code != "" and code != reason:
			text += " [%s]" % code
		return text + (": " + message if message != "" else "")

## A sign-in in progress, handed to [code]on_started[/code]: [method stop] ends it (a Cancel button).
class Session:
	signal _done
	## The authorize address the browser was sent to, "" until the sign-in has begun.
	var url := ""
	var _server: TCPServer
	var _tree: SceneTree
	var _port := 0
	var _return_path := ""
	var _expected := ""
	var _peers: Array = []
	var _begun: Begun
	var _where := {}
	var _head_ms := _HEAD_MS
	var _deadline := 0
	var _claimed := false
	var _finished := false
	var _stop_asked := false
	var _outcome: OWClient.Reply

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			for p in _peers:
				p.peer.disconnect_from_host()
			if _server != null:
				_server.stop()

	## The port the listener holds; 0 once it has closed (at the return, or at the end).
	func get_port() -> int:
		return _port if _server != null else 0

	## Ends the sign-in at once as [constant OWSignIn.STOPPED]. When the browser's return has already arrived, the
	## exchange already sent answers later; a token it carries is sent one revoke, as its own bearer, and is never
	## handed back. A second call, or one after the end, does nothing.
	func stop() -> void:
		_stop_asked = true
		_finish(OWSignIn._failure(STOPPED, "The sign-in was stopped by the game."))

	func _finish(r: OWClient.Reply) -> void:
		if _finished:
			return
		_finished = true
		_outcome = r
		_close_server()
		for p in _peers.duplicate():
			if not p.draining:
				p.peer.disconnect_from_host()
				_peers.erase(p)
		if _peers.is_empty():
			_unhook()
		_done.emit()

	func _close_server() -> void:
		if _server != null:
			_server.stop()
			_server = null

	func _unhook() -> void:
		if _tree != null and _tree.process_frame.is_connected(_poll):
			_tree.process_frame.disconnect(_poll)

	func _poll() -> void:
		var now := Time.get_ticks_msec()
		if _server != null:
			while _peers.size() < _MAX_CONNECTIONS and _server != null and _server.is_connection_available():
				var p := _Peer.new()
				p.peer = _server.take_connection()
				p.peer.set_no_delay(true)
				p.deadline = now + _head_ms
				_peers.append(p)
		for p in _peers.duplicate():
			if not _peers.has(p):
				continue
			if p.draining:
				if _drain(p, now):
					p.peer.disconnect_from_host()
					_peers.erase(p)
				continue
			if _finished:
				continue
			var head = _read_head(p, now)
			if head == null:
				continue
			if head is bool:   # dropped: too long, too slow, or gone
				p.peer.disconnect_from_host()
				_peers.erase(p)
				continue
			var target := _right_target(head)
			if target == "" or _claimed:
				_answer(p, _NOT_FOUND.to_utf8_buffer(), now)
				continue
			_claim(p, target, now)
		if _finished:
			if _peers.is_empty():
				_unhook()
			return
		if not _claimed and _deadline > 0 and now >= _deadline:
			_finish(OWSignIn._failure(TIMED_OUT, "No return came from the browser in time: the sign-in was not finished."))

	# The request head once whole (a PackedByteArray), true when the connection is to be dropped unanswered, or null
	# while it is still coming. Reads only what has arrived.
	func _read_head(p: _Peer, now: int) -> Variant:
		if p.peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
			return true
		var n := p.peer.get_available_bytes()
		if n > 0:
			var from := maxi(0, p.got.size() - 3)
			var r: Array = p.peer.get_partial_data(mini(n, _MAX_HEAD_BYTES + 1 - p.got.size()))
			if r[0] != OK:
				return true
			p.got.append_array(r[1])
			var end := OWSignIn._find_end(p.got, from)
			if end >= 0:
				return p.got.slice(0, end)
			if p.got.size() > _MAX_HEAD_BYTES:
				return true
		if now >= p.deadline:
			return true
		return null

	# The request's target when it is the right request (GET, the exact path, Host exactly 127.0.0.1:<port>, the
	# expected state), else "".
	func _right_target(head: PackedByteArray) -> String:
		if _expected == "":
			return ""
		var lines := head.get_string_from_utf8().split("\r\n")
		var first := lines[0].split(" ")
		if first.size() != 3 or first[0] != "GET" or not (first[2] == "HTTP/1.1" or first[2] == "HTTP/1.0"):
			return ""
		var target := first[1]
		if target.get_slice("?", 0) != _return_path or target.contains("#"):
			return ""
		var hosts := 0
		for i in range(1, lines.size()):
			var colon := lines[i].find(":")
			if colon <= 0:
				return ""
			if lines[i].substr(0, colon).strip_edges().nocasecmp_to("host") == 0:
				hosts += 1
				if lines[i].substr(colon + 1).strip_edges() != "%s:%d" % [_ADDRESS, _port]:
					return ""
		if hosts != 1:
			return ""
		if OWSignIn._query_value(target, "state") != _expected:
			return ""
		return target

	func _claim(p: _Peer, target: String, now: int) -> void:
		_claimed = true
		_close_server()
		var cancelled := OWSignIn._query_value(target, "code") == "" and OWSignIn._query_value(target, "error") == "access_denied"
		var page := (RETURN_PAGE_CANCELLED if cancelled else RETURN_PAGE_DONE).to_utf8_buffer()
		var answer := (_HEADER_OK % page.size()).to_utf8_buffer()
		answer.append_array(page)
		_answer(p, answer, now)
		# Every other connection already accepted, answered in this same poll: the same bytes to a request that is
		# right with the same state (a browser's retry), the 404 to any other whole request, and no exchange for either.
		# A head still coming (an idle connection among them) is left as it is: a later poll answers it the 404 once
		# whole, and the finish closes it unanswered, as the Unity SDK's listener does.
		for other in _peers.duplicate():
			if other == p or other.draining:
				continue
			var head = _read_head(other, now)
			if head is PackedByteArray and _right_target(head) != "":
				_answer(other, answer, now)
			elif head is PackedByteArray:
				_answer(other, _NOT_FOUND.to_utf8_buffer(), now)
			elif head is bool and head:
				other.peer.disconnect_from_host()
				_peers.erase(other)
		_exchange("http://%s:%d%s" % [_ADDRESS, _port, target])

	# The claim cleared the timer; a stop may still end the sign-in while this is in flight. The server's late answer is then
	# not dropped with its token alive: one revoke, the token as its own bearer, never read back.
	func _exchange(url: String) -> void:
		var r: OWClient.Reply = await OWSignIn._complete(_begun, url, _where, self)
		if _finished:
			if r.ok and r.value.token_id is String:
				var client := OWClient.new({"api_key": r.value.token, "base_url": OWSignIn._base(_where),
					"transport": _where.get("transport")})
				OWSignIn._revoke_into({"done": false}, client, r.value.token_id)
			return
		_finish(r)

	func _answer(p: _Peer, bytes: PackedByteArray, now: int) -> void:
		p.peer.put_data(bytes)
		p.draining = true
		p.deadline = now + _DRAIN_MS

	# Reads what the sender still has in flight, briefly, then lets the connection close: closing with bytes unread
	# resets it, and the answer can be lost (OWLinkListener's rule). True when the connection is done with.
	func _drain(p: _Peer, now: int) -> bool:
		if p.peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
			return true
		if now >= p.deadline or p.drained >= _DRAIN_BYTES:
			return true
		var n := p.peer.get_available_bytes()
		var r: Array = p.peer.get_partial_data(mini(maxi(n, 1), _DRAIN_BYTES - p.drained))
		if r[0] != OK:
			return true
		p.drained += (r[1] as PackedByteArray).size()
		return false

class _Peer:
	var peer: StreamPeerTCP
	var got := PackedByteArray()
	var deadline := 0
	var draining := false
	var drained := 0

## The S256 code challenge of a PKCE verifier (RFC 7636 section 4.2): base64url of its SHA-256.
static func pkce_challenge(verifier: String) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(verifier.to_utf8_buffer())
	return base64url(h.finish())

## Base64url without padding (RFC 4648 section 5), as PKCE wants it.
static func base64url(bytes: PackedByteArray) -> String:
	if bytes.is_empty():
		return ""
	return Marshalls.raw_to_base64(bytes).replace("=", "").replace("+", "-").replace("/", "_")

## Begin a sign-in, sending nothing: a fresh state and PKCE verifier (32 bytes each from the system's cryptographic
## source), and the authorize address on the site to open in the browser. Answers an [OWSignIn.Begun]. [param client_id]
## is the client's id in onlyworlds.com's registry; [param redirect_uri] its return address, exactly: an https address,
## a loopback one with the port bound ([code]http://127.0.0.1:<port>/<path>[/code] or [code]http://[::1]:<port>/<path>[/code]),
## or a custom scheme. [param options], each optional: [code]scope[/code] ([constant READ_SCOPE] for a read-only token,
## else none asked) and [code]base_url[/code] (the API root; the site is its origin). The address carries
## [code]client_id[/code], [code]redirect_uri[/code], [code]state[/code], [code]code_challenge[/code],
## [code]code_challenge_method=S256[/code] and then the scope, written as a browser's [code]URLSearchParams[/code] writes
## them. Refused, nothing sent: no client id, another scope, a return address the server cannot match
## ([code]localhost[/code], a loopback without its port, userinfo, a query, a fragment, a dot segment, a reserved
## scheme). [method sign_in] calls it for a game. Mirrors the Unity SDK's [code]SignInWithOnlyWorlds[/code] and the
## TypeScript SDK's [code]signInWithOnlyWorlds[/code].
static func begin(client_id: String, redirect_uri: String, options := {}) -> OWClient.Reply:
	var why := _check(options, _BEGIN_KEYS, "OWSignIn.begin")
	if why != "":
		return _refused(why + " Nothing was sent.")
	if client_id == "":
		return _refused("OWSignIn.begin needs client_id, the client's id in onlyworlds.com's registry. Nothing was sent.")
	var scope = options.get("scope")
	if scope != null and scope != READ_SCOPE:
		return _refused("OWSignIn.begin: scope is \"%s\" or null, got %s. Nothing was sent." % [READ_SCOPE, JSON.stringify(scope)])
	var problem := _redirect_problem(redirect_uri)
	if problem != "":
		return _refused(("OWSignIn.begin: redirect_uri %s. Pass the registered return address: https://<host>/<path>, or "
			+ "for a native app http://127.0.0.1:<port>/<path> with the port it bound, or its own scheme. Nothing was sent.")
			% problem)
	var state := _random_text(32, options)
	var verifier := _random_text(32, options)
	if state == "" or verifier == "":
		return _failure(FAILED, "The game could not make a secure sign-in: the system gave no random bytes.")
	var b := Begun.new()
	b.state = state
	b.verifier = verifier
	b.client_id = client_id
	b.redirect_uri = redirect_uri
	b.scope = scope
	b.url = (_origin(_base(options)) + "/signin/authorize?client_id=" + _form_encode(client_id)
		+ "&redirect_uri=" + _form_encode(redirect_uri) + "&state=" + _form_encode(state)
		+ "&code_challenge=" + _form_encode(pkce_challenge(verifier)) + "&code_challenge_method=S256")
	if scope != null:
		b.url += "&scope=" + _form_encode(scope)
	return OWClient.Reply.of(b)

## Finish a sign-in: check the return's [code]state[/code] against [param pending] and its page against the return
## address (scheme, host with port, path, each exactly), then trade its [code]code[/code] once at
## [code]POST /auth/token[/code] with the verifier and no credential. Answers an [OWSignIn.Result]. [param url] is the
## address the return reached. [param options], each optional: [code]transport[/code] and [code]base_url[/code].
## The body is [code]{grant_type, code, code_verifier, client_id, redirect_uri}[/code] with [code]Content-Type[/code]
## and nothing else. The sign-in is spent once a return carries its state, whatever happens next; a return with
## another state leaves it pending ([constant STATE_MISMATCH]), so a forged return does not end a sign-in in flight.
## The server's Cancel ([code]error=access_denied[/code], no code) is [constant CANCELLED]; the server's 400 [constant INVALID_GRANT];
## 429 [constant RATE_LIMITED]; no answer [constant OFFLINE]; anything else [constant FAILED]. Refused, nothing sent:
## no pending sign-in, no address. Mirrors the Unity SDK's [code]CompleteSignInAsync[/code] and the TypeScript SDK's
## [code]completeSignIn[/code], without their AI door token, which a read-only sign-in never gets.
static func complete(pending: Begun, url: String, options := {}) -> OWClient.Reply:
	var why := _check(options, _COMPLETE_KEYS, "OWSignIn.complete")
	if why != "":
		return _refused(why + " Nothing was sent.")
	return await _complete(pending, url, options, null)

## The games' sign-in, whole: listen on 127.0.0.1, begin on the games' entry with [constant READ_SCOPE], show the
## address, open the browser, take the return, exchange the code once, and check the token is read-only. Answers an
## [OWSignIn.Result]. Call it only on the person's own press of a Sign in button: the page on onlyworlds.com cannot
## tell which game asks, and tells the person to press Cancel on a sign-in they did not start.
##
## [param options], each optional:
## [code]on_listening[/code] ([code]func(url)[/code]: the address, before the browser opens; show it as "If no browser
## opened, open this address"), [code]on_browser_failed[/code] ([code]func()[/code]: the browser could not be opened;
## the same sign-in goes on waiting for the address opened by hand), [code]on_started[/code]
## ([code]func(session)[/code]: an [OWSignIn.Session], whose [method Session.stop] is a Cancel button; it may be a
## coroutine), [code]timeout_sec[/code] (1 to 1800, [constant DEFAULT_TIMEOUT_SEC] by default), [code]port[/code] (0,
## the default, lets the system pick), [code]open_url[/code] ([code]func(url) -> Error[/code], [method OS.shell_open] by
## default), [code]transport[/code] and [code]base_url[/code]. It always signs in on the games' entry,
## [constant GAMES_CLIENT_ID] returning to [constant GAMES_RETURN_PATH]; a tool with an entry of its own uses
## [method begin] and [method complete].
##
## Ends once: a [Result], or a [SignInError] whose reason is [constant CANCELLED], [constant TIMED_OUT],
## [constant STOPPED], [constant NO_LISTENER], [constant NO_BROWSER], [constant NOT_READ_ONLY], [constant INVALID_GRANT],
## [constant RATE_LIMITED], [constant OFFLINE], [constant STATE_MISMATCH] or [constant FAILED]. With no
## [code]on_listening[/code], a browser that cannot be opened ends it as [constant NO_BROWSER]. An answer that is not
## read-only is refused as [constant NOT_READ_ONLY] and its token sent one revoke, waited for 10 seconds at most.
static func sign_in(options := {}) -> OWClient.Reply:
	var why := _check(options, _SIGN_IN_KEYS, "OWSignIn.sign_in")
	if why == "":
		why = _sign_in_why(options)
	if why != "":
		return _refused(why + " Nothing was bound, opened or sent.")
	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		return _failure(NO_LISTENER, ("Sign in with OnlyWorlds for games needs a listener on this device, which a game on "
			+ "the web, Android or iOS cannot hold. Nothing was opened."))
	var tree = options["_test_tree"] if options.has("_test_tree") else Engine.get_main_loop()
	if not (tree is SceneTree):
		return _refused(("OWSignIn.sign_in waits on a running SceneTree's frames, and there is none: inside a SceneTree "
			+ "script's _init, await one process_frame first. Nothing was bound, opened or sent."))
	var client_id := GAMES_CLIENT_ID
	var path := GAMES_RETURN_PATH
	var port: int = options["port"] if options.get("port") != null else 0
	var timeout = options["timeout_sec"] if options.get("timeout_sec") != null else DEFAULT_TIMEOUT_SEC

	var server := TCPServer.new()
	var err := server.listen(port, _ADDRESS)
	if err != OK:
		server.stop()
		return _failure(NO_LISTENER, ("The game could not listen on %s:%d for the browser's return%s. Nothing was opened.")
			% [_ADDRESS, port, ": another program holds the port" if err == ERR_ALREADY_IN_USE else ""])
	var s := Session.new()
	s._server = server
	s._tree = tree
	s._port = server.get_local_port()
	s._return_path = path
	s._where = {"transport": options.get("transport"), "base_url": options.get("base_url"),
		"_test_revoke_ms": options.get("_test_revoke_ms")}
	if options.get("_test_head_ms") != null:
		s._head_ms = options["_test_head_ms"]
	s._tree.process_frame.connect(s._poll)
	var started := _callable(options, "on_started")
	if started.is_valid():
		await started.call(s)   # until the state is expected, every request is a 404
	if s._finished:
		return s._outcome

	var begun_r := begin(client_id, "http://%s:%d%s" % [_ADDRESS, s._port, path],
		{"scope": READ_SCOPE, "base_url": options.get("base_url"), "_test_random": options.get("_test_random")})
	if not begun_r.ok:
		s._finish(begun_r)
		return s._outcome
	s._begun = begun_r.value
	s._begun._require_read_only = true
	s.url = s._begun.url
	s._expected = s._begun.state
	s._deadline = Time.get_ticks_msec() + int(float(timeout) * 1000.0)

	var listening := _callable(options, "on_listening")
	if listening.is_valid():
		listening.call(s.url)
	if s._finished:
		return s._outcome
	var opener := _callable(options, "open_url")
	if not opener.is_valid():
		opener = func(u: String) -> int: return OS.shell_open(u)
	var launched = opener.call(s.url)
	if not s._finished and not (launched is int and launched == OK):
		if listening.is_valid():
			var told := _callable(options, "on_browser_failed")
			if told.is_valid():
				told.call()
		else:
			s._finish(_failure(NO_BROWSER, ("The browser could not be opened, and the game showed no address to open by "
				+ "hand: the sign-in has ended.")))
	if not s._finished:
		await s._done
	return s._outcome

# -- Under the calls ------------------------------------------------------------------------------------------------------

static func _complete(pending: Begun, url: String, options: Dictionary, session: Session) -> OWClient.Reply:
	if pending == null:
		return _refused("OWSignIn.complete needs the pending sign-in OWSignIn.begin answered. Nothing was sent.")
	if url == "":
		return _refused("OWSignIn.complete needs the address the return reached. Nothing was sent.")
	if not pending.pending or pending.state == "" or pending.verifier == "" or pending.redirect_uri == "" or pending.client_id == "":
		return _failure(STATE_MISMATCH, "No sign-in is pending here: start again from the Sign in button.")
	var code := _query_value(url, "code")
	if _query_value(url, "state") != pending.state:
		return _failure(STATE_MISMATCH, "This page was not reached from the sign-in that was started here: start again.")
	pending.pending = false
	if not _same_page(url, pending.redirect_uri):
		return _failure(STATE_MISMATCH, "This page is not the return address the sign-in was started with.")
	var returned := _query_value(url, "error")
	if code == "" and _has_query(url, "error"):
		if returned == "access_denied":
			return _failure(CANCELLED, "The sign-in was cancelled on onlyworlds.com: nothing was shared.")
		var e := _error(FAILED, "The sign-in came back without signing in.")
		e.code = returned if not returned.contains(pending.verifier) else ""
		return OWClient.Reply.failed(e)
	if code == "":
		return _failure(STATE_MISMATCH, "This page was not reached from the sign-in that was started here: start again.")
	return await _exchange(pending, code, options, session)

static func _exchange(pending: Begun, code: String, options: Dictionary, session: Session) -> OWClient.Reply:
	var transport: OWTransport = options["transport"] if options.get("transport") != null else OWHttpTransport.new()
	var base := _base(options)
	var body := OWClient._compact({"grant_type": "authorization_code", "code": code, "code_verifier": pending.verifier,
		"client_id": pending.client_id, "redirect_uri": pending.redirect_uri})
	var response: OWTransport.Response = await transport.send(OWTransport.Request.make("POST", base + "/auth/token",
		{"Content-Type": "application/json"}, body))
	if response == null or response.failure != "":
		var off := _error(OFFLINE, "OnlyWorlds could not be reached: signing in needs a connection.")
		off.kind = OWApiError.TRANSPORT
		return OWClient.Reply.failed(off)
	var secrets := [code, pending.verifier]
	var json := JSON.new()
	var answer = json.data if json.parse(response.body) == OK and json.data is Dictionary else {}
	var token = answer.get("token")
	if token is String and token != "":
		secrets.append(token)
	var err = answer.get("error")
	var said := _clean(err.get("message") if err is Dictionary else null, secrets)
	var e := _error(FAILED, "")
	e.kind = OWApiError.API
	e.status = response.status
	e.code = _clean(err.get("code") if err is Dictionary else null, secrets)
	e.param = _clean(err.get("param") if err is Dictionary else null, secrets)
	if response.status == 429:
		e.reason = RATE_LIMITED
		e.message = said if said != "" else "Too many sign-ins from this network. Wait a while, then try again."
		e.retry_after = OWApiError.parse_retry_after(response.header("Retry-After"), int(Time.get_unix_time_from_system()))
		return OWClient.Reply.failed(e)
	if response.status == 400 and e.code == "invalid_grant":
		e.reason = INVALID_GRANT
		e.message = said if said != "" else "The sign-in code could not be exchanged: it was used, expired, or made for another tool. Start again."
		return OWClient.Reply.failed(e)
	var account = answer.get("account")
	if not response.is_success() or not (token is String) or token == "" or not (account is Dictionary) or not (account.get("id") is String):
		if response.is_success():
			e.kind = OWApiError.ANSWER
		e.message = said if said != "" else "Signing in did not work (%d)." % response.status
		return OWClient.Reply.failed(e)

	var v := Result.new()
	v.token = token
	v.token_id = answer["token_id"] if answer.get("token_id") is String and answer["token_id"] != "" else null
	v.token_type = "bearer"
	v.expires_at = answer["expires_at"] if answer.get("expires_at") is String else ""
	v.expires_at_unix = _unix_of(v.expires_at)
	v.account = Account.new()
	v.account.id = account["id"]
	v.account.username = account["username"] if account.get("username") is String else ""
	v.scope = READ_SCOPE if answer.get("scope") == READ_SCOPE else null
	if pending._require_read_only and v.scope != READ_SCOPE:
		return await _not_read_only(v, options, session)
	return OWClient.Reply.of(v)

## The games' check failed: one bounded, best-effort revoke of the token as its own bearer, then not_read_only
## whatever it did. Nothing it answers is read; nothing token-bearing leaves.
static func _not_read_only(v: Result, options: Dictionary, session: Session) -> OWClient.Reply:
	var words := "OnlyWorlds answered a sign-in that is not read-only. The game did not take it"
	if v.token_id is String:
		var client := OWClient.new({"api_key": v.token, "base_url": _base(options), "transport": options.get("transport")})
		var box := {"done": false}
		_revoke_into(box, client, v.token_id)
		var ms: int = options["_test_revoke_ms"] if options.get("_test_revoke_ms") != null else _REVOKE_MS
		var until := Time.get_ticks_msec() + ms
		while not box["done"] and Time.get_ticks_msec() < until and not (session != null and session._stop_asked):
			var loop := Engine.get_main_loop()
			if loop is SceneTree:
				await (loop as SceneTree).process_frame
			else:
				OS.delay_msec(1)
		words += ", and asked OnlyWorlds to end it."
	else:
		words += ", and could not end it: it can be ended on your account page on onlyworlds.com."
	var e := _error(NOT_READ_ONLY, words)
	e.kind = OWApiError.ANSWER
	e.status = 200
	return OWClient.Reply.failed(e)

# Sends the revoke and marks the box when it is answered; never awaited by the caller, so a stall holds nothing.
static func _revoke_into(box: Dictionary, client: OWClient, token_id: String) -> void:
	await client.revoke_account_token(token_id)
	box["done"] = true

static func _error(reason: String, message: String) -> SignInError:
	var e := SignInError.new()
	e.kind = OWApiError.REFUSED
	e.reason = reason
	e.message = message
	return e

static func _failure(reason: String, message: String) -> OWClient.Reply:
	return OWClient.Reply.failed(_error(reason, message))

static func _refused(message: String) -> OWClient.Reply:
	return _failure(FAILED, message)

## The server's words, or "" when they hold a secret or are no String.
static func _clean(v: Variant, secrets: Array) -> String:
	if not (v is String):
		return ""
	for s in secrets:
		if s != "" and v.contains(s):
			return ""
	return v

static func _base(options: Dictionary) -> String:
	var base: String = options["base_url"] if options.get("base_url") != null and options["base_url"] != "" else OWClient.DEFAULT_BASE_URL
	while base.ends_with("/"):
		base = base.trim_suffix("/")
	return base

## The scheme and host (with its port) of an address, lower-cased: the site behind an API root.
static func _origin(url: String) -> String:
	var sep := url.find("://")
	if sep < 0:
		return url
	var rest := url.substr(sep + 3)
	var slash := rest.find("/")
	var host := rest if slash < 0 else rest.substr(0, slash)
	return url.substr(0, sep).to_lower() + "://" + host.to_lower()

static func _callable(options: Dictionary, key: String) -> Callable:
	var v = options.get(key)
	return v if v is Callable else Callable()

static func _random_text(n: int, options: Dictionary) -> String:
	var source: Variant = options.get("_test_random")
	var bytes: Variant = source.call(n) if source is Callable and source.is_valid() else Crypto.new().generate_random_bytes(n)
	if not (bytes is PackedByteArray) or bytes.size() != n:
		return ""
	return base64url(bytes)

## "" when [param options] holds only [param keys], each of its type; else why not.
static func _check(options: Dictionary, keys: Array, call: String) -> String:
	for k in options:
		if not (k is String and keys.has(k)):
			return "%s: unknown option %s; the options are %s." % [call, JSON.stringify(str(k)),
				", ".join(keys.filter(func(x): return not x.begins_with("_")))]
	for k: String in options:
		var v = options[k]
		if v == null:
			continue
		match k:
			"transport":
				if not (v is OWTransport):
					return "%s: transport is an OWTransport." % call
			"port", "_test_head_ms", "_test_revoke_ms":
				if not (v is int):
					return "%s: %s is an int; got %s." % [call, k, type_string(typeof(v))]
			"timeout_sec":
				if not (v is int or v is float):
					return "%s: timeout_sec is a number of seconds; got %s." % [call, type_string(typeof(v))]
			"on_listening", "on_started", "on_browser_failed", "open_url", "_test_random":
				if not (v is Callable):
					return "%s: %s is a Callable; got %s." % [call, k, type_string(typeof(v))]
			"_test_tree":
				pass
			_:
				if not (v is String):
					return "%s: %s is a String; got %s." % [call, k, type_string(typeof(v))]
	return ""

static func _sign_in_why(options: Dictionary) -> String:
	var port = options.get("port")
	if port != null and (port < 0 or port > 65535):
		return "OWSignIn.sign_in: port is 0 to 65535 (0: the system picks one)."
	var t = options.get("timeout_sec")
	if t != null and (t < 1 or t > 1800):
		return "OWSignIn.sign_in: timeout_sec is 1 to 1800."
	return ""

# -- The return address, the query, the form encoding: the Unity SDK's OWSignIn, line for line ----------------------

## Why a return address is not one the server can match, or "". The TypeScript SDK's words.
static func _redirect_problem(uri: String) -> String:
	if uri == "":
		return "is not a string"
	for i in uri.length():
		var c := uri.unicode_at(i)
		if c < 0x21 or c > 0x7e:
			return "carries whitespace or a character outside printable ASCII"
	if uri.contains("*"):
		return "carries a wildcard: a return address is exact"
	if uri.contains("#"):
		return "carries a fragment"
	if uri.contains("?"):
		return "carries a query: the code and state are the only query"
	var sep := uri.find("://")
	if sep < 0:
		return "is not <scheme>://<path>"
	var scheme := uri.substr(0, sep)
	var rest := uri.substr(sep + 3)
	var slash := rest.find("/")
	var netloc := rest if slash < 0 else rest.substr(0, slash)
	var path := "" if slash < 0 else rest.substr(slash)
	if scheme == "https":
		if netloc.contains("@"):
			return "carries userinfo"
		var host := netloc.get_slice(":", 0)
		if host == "" or host.contains("["):
			return "has no plain host"
		if host != host.to_lower():
			return "has an upper-case host"
		if path == "":
			return "has no path"
		return _path_problem(path)
	if scheme == "http":
		if netloc.contains("@"):
			return "carries userinfo"
		if netloc.get_slice(":", 0).to_lower() == "localhost":
			return "names localhost: a loopback return is the literal 127.0.0.1 or [::1]"
		if netloc == "127.0.0.1" or netloc == "[::1]":
			return "names no port: a loopback return carries the port the app bound"
		var host := ""
		for h in ["127.0.0.1", "[::1]"]:
			if netloc.begins_with(h + ":"):
				host = h
		if host == "":
			return "is http on a host that is not a loopback literal (127.0.0.1 or [::1])"
		if not _is_port(netloc.substr(host.length() + 1)):
			return "carries a port that is not a whole number from 1 to 65535, written plainly"
		if path == "":
			return "has no path"
		return _path_problem(path)
	if scheme != scheme.to_lower():
		return "has an upper-case scheme: a custom scheme is lower-case"
	if not _is_scheme(scheme):
		return "has a scheme of characters a scheme may not hold"
	if scheme in ["http", "https", "javascript", "data", "file"]:
		return "uses a scheme a return address may never use"
	if rest == "":
		return "has no path after the scheme"
	if rest.contains("@"):
		return "carries userinfo"
	return _path_problem(rest)

static func _path_problem(path: String) -> String:
	for segment in path.split("/"):
		if segment == "." or segment == "..":
			return "carries a dot segment"
	return ""

static func _is_scheme(s: String) -> bool:
	if s == "" or s[0] < "a" or s[0] > "z":
		return false
	for ch in s:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "+" or ch == "." or ch == "-"):
			return false
	return true

static func _is_port(s: String) -> bool:
	if s.length() == 0 or s.length() > 5 or s[0] < "1" or s[0] > "9":
		return false
	for ch in s:
		if ch < "0" or ch > "9":
			return false
	return s.to_int() <= 65535

## The scheme, the host with its port, and the path, each exactly; on https alone one trailing slash is tolerated.
static func _same_page(a: String, b: String) -> bool:
	var x := _page(a)
	var y := _page(b)
	if x.is_empty() or y.is_empty() or x[0] != y[0] or x[1] != y[1]:
		return false
	if x[0] == "https":
		return x[2].trim_suffix("/") == y[2].trim_suffix("/")
	return x[2] == y[2]

## [scheme, host with port, path] as a browser reads them (the scheme and host lower-cased, a default port dropped),
## or [] when the address has no scheme.
static func _page(url: String) -> Array:
	var sep := url.find("://")
	if sep <= 0:
		return []
	var scheme := url.substr(0, sep).to_lower()
	var rest := url.substr(sep + 3)
	var end := rest.length()
	for mark in ["?", "#"]:
		var at := rest.find(mark)
		if at >= 0:
			end = mini(end, at)
	rest = rest.substr(0, end)
	var slash := rest.find("/")
	var host := rest if slash < 0 else rest.substr(0, slash)
	var path := "" if slash < 0 else rest.substr(slash)
	if scheme == "http" or scheme == "https":
		host = host.to_lower()
		if (scheme == "http" and host.ends_with(":80")) or (scheme == "https" and host.ends_with(":443")):
			host = host.substr(0, host.rfind(":"))
		if path == "":
			path = "/"
	return [scheme, host, path]

## A query parameter's first value, as a browser's [code]URLSearchParams.get[/code] reads it (form-decoded), or "".
static func _query_value(url: String, name: String) -> String:
	for pair in _pairs(url):
		if pair[0] == name:
			return pair[1]
	return ""

static func _has_query(url: String, name: String) -> bool:
	return _pairs(url).any(func(p): return p[0] == name)

static func _pairs(url: String) -> Array:
	var start := url.find("?")
	if start < 0:
		return []
	var query := url.substr(start + 1).get_slice("#", 0)
	var out := []
	for pair in query.split("&"):
		var eq := pair.find("=")
		out.append([_form_decode(pair if eq < 0 else pair.substr(0, eq)), _form_decode("" if eq < 0 else pair.substr(eq + 1))])
	return out

static func _form_decode(s: String) -> String:
	return s.replace("+", " ").uri_decode()

## A value as a browser's [code]URLSearchParams[/code] writes it: letters, digits and [code]*-._[/code] as they are, a
## space as [code]+[/code], every other byte of its UTF-8 percent-encoded in capitals.
static func _form_encode(s: String) -> String:
	var out := ""
	for b in s.to_utf8_buffer():
		if (b >= 0x61 and b <= 0x7a) or (b >= 0x41 and b <= 0x5a) or (b >= 0x30 and b <= 0x39) or b in [0x2a, 0x2d, 0x2e, 0x5f]:
			out += char(b)
		elif b == 0x20:
			out += "+"
		else:
			out += "%%%02X" % b
	return out

## The end of a request head, the index of its blank line's "\r\n\r\n", searching from [param from]; -1 when not yet.
static func _find_end(bytes: PackedByteArray, from: int) -> int:
	for i in range(from, bytes.size() - 3):
		if bytes[i] == 13 and bytes[i + 1] == 10 and bytes[i + 2] == 13 and bytes[i + 3] == 10:
			return i
	return -1

## An ISO 8601 time as the server writes it ([code]YYYY-MM-DDTHH:MM:SS[.fraction](Z|+HH:MM|-HH:MM)[/code]) as Unix seconds,
## its offset honoured and its fraction dropped; 0 for anything else. The engine's own reader ignores the offset.
static func _unix_of(text: String) -> int:
	if _time == null:
		_time = RegEx.create_from_string(
			"^(\\d{4})-(\\d{2})-(\\d{2})[Tt](\\d{2}):(\\d{2}):(\\d{2})(?:\\.\\d+)?(?:([Zz])|([+-])(\\d{2}):(\\d{2}))\\z")
	var m := _time.search(text)
	if m == null:
		return 0
	var month := m.get_string(2).to_int()
	var day := m.get_string(3).to_int()
	var hour := m.get_string(4).to_int()
	var minute := m.get_string(5).to_int()
	var second := m.get_string(6).to_int()
	if month < 1 or month > 12 or day < 1 or day > 31 or hour > 23 or minute > 59 or second > 59:
		return 0
	var unix := Time.get_unix_time_from_datetime_dict({"year": m.get_string(1).to_int(), "month": month, "day": day,
		"hour": hour, "minute": minute, "second": second})
	if m.get_string(7) == "":
		var off := (m.get_string(9).to_int() * 60 + m.get_string(10).to_int()) * 60
		unix -= off if m.get_string(8) == "+" else -off
	return unix
