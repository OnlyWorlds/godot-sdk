extends RefCounted
## OWClient.stop: a game ends what a client has in flight, from a Cancel button or when the node that owns the client
## leaves the tree. Each call in flight answers once, at the stop, with an OWApiError of kind STOPPED; a call of many
## steps sends nothing more; a sync puts its cache back and lets go of it; an export writes nothing; the real transport
## closes its connection at its next poll; the client stays usable. Every request but the real transport's goes
## through a transport that holds each request until the test lets it answer: no test touches the network.

const P = preload("res://tests/paths.gd")
const BASE := "https://example.test/api/v2"
const EMPTY_PAGE := "{\"data\":[],\"has_more\":false,\"next_cursor\":null}"
const ID_A := "069620b9-0794-708d-8000-00000000000a"
const ID_B := "069620b9-0794-708d-8000-00000000000b"
const TICKET := "{\"ticket\":\"tkt.sig\",\"upload_url\":\"https://upload.example/v1/upload\",\"prefix\":\"u/w1/\",\"max_bytes\":8,\"exp\":1900000000,\"uses\":1}"
const UPLOADED := "{\"url\":\"https://media.example/u/w1/x.png\",\"key\":\"u/w1/x.png\",\"bytes\":4}"

## Holds every request until the test answers it: [method next] answers the oldest held, [method flush] every one.
## Answers come from [member answers] in order ([status, body]); after them 200 and an empty object.
class Held extends OWTransport:
	var calls: Array = []
	var answers: Array = []
	## How many answers this transport has given back to the client.
	var given := 0
	var _gates: Array = []

	class Gate:
		signal opened

	func send(request: OWTransport.Request) -> OWTransport.Response:
		calls.append(request)
		var a: Array = answers.pop_front() if not answers.is_empty() else [200, "{}"]
		var g := Gate.new()
		_gates.append(g)
		await g.opened
		var r := OWTransport.Response.new()
		r.status = a[0]
		r.body = a[1]
		given += 1
		return r

	func then(status: int, body: String) -> Held:
		answers.append([status, body])
		return self

	func pending() -> int:
		return _gates.size()

	func next() -> void:
		if _gates.is_empty():
			return
		var g: Gate = _gates.pop_front()
		g.opened.emit()

	## Answers the first [param n] requests one by one; each answer may send the next request.
	func step(n: int) -> void:
		for i in n:
			next()

	func flush() -> void:
		var guard := 0
		while not _gates.is_empty() and guard < 1000:
			next()
			guard += 1

## Runs [param work] without awaiting it: [code]box.value[/code] is its answer, [code]box.answers[/code] how many
## times it answered (a coroutine answers once; the count catches a second).
static func _go(box: Dictionary, work: Callable) -> void:
	box["answers"] = 0
	var v = await work.call()
	box["value"] = v
	box["answers"] = int(box.get("answers", 0)) + 1

static func _until(t, done: Callable, ms := 5000) -> void:
	var until := Time.get_ticks_msec() + ms
	while not done.call() and Time.get_ticks_msec() < until:
		await t.tree.process_frame

static func _client(fake, more := {}) -> OWClient:
	var config := {"api_key": "ow_w_test", "api_pin": "1234", "base_url": BASE, "transport": fake}
	config.merge(more, true)
	return OWClient.new(config)

static func _page(ids: Array, more := false, next: Variant = null) -> String:
	var rows := PackedStringArray()
	for id in ids:
		rows.append("{\"id\":\"%s\",\"name\":\"N\"}" % id)
	return "{\"data\":[%s],\"has_more\":%s,\"next_cursor\":%s}" % [",".join(rows), "true" if more else "false",
		"null" if next == null else "\"%s\"" % next]

static func _head(head: int) -> String:
	return "{\"cursor\":%d,\"head\":%d,\"changes\":[],\"has_more\":false,\"epoch\":null}" % [head, head]

static func _stopped(r: Variant) -> bool:
	return r is OWClient.Reply and r.error != null and r.error.kind == OWApiError.STOPPED

static func _why(r: Variant) -> String:
	if not (r is OWClient.Reply):
		return "no answer"
	return "ok" if r.ok else str(r.error)

static func _cache_at_five() -> OWWorldCache:
	var cache := OWWorldCache.new("w-1", "Test World")
	cache.upsert(OWTypes.make("character", {"id": ID_A, "name": "Held"}))
	cache.set_cursor(5, "5", null, "2026-12-12T00:00:00Z")
	return cache

# -- A call in flight ---------------------------------------------------------------------------------------------------

func test_stop_ends_a_list_all_mid_walk_once_and_sends_no_next_page(t) -> void:
	var fake := Held.new().then(200, _page([ID_A], true, "c2")).then(200, _page([ID_B], true, "c3"))
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await client.list_all("character"))
	fake.next()
	t.eq(fake.calls.size(), 2, "page 1 answered, page 2 in flight")
	client.stop()
	t.eq(box.get("answers"), 1, "the walk answered at the stop, before stop() returned")
	t.ok(_stopped(box.get("value")), "kind STOPPED (got %s)" % _why(box.get("value")))
	t.ok((fake.calls[1] as OWTransport.Request).stopped, "the request in flight is marked stopped for its transport")
	t.ok(not (fake.calls[0] as OWTransport.Request).stopped, "an answered one is not")
	fake.flush()
	t.eq(box.get("answers"), 1, "the late answer is dropped: answered once")
	t.eq(fake.calls.size(), 2, "no page 3 was asked for")
	t.done()

func test_stop_answers_every_call_in_flight_each_once(t) -> void:
	var fake := Held.new()
	var client := _client(fake)
	var boxes := [{}, {}, {}, {}]
	_go(boxes[0], func(): return await client.get_world())
	_go(boxes[1], func(): return await client.get_element("character", ID_A))
	_go(boxes[2], func(): return await client.list_all("location"))
	_go(boxes[3], func(): return await client.changes_head())
	t.eq(fake.pending(), 4, "four requests in flight")
	client.stop()
	for i in boxes.size():
		t.eq(boxes[i].get("answers"), 1, "call %d answered at the stop" % i)
		t.ok(_stopped(boxes[i].get("value")), "call %d STOPPED (got %s)" % [i, _why(boxes[i].get("value"))])
	fake.flush()
	for i in boxes.size():
		t.eq(boxes[i].get("answers"), 1, "call %d answered once" % i)
	t.eq(fake.calls.size(), 4, "nothing more sent")
	t.done()

func test_stop_says_what_it_is_in_words(t) -> void:
	var fake := Held.new()
	var client := _client(fake)
	var read := {}
	var write := {}
	_go(read, func(): return await client.get_element("character", ID_A))
	_go(write, func(): return await client.patch("character", ID_A, {"level": 4}))
	client.stop()
	var r: Variant = read.get("value")
	var w: Variant = write.get("value")
	t.ok(_stopped(r) and _stopped(w), "both STOPPED (got %s, %s)" % [_why(r), _why(w)])
	if _stopped(r) and _stopped(w):
		t.eq(r.error.status, 0, "no answer came")
		t.ok(r.response == null, "no response")
		t.ok(r.error.message.contains("GET /character/%s/" % ID_A), "names the route: %s" % r.error.message)
		t.ok(r.error.message.contains("OWClient.stop"), "names the stop")
		t.ok(r.error.message.ends_with("Nothing more was sent."), "")
		t.ok(not r.error.message.contains("landed"), "a read says nothing of landing")
		t.ok(w.error.message.contains("PATCH /character/%s/" % ID_A), "names the write: %s" % w.error.message)
		t.ok(w.error.message.contains("may still have landed"), "a write says it may have landed")
		t.ok(str(r.error).begins_with("OnlyWorlds stopped: "), "prints as a stop: %s" % str(r.error))
	t.done()

func test_stop_from_inside_on_page_ends_the_walk_with_no_next_page(t) -> void:
	var fake := Held.new().then(200, _page([ID_A], true, "c2"))
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await client.list_all("character", {}, func(_n, _count): client.stop()))
	fake.next()
	t.eq(box.get("answers"), 1, "the walk answered when on_page stopped it")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	if _stopped(box.get("value")):
		t.ok(box["value"].error.message.ends_with("Nothing more was sent."), box["value"].error.message)
	t.eq(fake.calls.size(), 1, "page 2 was never asked for")
	fake.flush()
	t.done()

func test_stop_after_an_answer_does_nothing(t) -> void:
	var fake := Held.new().then(200, "{\"id\":\"w\",\"name\":\"W\"}")
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await client.get_world())
	fake.next()
	t.ok(box.get("value") is OWClient.Reply and box["value"].ok, "answered ok")
	client.stop()
	t.eq(box.get("answers"), 1, "a stop after the answer answers nothing more")
	t.ok(box["value"].ok, "and changes nothing")
	t.done()

func test_stop_twice_answers_once(t) -> void:
	var fake := Held.new()
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await client.get_world())
	client.stop()
	client.stop()
	fake.flush()
	t.eq(box.get("answers"), 1, "")
	t.ok(_stopped(box.get("value")), "")
	t.done()

# -- The client after a stop ------------------------------------------------------------------------------------------

func test_stop_while_idle_does_nothing_and_the_client_still_sends(t) -> void:
	var fake := Held.new().then(200, "{\"id\":\"w\",\"name\":\"W\"}")
	var client := _client(fake)
	client.stop()
	var box := {}
	_go(box, func(): return await client.get_world())
	t.eq(fake.calls.size(), 1, "sent after an idle stop")
	fake.next()
	t.ok(box.get("value") is OWClient.Reply and box["value"].ok, "answered ok (got %s)" % _why(box.get("value")))
	t.done()

func test_stop_leaves_the_client_usable_for_the_next_call(t) -> void:
	var fake := Held.new().then(200, _page([ID_A], true, "c2")).then(200, "{}")
	fake.then(200, _page([ID_A], true, "c2")).then(200, _page([ID_B]))
	var client := _client(fake)
	var first := {}
	_go(first, func(): return await client.list_all("character"))
	fake.next()
	client.stop()
	fake.flush()
	var again := {}
	_go(again, func(): return await client.list_all("character"))
	fake.flush()
	var r: Variant = again.get("value")
	t.ok(r is OWClient.Reply and r.ok, "a walk after the stop runs to its end (got %s)" % _why(r))
	if r is OWClient.Reply and r.ok:
		t.eq(r.value.size(), 2, "both pages")
	t.eq(fake.calls.size(), 4, "2 before the stop, 2 after")
	t.done()

## Godot's own answer (Unreal refuses it): a call started from inside a stopped answer is a call made after the stop,
## and is sent.
func test_a_call_started_from_inside_a_stopped_answer_is_sent(t) -> void:
	var fake := Held.new().then(200, "{}").then(200, "{\"id\":\"w\",\"name\":\"W\"}")
	var client := _client(fake)
	var box := {}
	_go(box, func():
		var r := await client.get_world()
		if r.error != null and r.error.kind == OWApiError.STOPPED:
			return await client.get_world()
		return null)
	client.stop()
	t.eq(fake.calls.size(), 2, "the retry was sent")
	fake.flush()
	var r: Variant = box.get("value")
	t.ok(r is OWClient.Reply and r.ok, "and answered (got %s)" % _why(r))
	t.done()

# -- Two steps: the upload --------------------------------------------------------------------------------------------

func test_stop_during_an_uploads_ticket_never_sends_the_bytes(t) -> void:
	var fake := Held.new().then(201, TICKET).then(201, UPLOADED)
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await client.upload_image(PackedByteArray([1, 2, 3, 4])))
	t.eq(fake.calls.size(), 1, "the ticket in flight")
	client.stop()
	t.eq(box.get("answers"), 1, "answered at the stop")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	fake.flush()
	t.eq(fake.calls.size(), 1, "the bytes were never sent")
	t.done()

func test_stop_during_an_uploads_bytes_answers_once_and_names_no_ticket(t) -> void:
	var fake := Held.new().then(201, TICKET).then(201, UPLOADED)
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await client.upload_image(PackedByteArray([1, 2, 3, 4])))
	fake.next()
	t.eq(fake.calls.size(), 2, "the bytes in flight")
	client.stop()
	var r: Variant = box.get("value")
	t.ok(_stopped(r), "STOPPED (got %s)" % _why(r))
	if _stopped(r):
		t.ok(r.error.message.contains("https://upload.example/v1/upload"), "names the host: %s" % r.error.message)
		t.ok(r.error.message.contains("may still have landed"), "the bytes had gone out")
		t.ok(not r.error.message.contains("tkt.sig"), "never the ticket")
	fake.flush()
	t.eq(box.get("answers"), 1, "")
	t.done()

# -- Sync -----------------------------------------------------------------------------------------------------------------

func test_stop_mid_baseline_puts_the_cache_back_with_its_cursor_and_lets_go(t) -> void:
	var cache := _cache_at_five()
	var fake := Held.new().then(200, _head(9))
	for i in OWTypes.slugs().size():
		fake.then(200, _page([ID_B]) if i == 0 else EMPTY_PAGE)
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await OWSync.baseline(client, cache))
	fake.step(3)
	t.eq(fake.calls.size(), 4, "the tip and two types answered, the third in flight")
	t.ok(cache.syncing, "")
	client.stop()
	t.eq(box.get("answers"), 1, "the sync answered at the stop")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	t.eq(cache.count(), 1, "the cache as it was")
	t.ok(cache.has(ID_A) and not cache.has(ID_B), "")
	t.eq(cache.cursor, 5, "its cursor")
	t.eq(cache.cursor_token, "5", "")
	t.ok(not cache.syncing, "and the cache is let go")
	fake.flush()
	t.eq(fake.calls.size(), 4, "nothing more sent")
	var next := Held.new().then(200, _head(9))
	next.then(200, "{\"cursor\":\"9:x\",\"has_more\":false,\"head\":9,\"epoch\":null,\"changes\":[]}")
	var after := {}
	_go(after, func(): return await OWSync.incremental(_client(next), cache))
	next.flush()
	t.ok(after.get("value") is OWClient.Reply and after["value"].ok, "the next sync runs (got %s)" % _why(after.get("value")))
	t.done()

func test_stop_from_on_type_ends_the_baseline_and_puts_the_cache_back(t) -> void:
	var cache := _cache_at_five()
	var fake := Held.new().then(200, _head(9)).then(200, _page([ID_B]))
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await OWSync.baseline(client, cache, func(_type, _n): client.stop()))
	fake.step(2)
	t.eq(box.get("answers"), 1, "answered when on_type stopped it")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	t.eq(fake.calls.size(), 2, "the second type was never asked for")
	t.eq(cache.count(), 1, "put back")
	t.eq(cache.cursor, 5, "")
	t.ok(not cache.syncing, "")
	fake.flush()
	t.done()

func test_stop_mid_incremental_leaves_the_cursor_and_lets_go(t) -> void:
	var cache := _cache_at_five()
	var fake := Held.new().then(200, _head(9))
	fake.then(200, "{\"cursor\":\"7:x\",\"has_more\":true,\"head\":9,\"epoch\":null,\"changes\":[{\"op\":\"delete\",\"type\":\"character\",\"id\":\"%s\",\"change_seq\":7}]}" % ID_A)
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await OWSync.incremental(client, cache))
	fake.step(2)
	t.eq(fake.calls.size(), 3, "the tip and one feed page answered, the next in flight")
	client.stop()
	t.eq(box.get("answers"), 1, "")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	t.eq(cache.cursor, 5, "the cursor unmoved: the next sync replays from where this one began")
	t.eq(cache.cursor_token, "5", "")
	t.ok(not cache.syncing, "")
	fake.flush()
	t.eq(fake.calls.size(), 3, "nothing more sent")
	t.done()

# -- Folder export --------------------------------------------------------------------------------------------------------

func test_stop_ends_a_folder_export_whose_me_was_in_flight_writing_nothing(t) -> void:
	var folder := P.TMP + "/stop-export-me"
	var fake := Held.new().then(200, "{\"id\":\"w\",\"name\":\"W\"}")
	var client := _client(fake)
	var box := {}
	_go(box, func(): return await OWFolderExport.export(client, folder))
	fake.next()
	t.eq(fake.calls.size(), 2, "the world read, /me in flight")
	client.stop()
	t.eq(box.get("answers"), 1, "the export answered at the stop")
	var report: Variant = box.get("value")
	t.ok(report is OWFolderExport.Report and not report.ok, "not ok")
	if report is OWFolderExport.Report:
		t.ok(report.message.contains("stopped"), "says it was stopped: %s" % report.message)
	fake.flush()
	t.eq(fake.calls.size(), 2, "no type was listed")
	t.ok(not DirAccess.dir_exists_absolute(folder), "nothing was written")
	t.done()

func test_stop_from_on_progress_after_the_last_type_writes_nothing(t) -> void:
	var folder := P.TMP + "/stop-export-last"
	var fake := Held.new().then(200, "{\"id\":\"w\",\"name\":\"W\"}").then(200, "{\"role\":\"owner\"}")
	var client := _client(fake)
	var box := {}
	var on_progress := func(_type, done, total):
		if done == total:
			client.stop()
	_go(box, func(): return await OWFolderExport.export(client, folder, {"on_progress": on_progress}))
	fake.flush()
	t.eq(fake.calls.size(), 2 + OWTypes.slugs().size(), "every type was read")
	var report: Variant = box.get("value")
	t.ok(report is OWFolderExport.Report and not report.ok, "not ok")
	t.ok(not DirAccess.dir_exists_absolute(folder), "nothing was written")
	t.done()

# -- The owner --------------------------------------------------------------------------------------------------------

func test_the_owner_leaving_the_tree_stops_its_client(t) -> void:
	await t.tree.process_frame   # out of the runner's _init: the root enters the tree at the first frame
	var node := Node.new()
	t.tree.root.add_child(node)
	t.ok(node.is_inside_tree(), "the owner is in the tree")
	var fake := Held.new()
	var client := _client(fake, {"owner": node})
	t.eq(client.error, "", "built")
	var box := {}
	_go(box, func(): return await client.list_all("character"))
	node.free()
	t.eq(box.get("answers"), 1, "answered as the owner left")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	fake.flush()
	t.eq(fake.calls.size(), 1, "")
	t.done()

func test_the_owner_is_a_node(t) -> void:
	var c := OWClient.new({"api_key": "ow_r_x", "owner": RefCounted.new()})
	t.ok(c.error.contains("owner"), "refused: %s" % c.error)
	var d := OWClient.new({"api_key": "ow_r_x", "owner": "scene"})
	t.ok(d.error.contains("owner"), "refused: %s" % d.error)
	t.done()

func test_an_owner_that_outlives_its_client_is_harmless(t) -> void:
	var node := Node.new()
	t.tree.root.add_child(node)
	var client := _client(Held.new(), {"owner": node})
	t.eq(node.tree_exiting.get_connections().size(), 1, "the client listens for its owner leaving")
	client = null
	node.free()
	t.done()

# -- The real transport ---------------------------------------------------------------------------------------------------

## A listener on 127.0.0.1 polled on the test's own frames: it takes one connection, reads its request and never
## answers; [method closed] says when the client has closed it.
class Silent:
	var server := TCPServer.new()
	var peer: StreamPeerTCP
	var got := PackedByteArray()
	func start() -> int:
		return server.get_local_port() if server.listen(0, "127.0.0.1") == OK else 0
	func poll() -> void:
		if peer == null and server.is_connection_available():
			peer = server.take_connection()
		if peer != null:
			peer.poll()
			var n := peer.get_available_bytes() if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED else 0
			if n > 0:
				got.append_array(peer.get_data(n)[1])
	func asked() -> bool:
		for i in range(got.size() - 3):
			if got[i] == 13 and got[i + 1] == 10 and got[i + 2] == 13 and got[i + 3] == 10:
				return true
		return false
	func closed() -> bool:
		if peer == null:
			return false
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return true
		# A peer closed by the other side reads as connected until a read finds the end.
		var r: Array = peer.get_partial_data(1)
		return r[0] != OK
	func stop() -> void:
		if peer != null:
			peer.disconnect_from_host()
		server.stop()

func _real_stop(t, by_owner: bool) -> void:
	# Out of the runner's _init: there the transport finds no SceneTree to wait on and polls without yielding, so
	# nothing else runs until its answer or its timeout (OWHttpTransport's class description).
	await t.tree.process_frame
	var s := Silent.new()
	var port := s.start()
	if port == 0:
		t.fail("no port to listen on")
		t.done()
		return
	var http := OWHttpTransport.new()
	http.timeout_sec = 10.0
	var node := Node.new()
	t.tree.root.add_child(node)
	var config := {"api_key": "ow_r_x", "base_url": "http://127.0.0.1:%d/api/v2" % port, "transport": http}
	if by_owner:
		config["owner"] = node
	var client := OWClient.new(config)
	var box := {}
	_go(box, func(): return await client.get_world())
	var until := Time.get_ticks_msec() + 5000
	while not s.asked() and Time.get_ticks_msec() < until:
		s.poll()
		await t.tree.process_frame
	t.ok(s.asked(), "the request reached the listener")
	var at := Time.get_ticks_msec()
	if by_owner:
		node.free()
	else:
		client.stop()
		node.free()
	t.eq(box.get("answers"), 1, "answered at the stop")
	t.ok(_stopped(box.get("value")), "STOPPED (got %s)" % _why(box.get("value")))
	var frames := 0
	while not s.closed() and frames < 600:
		await t.tree.process_frame
		frames += 1
	var ms := Time.get_ticks_msec() - at
	t.ok(s.closed(), "the connection closed")
	t.ok(frames <= 3, "within 3 frames of the stop, not at the timeout (%d frames, %d ms)" % [frames, ms])
	t.eq(box.get("answers"), 1, "answered once")
	s.stop()
	t.done()

func test_the_real_transport_closes_its_connection_at_the_next_poll_after_stop(t) -> void:
	await _real_stop(t, false)

func test_the_real_transport_closes_its_connection_when_the_owner_leaves(t) -> void:
	await _real_stop(t, true)
