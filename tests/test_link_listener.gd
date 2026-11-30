extends RefCounted
## OWLinkListener over real sockets on 127.0.0.1: what a sent link yields, what each refusal answers, and that nothing
## but 127.0.0.1 is ever bound. The Unity SDK's OWLinkListener and its 22 tests are the shape. Each test listens on a
## port the system picks (port 0), so two runs, or a game listening on its own port, never collide.
##
## The listener is polled on the thread that runs it, so a test sends from a thread of its own (try_send there) and
## polls the listener here until the send has its answer.

const WORLD := "0199c3a1-7b2e-7c3d-8e4f-5a6b7c8d9e0f"
const ELEMENT := "019a1f3c-2b4e-7d10-8c3a-6f2e9b0d4a71"
const LINK := "ow://" + WORLD + "/character/" + ELEMENT

## A test's state: the readings delivered, the texts beside them, the work a queueing dispatch holds.
class Bench:
	var readings: Array = []
	var texts: Array = []
	var queued: Array[Callable] = []
	var listeners: Array = []

	func on_reading(reading) -> void:
		readings.append(reading)

	func on_text(reading, text: String) -> void:
		readings.append(reading)
		texts.append(text)

	## A dispatch that holds the work until deliver(), as Unity's tests queue theirs.
	func queue(work: Callable) -> bool:
		queued.append(work)
		return true

	func deliver() -> void:
		var held := queued.duplicate()
		queued.clear()
		for w in held:
			w.call()

	func started(t, port := 0, timeout_ms := 2000) -> OWLinkListener:
		var l := OWLinkListener.new(port, on_reading, queue, timeout_ms)
		listeners.append(l)
		var refusal := l.start()
		t.eq(refusal, "", "start refused")
		return l

	func stop_all() -> void:
		for l in listeners:
			l.stop()
		listeners.clear()

## Sends [param link] from a thread while this thread polls [param l]; the answer line, or "" when none came.
static func _send(l: OWLinkListener, link: String, ms := 2000, port := -1) -> String:
	var to := l.get_port() if port < 0 else port
	var th := Thread.new()
	th.start(func() -> String: return OWLinkListener.try_send(to, link, ms))
	while th.is_alive():
		l.poll()
		OS.delay_msec(1)
	return th.wait_to_finish()

## Writes [param bytes] on a fresh connection from a thread, keeps it open and reads the answer line (or "" when the
## connection closed, or [param read_ms] passed, without one). [param drop] closes the connection at once instead.
static func _raw(l: OWLinkListener, bytes: PackedByteArray, read_ms := 5000, drop := false) -> String:
	var port := l.get_port()
	var th := Thread.new()
	th.start(func() -> String: return _raw_send(port, bytes, read_ms, drop))
	while th.is_alive():
		l.poll()
		OS.delay_msec(1)
	return th.wait_to_finish()

static func _raw_send(port: int, bytes: PackedByteArray, read_ms: int, drop: bool) -> String:
	var peer := StreamPeerTCP.new()
	if peer.connect_to_host("127.0.0.1", port) != OK:
		return ""
	var deadline := Time.get_ticks_msec() + read_ms
	while peer.get_status() == StreamPeerSocket.STATUS_CONNECTING and Time.get_ticks_msec() < deadline:
		OS.delay_msec(1)
		peer.poll()
	if peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
		return ""
	if bytes.size() > 0:
		peer.put_data(bytes)
	if drop:
		peer.disconnect_from_host()
		return ""
	var got := PackedByteArray()
	while Time.get_ticks_msec() < deadline:
		peer.poll()
		var n := peer.get_available_bytes()
		if n > 0:
			got.append_array(peer.get_partial_data(n)[1])
			if got.find(10) >= 0:
				break
		elif peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
			break
		else:
			OS.delay_msec(1)
	peer.disconnect_from_host()
	var nl := got.find(10)
	return "" if nl < 0 else got.slice(0, nl).get_string_from_utf8()

## Polls [param l] for [param ms] milliseconds (a refusal's drain, a connection the listener has yet to see go).
static func _settle(l: OWLinkListener, ms := 300) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		l.poll()
		OS.delay_msec(1)

func test_a_sent_link_is_accepted_and_yields_its_reading(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	t.ok(l.get_port() != 0, "port 0 resolves to the port the system picked")
	t.eq(_send(l, LINK), OWLinkListener.ACCEPTED, "answer")
	t.eq(b.readings.size(), 0, "a reading reaches the caller through its dispatch")
	b.deliver()
	t.eq(b.readings.size(), 1, "one reading")
	if b.readings.size() == 1:
		var r: OWAddress.Reading = b.readings[0]
		t.eq(r.form, OWAddress.TEXT, "form")
		t.eq(r.world, WORLD, "world")
		t.eq(r.type, "character", "type")
		t.eq(r.id, ELEMENT, "id")
	b.stop_all()
	t.done()

func test_every_form_the_profile_reads_is_accepted(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	for link in [OWAddress.HUMAN_PREFIX + WORLD + "/location/" + ELEMENT, "ow://event/" + ELEMENT + "@12", "ow://" + WORLD]:
		t.eq(_send(l, link), OWLinkListener.ACCEPTED, link)
	b.deliver()
	t.eq(b.readings.size(), 3, "three readings")
	if b.readings.size() == 3:
		t.eq(b.readings[0].form, OWAddress.HUMAN, "human form")
		t.eq(b.readings[1].moment, 12, "moment")
		t.ok(b.readings[2].is_world(), "a world's own address")
	b.stop_all()
	t.done()

func test_connections_in_turn_each_yield_their_own(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	for i in 5:
		t.eq(_send(l, LINK), OWLinkListener.ACCEPTED, "send %d" % i)
	b.deliver()
	t.eq(b.readings.size(), 5, "five readings")
	b.stop_all()
	t.done()

func test_a_refused_link_answers_the_profiles_refusal_and_yields_nothing(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	var cases := {
		"ow://" + WORLD + "/Character/" + ELEMENT: "uppercase",
		"ow://" + WORLD + "/dragon/" + ELEMENT: "unknown_type",
		"onlyworlds://" + WORLD: "not_an_address",
		"GET / HTTP/1.1": "not_an_address",
	}
	for link in cases:
		t.eq(_send(l, link), OWLinkListener.REFUSED_PREFIX + cases[link], link)
	b.deliver()
	t.eq(b.readings.size(), 0, "nothing read")
	t.eq(b.queued.size(), 0, "nothing dispatched")
	b.stop_all()
	t.done()

func test_a_line_past_the_cap_is_refused(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	var too_long := LINK + "?lens=" + "a".repeat(OWLinkListener.MAX_LINE_BYTES)
	t.eq(_send(l, too_long), OWLinkListener.REFUSED_PREFIX + OWLinkListener.TOO_LONG, "answer")
	b.deliver()
	t.eq(b.readings.size(), 0, "nothing read")
	b.stop_all()
	t.done()

func test_a_line_at_the_cap_is_read_not_refused_for_its_length(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	t.eq(_send(l, "a".repeat(OWLinkListener.MAX_LINE_BYTES)), OWLinkListener.REFUSED_PREFIX + "not_an_address",
		"a line of exactly the cap is read and refused by the profile, not for its length")
	t.eq(_send(l, "a".repeat(OWLinkListener.MAX_LINE_BYTES + 1)),
		OWLinkListener.REFUSED_PREFIX + OWLinkListener.TOO_LONG, "one byte past the cap")
	b.stop_all()
	t.done()

func test_a_line_past_the_cap_followed_by_more_still_hears_its_answer(t) -> void:
	# The listener reads what the sender still has in flight before it closes, so the close does not reset the
	# connection and lose the answer (Unity's drain).
	var b := Bench.new()
	var l := b.started(t)
	var bytes := ("a".repeat(5000) + "\n" + "b".repeat(60000)).to_utf8_buffer()
	t.eq(_raw(l, bytes), OWLinkListener.REFUSED_PREFIX + OWLinkListener.TOO_LONG, "answer")
	b.stop_all()
	t.done()

func test_a_crlf_ending_is_the_same_line(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	t.eq(_raw(l, (LINK + "\r\n").to_utf8_buffer()), OWLinkListener.ACCEPTED, "answer")
	b.deliver()
	t.eq(b.readings.size(), 1, "one reading")
	b.stop_all()
	t.done()

func test_a_line_that_starts_with_a_utf8_bom_is_refused_as_unity_refuses_it(t) -> void:
	# The engine's UTF-8 decoding drops a leading BOM; Unity's keeps it as U+FEFF, which no address starts with.
	var b := Bench.new()
	var l := b.started(t)
	var bytes := PackedByteArray([0xEF, 0xBB, 0xBF])
	bytes.append_array((LINK + "\n").to_utf8_buffer())
	t.eq(_raw(l, bytes), OWLinkListener.REFUSED_PREFIX + "not_an_address", "answer")
	b.deliver()
	t.eq(b.readings.size(), 0, "nothing read")
	b.stop_all()
	t.done()

func test_a_silent_sender_is_answered_no_line_after_the_timeout(t) -> void:
	var b := Bench.new()
	var l := b.started(t, 0, 300)
	var t0 := Time.get_ticks_msec()
	t.eq(_raw(l, PackedByteArray()), OWLinkListener.REFUSED_PREFIX + OWLinkListener.NO_LINE, "answer")
	t.ok(Time.get_ticks_msec() - t0 >= 250, "answered at the timeout, not before")
	b.stop_all()
	t.done()

func test_a_line_with_no_newline_is_answered_no_line_after_the_timeout(t) -> void:
	# Parts from Unity's "a sender that closes without a newline still delivers the line". In Godot, a read that sees
	# the sender's close closes our socket too (StreamPeerTCP: ERR_FILE_EOF, status NONE), so nothing can be answered
	# after it. The listener never reads past what has arrived, a line is ended only by its newline, and one without
	# it is no line at the timeout.
	var b := Bench.new()
	var l := b.started(t, 0, 300)
	t.eq(_raw(l, LINK.to_utf8_buffer()), OWLinkListener.REFUSED_PREFIX + OWLinkListener.NO_LINE, "answer")
	b.deliver()
	t.eq(b.readings.size(), 0, "nothing read")
	b.stop_all()
	t.done()

func test_a_sender_that_closes_at_once_yields_nothing_and_the_next_is_served(t) -> void:
	# Parts from Unity's "a sender that closes at once is answered no_line". In Godot, a read that sees the sender's
	# close closes our socket too, so nothing can be answered after it: a sender gone is let go unanswered, and the
	# listener goes on serving. (One that only half-closes, and still reads, hears no_line at the timeout.)
	var b := Bench.new()
	var l := b.started(t, 0, 300)
	t.eq(_raw(l, PackedByteArray(), 500, true), "", "the sender left: nothing to hear")
	t.eq(_raw(l, LINK.to_utf8_buffer(), 500, true), "", "the sender left mid-line")
	_settle(l, 400)
	t.eq(_send(l, LINK), OWLinkListener.ACCEPTED, "the next sender")
	b.deliver()
	t.eq(b.readings.size(), 1, "only the whole line was read")
	b.stop_all()
	t.done()

func test_a_dispatch_that_gives_no_true_is_answered_no_receiver(t) -> void:
	# What a dispatch with a script error returns, as a dispatch that returns nothing: not true.
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_reading, func(_work: Callable): return null)
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	t.eq(_send(l, LINK), OWLinkListener.REFUSED_PREFIX + OWLinkListener.NO_RECEIVER, "answer")
	t.eq(b.readings.size(), 0, "nothing read")
	b.stop_all()
	t.done()

func test_the_line_as_received_arrives_beside_its_reading(t) -> void:
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_text, b.queue)
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	# A site address by slug: its reading cannot be written back as an address, so the text is the only copy.
	var site := "https://www.onlyworlds.com/w/old-harbour/character/" + ELEMENT
	t.eq(_raw(l, (site + "\r\n").to_utf8_buffer()), OWLinkListener.ACCEPTED, "the site address")
	t.eq(_send(l, LINK), OWLinkListener.ACCEPTED, "the link")
	b.deliver()
	t.eq(b.texts, [site, LINK], "the line as sent, its ending stripped")
	if b.readings.size() == 2:
		t.ok(b.readings[0].world_is_slug, "the first names its world by slug")
		t.eq(b.readings[1].world, WORLD, "the second's world")
	b.stop_all()
	t.done()

func test_a_dispatch_that_declines_is_answered_no_receiver_and_nothing_runs(t) -> void:
	var b := Bench.new()
	var offered := [0]
	var l := OWLinkListener.new(0, b.on_text, func(_work: Callable) -> bool:
		offered[0] += 1
		return false)
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	t.eq(_send(l, LINK), OWLinkListener.REFUSED_PREFIX + OWLinkListener.NO_RECEIVER, "answer")
	t.eq(offered[0], 1, "the dispatch was asked once")
	t.eq(b.texts.size(), 0, "no text")
	t.eq(b.readings.size(), 0, "no reading")
	b.stop_all()
	t.done()

func test_a_dispatch_that_gives_no_true_is_still_no_receiver_in_the_text_form(t) -> void:
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_text, func(_work: Callable): return "yes")
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	t.eq(_send(l, LINK), OWLinkListener.REFUSED_PREFIX + OWLinkListener.NO_RECEIVER, "a truthy value is not true")
	t.eq(b.texts.size(), 0, "no text")
	b.stop_all()
	t.done()

func test_the_default_dispatch_delivers_at_the_end_of_the_frame(t) -> void:
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_reading)
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	t.eq(_send(l, LINK), OWLinkListener.ACCEPTED, "answer")
	t.eq(b.readings.size(), 0, "not inside the poll that read it")
	await t.tree.process_frame
	t.eq(b.readings.size(), 1, "delivered by the frame's end")
	b.stop_all()
	t.done()

func test_the_text_forms_default_dispatch_delivers_at_the_end_of_the_frame(t) -> void:
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_text)
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	t.eq(_send(l, LINK), OWLinkListener.ACCEPTED, "answer")
	t.eq(b.texts.size(), 0, "not inside the poll that read it")
	await t.tree.process_frame
	t.eq(b.texts, [LINK], "delivered by the frame's end")
	b.stop_all()
	t.done()

func test_a_listener_in_a_running_tree_polls_itself(t) -> void:
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_reading, b.queue)
	b.listeners.append(l)
	t.eq(l.start(), "", "start")
	var port := l.get_port()
	var th := Thread.new()
	th.start(func() -> String: return OWLinkListener.try_send(port, LINK, 3000))
	while th.is_alive():
		await t.tree.process_frame   # no poll() here: the tree's frames drive it
	t.eq(th.wait_to_finish(), OWLinkListener.ACCEPTED, "answered with no poll of ours")
	b.stop_all()
	t.done()

func test_an_on_link_that_takes_neither_one_nor_two_arguments_is_refused_at_start(t) -> void:
	var b := Bench.new()
	var none := OWLinkListener.new(0, Callable())
	t.eq(none.start(), OWLinkListener.BAD_ARGUMENT, "no on_link")
	t.ok(not none.is_running(), "not running")
	var three := OWLinkListener.new(0, func(_a, _b, _c): pass)
	t.eq(three.start(), OWLinkListener.BAD_ARGUMENT, "three arguments")
	var zero_timeout := OWLinkListener.new(0, b.on_reading, Callable(), 0)
	t.eq(zero_timeout.start(), OWLinkListener.BAD_ARGUMENT, "a timeout of 0")
	t.done()

func test_a_second_listener_on_a_taken_port_says_so_and_the_first_keeps_listening(t) -> void:
	var b := Bench.new()
	var first := b.started(t)
	var second := OWLinkListener.new(first.get_port(), b.on_reading, b.queue)
	b.listeners.append(second)
	t.eq(second.start(), OWLinkListener.PORT_TAKEN, "refusal")
	t.ok(not second.is_running(), "the second is not running")
	t.eq(second.get_port(), 0, "and has no port")
	t.eq(_send(first, LINK), OWLinkListener.ACCEPTED, "the first still answers")
	b.stop_all()
	t.done()

func test_start_twice_is_refused_and_a_bad_port_is_refused(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	t.eq(l.start(), OWLinkListener.RUNNING, "start twice")
	t.eq(OWLinkListener.new(70000, b.on_reading).start(), OWLinkListener.BAD_PORT, "70000")
	t.eq(OWLinkListener.new(-1, b.on_reading).start(), OWLinkListener.BAD_PORT, "-1")
	b.stop_all()
	t.done()

func test_stop_frees_the_port_and_a_send_then_fails(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	var port := l.get_port()
	l.stop()
	l.stop()
	t.ok(not l.is_running(), "stopped")
	t.eq(l.get_address(), "", "no address when stopped")
	t.eq(l.get_port(), 0, "no port when stopped")
	t.eq(_send(l, LINK, 500, port), "", "nothing listens, so nothing answers")
	b.started(t, port)
	b.stop_all()
	t.done()

func test_a_dropped_listener_frees_its_port(t) -> void:
	var b := Bench.new()
	var l := OWLinkListener.new(0, b.on_reading, b.queue)
	t.eq(l.start(), "", "start")
	var port := l.get_port()
	l = null   # the last reference: the listener stops as it goes
	b.started(t, port)
	b.stop_all()
	t.done()

func test_the_listener_is_loopback_only(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	t.eq(l.get_address(), "127.0.0.1", "bound to 127.0.0.1")
	# Through any of this machine's other addresses, the port is not there.
	for address: String in IP.get_local_addresses():
		if address.contains(":") or address.begins_with("127."):
			continue
		var peer := StreamPeerTCP.new()
		if peer.connect_to_host(address, l.get_port()) != OK:
			continue
		var until := Time.get_ticks_msec() + 500
		while peer.get_status() == StreamPeerSocket.STATUS_CONNECTING and Time.get_ticks_msec() < until:
			l.poll()
			OS.delay_msec(1)
			peer.poll()
		t.ok(peer.get_status() != StreamPeerSocket.STATUS_CONNECTED, "reached the listener through " + address)
		peer.disconnect_from_host()
	b.stop_all()
	t.done()

func test_try_send_never_sends_a_line_break_or_to_no_port(t) -> void:
	var b := Bench.new()
	var l := b.started(t)
	t.eq(_send(l, LINK + "\nGET / HTTP/1.1"), "", "a link with a line break is not sent at all")
	t.eq(_send(l, LINK + "\r"), "", "nor one with a carriage return")
	t.eq(OWLinkListener.try_send(0, LINK), "", "port 0")
	t.eq(OWLinkListener.try_send(70000, LINK), "", "port 70000")
	t.eq(OWLinkListener.try_send(l.get_port(), LINK, 0), "", "a timeout of 0")
	_settle(l, 50)
	b.deliver()
	t.eq(b.readings.size(), 0, "nothing read")
	b.stop_all()
	t.done()
