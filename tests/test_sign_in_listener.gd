extends RefCounted
## OWSignIn.sign_in over real sockets on 127.0.0.1, a fake keel behind it (tests/fake_keel.gd): the test plays the
## browser. The open_url capture records the authorize address and answers as a launcher would; the test reads the
## return address and the state out of it, connects to the listener, writes a request head, and reads back what the
## listener answered, while the runner's frames drive the listener. Nothing here reaches onlyworlds.com.
##
## The listener's contract, case by case: only GET to the exact path, with Host exactly 127.0.0.1:<port> and the
## expected state, ends the wait; every other request is a 404 and the wait goes on; the first right request claims
## the sign-in and the code is exchanged exactly once; the launcher's failure, the timeout, stop(), a failing random
## source and a taken port each end it once.

const Keel := preload("res://tests/fake_keel.gd")
const BASE := Keel.BASE
const PATH := "/signin/callback"
const NOT_FOUND := "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"

## The 200 the right request reads back, the page's bytes after its six header lines.
static func ok_page(cancelled := false) -> String:
	var page := OWSignIn.RETURN_PAGE_CANCELLED if cancelled else OWSignIn.RETURN_PAGE_DONE
	return ("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\n"
		+ "Referrer-Policy: no-referrer\r\nConnection: close\r\n\r\n") % page.to_utf8_buffer().size() + page

## The browser: what the launcher was handed, and requests on fresh connections.
class Browser:
	var tree: SceneTree
	var urls: Array = []
	var events: Array = []
	var answer := OK
	var port := 0
	var state := ""
	## Called inside the capture, before it answers (between two of the listener's polls).
	var on_open: Callable

	func _init(t: SceneTree) -> void:
		tree = t

	## The open_url capture: records the address, reads its port and state, answers [member answer].
	func capture(url: String) -> int:
		urls.append(url)
		events.append("open")
		var redirect := OWSignIn._query_value(url, "redirect_uri")
		state = OWSignIn._query_value(url, "state")
		port = redirect.get_slice(":", 2).get_slice("/", 0).to_int()
		if on_open.is_valid():
			on_open.call()
		return answer

	## A connection to the listener, connected before this returns (the system's backlog takes it unaccepted), or
	## null.
	func open(to := -1) -> StreamPeerTCP:
		var p := StreamPeerTCP.new()
		if p.connect_to_host("127.0.0.1", port if to < 0 else to) != OK:
			return null
		var until := Time.get_ticks_msec() + 2000
		while p.get_status() == StreamPeerSocket.STATUS_CONNECTING and Time.get_ticks_msec() < until:
			OS.delay_msec(1)
			p.poll()
		return p if p.get_status() == StreamPeerSocket.STATUS_CONNECTED else null

	func head(target: String, host := "", method := "GET") -> String:
		return "%s %s HTTP/1.1\r\nHost: %s\r\nUser-Agent: test\r\n\r\n" % [method, target,
			host if host != "" else "127.0.0.1:%d" % port]

	func right(code := "c1") -> String:
		return head(PATH + "?code=" + code + "&state=" + state)

	## Writes [param text] on [param p] (when given) and reads until the listener closes the connection or
	## [param ms] pass, the frames turning meanwhile: what came back, "" for nothing.
	func read(p: StreamPeerTCP, text := "", ms := 5000) -> String:
		if p == null:
			return "<no connection>"
		if text != "":
			p.put_data(text.to_utf8_buffer())
		var got := PackedByteArray()
		var until := Time.get_ticks_msec() + ms
		while Time.get_ticks_msec() < until:
			p.poll()
			if p.get_status() != StreamPeerSocket.STATUS_CONNECTED:
				break
			var n := p.get_available_bytes()
			if n > 0:
				var r: Array = p.get_partial_data(n)
				if r[0] != OK:
					break
				got.append_array(r[1])
			else:
				await tree.process_frame
		p.disconnect_from_host()
		return got.get_string_from_utf8()

	## A request on a fresh connection, and what came back.
	func send(text: String, ms := 5000) -> String:
		return await read(open(), text, ms)

	## True when nothing listens on the port: a connect that does not complete within [param ms].
	func refused(to: int, ms := 500) -> bool:
		var p := StreamPeerTCP.new()
		if p.connect_to_host("127.0.0.1", to) != OK:
			return true
		var until := Time.get_ticks_msec() + ms
		while p.get_status() == StreamPeerSocket.STATUS_CONNECTING and Time.get_ticks_msec() < until:
			OS.delay_msec(1)
			p.poll()
		var connected := p.get_status() == StreamPeerSocket.STATUS_CONNECTED
		p.disconnect_from_host()
		return not connected

## Runs [param work] (a coroutine of no arguments) without waiting for it, setting box.done when it ends.
static func _go(box: Dictionary, work: Callable) -> void:
	box["value"] = await work.call()
	box["done"] = true

static func _until(t, box: Dictionary, ms := 8000) -> void:
	var until := Time.get_ticks_msec() + ms
	while not box.get("done", false) and Time.get_ticks_msec() < until:
		await t.tree.process_frame

static func _options(keel, b: Browser, more := {}) -> Dictionary:
	var o := {"transport": keel, "base_url": BASE, "open_url": b.capture}
	o.merge(more, true)
	return o

static func _reason(r: OWClient.Reply) -> String:
	return (r.error as OWSignIn.SignInError).reason if r != null and r.error is OWSignIn.SignInError else ""

func test_the_right_return_signs_in_and_the_port_closes(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var box := {}
	b.on_open = func(): _go(box, func(): return await b.send(b.right()))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.ok(r.ok, "signed in: %s" % [r.error])
	if r.ok:
		t.eq(r.value.token, Keel.TOKEN, "the token")
		t.eq(r.value.account.username, "ann", "the person's name")
	await _until(t, box)
	t.eq(box.get("value"), ok_page(), "the done page with exactly the six header lines")
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "one exchange")
	t.ok(b.refused(b.port), "the port is closed")
	t.eq(b.urls.size(), 1, "the browser opened once")
	if b.urls.size() == 1:
		t.ok(b.urls[0].begins_with("https://keel.test/signin/authorize?client_id=worlds-only-games&redirect_uri=http%3A%2F%2F127.0.0.1%3A"),
			"the games' entry, on the loopback: %s" % b.urls[0])
		t.ok(b.urls[0].ends_with("%2Fsignin%2Fcallback&state=" + b.state + "&code_challenge="
			+ b.urls[0].get_slice("&code_challenge=", 1).get_slice("&", 0) + "&code_challenge_method=S256&scope=world%3Aread"),
			"world:read always asked")
	if keel.calls.size() >= 1:
		t.ok(keel.calls[0].body.contains("\"redirect_uri\":\"http://127.0.0.1:%d/signin/callback\"" % b.port),
			"the return address with the port bound")
		t.ok(not keel.calls[0].body.contains("ai_uses"), "no ai_uses")
	t.done()

func test_every_wrong_request_is_a_404_and_the_wait_goes_on(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var box := {}
	var wrong := func() -> Array:
		var heads := [
			b.head(PATH + "?code=c1&state=" + b.state, "localhost:%d" % b.port),
			b.head(PATH + "?code=c1&state=" + b.state, "127.0.0.1"),
			b.head("/signin/other?code=c1&state=" + b.state),
			b.head(PATH + "/?code=c1&state=" + b.state),
			b.head(PATH + "?code=c1&state=another"),
			b.head(PATH + "?code=c1"),
			b.head("/favicon.ico"),
			("POST %s?code=c1&state=%s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nContent-Length: 11\r\n\r\nhello world"
				% [PATH, b.state, b.port]),
			"NOT HTTP AT ALL\r\n\r\n",
			"GET %s?code=c1&state=%s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nHost: 127.0.0.1:%d\r\n\r\n" % [PATH, b.state, b.port, b.port],
		]
		var got := []
		for h in heads:
			got.append(await b.send(h))
		got.append(await b.send(b.right()))
		return got
	b.on_open = func(): _go(box, wrong)
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.ok(r.ok, "the right request after them still signs in: %s" % [r.error])
	await _until(t, box, 15000)
	var got: Array = box.get("value", [])
	t.eq(got.size(), 11, "every request answered")
	var names := ["Host localhost", "Host without the port", "another path", "the path and a slash", "another state",
		"no state", "favicon", "a POST with a body", "no HTTP", "two Host lines"]
	for i in mini(got.size() - 1, names.size()):
		t.eq(got[i], NOT_FOUND, names[i] + ": the 404 with its four header lines")
	if got.size() == 11:
		t.eq(got[10], ok_page(), "the right one: the done page")
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "one exchange")
	t.done()

func test_a_request_before_the_state_is_expected_is_a_404(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var early := {}
	var started := func(s: OWSignIn.Session):
		b.port = s.get_port()
		early["got"] = await b.send(b.head(PATH + "?code=c1&state=guess"))
	var box := {}
	b.on_open = func(): _go(box, func(): return await b.send(b.right()))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"on_started": started}))
	t.eq(early.get("got"), NOT_FOUND, "between the bind and the state: 404")
	t.ok(r.ok, "then the right request signs in")
	t.done()

func test_two_right_requests_before_the_next_poll_make_one_exchange(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var one := {}
	var two := {}
	b.on_open = func():
		var p1 := b.open()
		var p2 := b.open()
		p1.put_data(b.right().to_utf8_buffer())
		p2.put_data(b.right().to_utf8_buffer())
		_go(one, func(): return await b.read(p1))
		_go(two, func(): return await b.read(p2))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.ok(r.ok, "signed in")
	await _until(t, one)
	await _until(t, two)
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "one exchange")
	t.eq(one.get("value"), ok_page(), "the first: the done page")
	t.eq(two.get("value"), ok_page(), "the duplicate: the same page bytes, no error")
	t.ok(b.refused(b.port), "the port is closed")
	t.done()

func test_a_duplicate_while_the_exchange_is_in_flight_makes_no_second_exchange(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.route_held("POST", "/auth/token", 200, JSON.stringify(Keel.GRANTED))
	var b := Browser.new(t.tree)
	var first := {}
	var later := {}
	b.on_open = func(): _go(first, func(): return await b.send(b.right()))
	var reply := {}
	_go(reply, func(): return await OWSignIn.sign_in(_options(keel, b)))
	var until := Time.get_ticks_msec() + 5000
	while keel.sent("POST", "/auth/token").is_empty() and Time.get_ticks_msec() < until:
		await t.tree.process_frame
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "the exchange is in flight")
	later["refused"] = b.refused(b.port)
	keel.release()
	await _until(t, reply)
	t.ok(reply.get("value") != null and reply["value"].ok, "signed in")
	t.ok(later.get("refused", false), "a duplicate on a new connection finds the port closed")
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "never a second exchange")
	await _until(t, first)
	t.eq(first.get("value"), ok_page(), "the first read the done page")
	t.done()

func test_a_cancel_and_a_code_before_the_next_poll_the_first_read_wins(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var one := {}
	var two := {}
	b.on_open = func():
		var p1 := b.open()
		var p2 := b.open()
		p1.put_data(b.head(PATH + "?error=access_denied&state=" + b.state).to_utf8_buffer())
		p2.put_data(b.right().to_utf8_buffer())
		_go(one, func(): return await b.read(p1))
		_go(two, func(): return await b.read(p2))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.eq(_reason(r), OWSignIn.CANCELLED, "the Cancel was read first")
	await _until(t, one)
	await _until(t, two)
	t.eq(one.get("value"), ok_page(true), "the cancelled page")
	t.eq(two.get("value"), ok_page(true), "the other right request: the same page")
	t.eq(keel.calls.size(), 0, "no exchange")
	t.done()

func test_keels_cancel_alone_is_cancelled(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var box := {}
	b.on_open = func(): _go(box, func(): return await b.send(b.head(PATH + "?error=access_denied&state=" + b.state)))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.eq(_reason(r), OWSignIn.CANCELLED, "cancelled")
	await _until(t, box)
	t.eq(box.get("value"), ok_page(true), "the cancelled page served")
	t.eq(keel.calls.size(), 0, "no exchange")
	t.done()

func test_an_idle_connection_opened_first_blocks_nothing(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var idle := {}
	var box := {}
	b.on_open = func():
		var p0 := b.open()
		_go(idle, func(): return await b.read(p0))
		_go(box, func(): return await b.send(b.right()))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.ok(r.ok, "signed in")
	await _until(t, idle)
	t.eq(idle.get("value"), "", "the idle connection closed at the finish, unanswered")
	t.done()

func test_a_head_too_long_or_too_slow_is_dropped_unanswered(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var box := {}
	var work := func() -> Array:
		var long := "GET " + PATH + "?state=" + b.state + "&pad=" + "x".repeat(9000) + " HTTP/1.1\r\n\r\n"
		var got := [await b.send(long), await b.send("GET " + PATH, 3000)]
		got.append(await b.send(b.right()))
		return got
	b.on_open = func(): _go(box, work)
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"_test_head_ms": 300}))
	t.ok(r.ok, "the right request still signs in")
	await _until(t, box, 15000)
	var got: Array = box.get("value", [])
	if got.size() == 3:
		t.eq(got[0], "", "over 8 KiB: dropped with no answer")
		t.eq(got[1], "", "a head past its deadline: dropped with no answer")
		t.eq(got[2], ok_page(), "the right one")
	else:
		t.fail("three answers: %s" % [got])
	t.done()

func test_the_timeout_ends_it_once_and_closes_an_idle_peer(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	var b := Browser.new(t.tree)
	var idle := {}
	b.on_open = func():
		var p0 := b.open()
		_go(idle, func(): return await b.read(p0))
	var done := [0]
	var started := func(s: OWSignIn.Session): s._done.connect(func(): done[0] += 1)
	var t0 := Time.get_ticks_msec()
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"timeout_sec": 1, "on_started": started}))
	var ms := Time.get_ticks_msec() - t0
	t.eq(_reason(r), OWSignIn.TIMED_OUT, "timed out")
	t.ok(ms >= 900 and ms < 6000, "after about a second (%d ms)" % ms)
	await _until(t, idle)
	t.eq(idle.get("value"), "", "the idle peer closed")
	t.ok(b.refused(b.port), "the port closed")
	for i in 5:
		await t.tree.process_frame
	t.eq(done[0], 1, "one end")
	t.done()

func test_stop_ends_it_once_and_stop_after_success_does_nothing(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	var b := Browser.new(t.tree)
	var session := []
	var done := [0]
	var started := func(s: OWSignIn.Session):
		session.append(s)
		s._done.connect(func(): done[0] += 1)
	b.on_open = func():
		session[0].stop()
		session[0].stop()
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"on_started": started}))
	t.eq(_reason(r), OWSignIn.STOPPED, "stopped")
	t.ok(b.refused(b.port), "the port closed")
	session[0].stop()
	t.eq(done[0], 1, "one end, whatever stop() is called again")

	var keel2 := Keel.new()
	keel2.grant()
	var b2 := Browser.new(t.tree)
	var session2 := []
	var box := {}
	b2.on_open = func(): _go(box, func(): return await b2.send(b2.right()))
	var r2: OWClient.Reply = await OWSignIn.sign_in(_options(keel2, b2, {"on_started": func(s): session2.append(s)}))
	t.ok(r2.ok, "signed in")
	session2[0].stop()
	t.ok(r2.ok and r2.value.token == Keel.TOKEN, "stop() after success changes nothing")
	await _until(t, box)
	t.done()

func test_the_address_is_shown_before_the_browser_opens(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	var shown := []
	var box := {}
	b.on_open = func(): _go(box, func(): return await b.send(b.right()))
	var listening := func(url: String):
		shown.append(url)
		b.events.append("listening")
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"on_listening": listening}))
	t.ok(r.ok, "signed in")
	t.eq(b.events, ["listening", "open"], "the address first, then the launch")
	t.eq(shown, b.urls, "the same address")
	await _until(t, box)
	t.done()

func test_a_launcher_that_fails_with_an_address_shown_keeps_listening(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant()
	var b := Browser.new(t.tree)
	b.answer = ERR_CANT_OPEN
	var failed := [0]
	var box := {}
	var by_hand := func():
		for i in 3:
			await t.tree.process_frame
		return await b.send(b.right())
	b.on_open = func(): _go(box, by_hand)
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b,
		{"on_listening": func(_url): pass, "on_browser_failed": func(): failed[0] += 1}))
	t.eq(failed[0], 1, "told once")
	t.ok(r.ok, "the address opened by hand signs in, the same port and state: %s" % [r.error])
	await _until(t, box)
	t.eq(box.get("value"), ok_page(), "the done page")
	t.done()

func test_a_launcher_that_fails_with_no_address_shown_is_no_browser(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	var b := Browser.new(t.tree)
	b.answer = ERR_CANT_OPEN
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.eq(_reason(r), OWSignIn.NO_BROWSER, "no browser")
	t.ok(b.refused(b.port), "the port closed")
	t.eq(keel.calls.size(), 0, "nothing sent")
	t.done()

func test_a_random_source_that_fails_ends_it_before_the_browser(t) -> void:
	await t.tree.process_frame
	for source in [func(_n): return PackedByteArray(), func(_n): return "no bytes"]:
		var keel := Keel.new()
		var b := Browser.new(t.tree)
		var port := [0]
		var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b,
			{"_test_random": source, "on_started": func(s): port[0] = s.get_port()}))
		t.eq(_reason(r), OWSignIn.FAILED, "failed")
		if r.error:
			t.ok(r.error.message.contains("could not make a secure sign-in"), r.error.message)
		t.eq(b.urls.size(), 0, "the browser never opened")
		t.ok(port[0] != 0 and b.refused(port[0]), "nothing left bound")
	t.done()

func test_a_taken_port_is_no_listener(t) -> void:
	await t.tree.process_frame
	var holder := TCPServer.new()
	t.eq(holder.listen(0, "127.0.0.1"), OK, "the test holds a port")
	var keel := Keel.new()
	var b := Browser.new(t.tree)
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"port": holder.get_local_port()}))
	t.eq(_reason(r), OWSignIn.NO_LISTENER, "no listener")
	t.eq(b.urls.size(), 0, "the browser never opened")
	holder.stop()
	t.done()

func test_with_no_running_scene_tree_it_is_refused(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	var b := Browser.new(t.tree)
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b, {"_test_tree": null}))
	t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "refused")
	if r.error:
		t.ok(r.error.message.contains("SceneTree"), r.error.message)
	t.eq(b.urls.size(), 0, "the browser never opened")
	t.done()

func test_the_options_are_checked_before_anything_is_bound(t) -> void:
	await t.tree.process_frame
	var cases := [
		[{"client_id": "my-game"}, "a client id: the games' call has the games' entry only"],
		[{"return_path": "/my/callback"}, "a return path: the same"],
		[{"port": 70000}, "a port past 65535"],
		[{"port": "1"}, "a port that is no int"],
		[{"timeout_sec": 0}, "a timeout of 0"],
		[{"timeout_sec": 1801}, "a timeout past 1800"],
		[{"open_url": "shell"}, "an open_url that is no Callable"],
		[{"nope": 1}, "an unknown option"],
		[{"transport": "x"}, "a transport that is no OWTransport"],
	]
	for c in cases:
		var keel := Keel.new()
		var b := Browser.new(t.tree)
		var options := _options(keel, b)
		options.merge(c[0], true)
		var r: OWClient.Reply = await OWSignIn.sign_in(options)
		t.eq(r.error.kind if r.error else "", OWApiError.REFUSED, "%s: refused" % c[1])
		t.eq(b.urls.size(), 0, "%s: no browser" % c[1])
	t.done()

func test_a_stop_while_the_exchange_is_in_flight_ends_it_at_once_and_ends_the_late_token(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.route_held("POST", "/auth/token", 200, JSON.stringify(Keel.GRANTED))
	keel.route("DELETE", "/account/tokens/t1", 204, "")
	var b := Browser.new(t.tree)
	var session := []
	var page := {}
	b.on_open = func(): _go(page, func(): return await b.send(b.right()))
	var reply := {}
	_go(reply, func(): return await OWSignIn.sign_in(_options(keel, b, {"on_started": func(s): session.append(s)})))
	var until := Time.get_ticks_msec() + 5000
	while keel.sent("POST", "/auth/token").is_empty() and Time.get_ticks_msec() < until:
		await t.tree.process_frame
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "the exchange is in flight")
	session[0].stop()
	t.ok(reply.get("done", false), "the stop ends the sign-in at once, before keel answers")
	t.eq(_reason(reply.get("value")), OWSignIn.STOPPED, "stopped")
	t.eq(keel.sent("DELETE", "/account/tokens/t1").size(), 0, "nothing revoked yet: no token has come")
	keel.release()
	for i in 3:
		await t.tree.process_frame
	var revokes := keel.sent("DELETE", "/account/tokens/t1")
	t.eq(revokes.size(), 1, "keel's late answer: its token sent one revoke")
	if revokes.size() == 1:
		t.eq(revokes[0].headers.get("Authorization"), "Bearer " + Keel.TOKEN, "the token as its own bearer")
	t.eq(_reason(reply.get("value")), OWSignIn.STOPPED, "the outcome stays stopped")
	await _until(t, page)
	t.done()

func test_the_timer_is_cleared_at_the_return_so_a_slow_exchange_still_signs_in(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.route_held("POST", "/auth/token", 200, JSON.stringify(Keel.GRANTED))
	var b := Browser.new(t.tree)
	var page := {}
	b.on_open = func(): _go(page, func(): return await b.send(b.right()))
	var reply := {}
	_go(reply, func(): return await OWSignIn.sign_in(_options(keel, b, {"timeout_sec": 1})))
	var until := Time.get_ticks_msec() + 5000
	while keel.sent("POST", "/auth/token").is_empty() and Time.get_ticks_msec() < until:
		await t.tree.process_frame
	t.eq(keel.sent("POST", "/auth/token").size(), 1, "the exchange is in flight")
	var past := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < past:
		await t.tree.process_frame
	t.ok(not reply.get("done", false), "the timeout passed while keel held its answer, and ended nothing")
	keel.release()
	await _until(t, reply)
	var r: OWClient.Reply = reply.get("value")
	t.ok(r != null and r.ok, "keel's late answer signs in: %s" % [r.error if r != null else "none"])
	t.eq(keel.sent("DELETE", "/account/tokens/t1").size(), 0, "and nothing is revoked")
	await _until(t, page)
	t.done()

func test_the_games_policy_holds_on_the_whole_sign_in(t) -> void:
	await t.tree.process_frame
	var keel := Keel.new()
	keel.grant({}, ["scope"])
	keel.route("DELETE", "/account/tokens/t1", 204, "")
	var b := Browser.new(t.tree)
	var box := {}
	b.on_open = func(): _go(box, func(): return await b.send(b.right()))
	var r: OWClient.Reply = await OWSignIn.sign_in(_options(keel, b))
	t.eq(_reason(r), OWSignIn.NOT_READ_ONLY, "an answer that is not read-only is refused")
	t.eq(keel.sent("DELETE", "/account/tokens/t1").size(), 1, "and its token ended")
	t.eq(r.value, null, "no token handed back")
	await _until(t, box)
	t.done()
