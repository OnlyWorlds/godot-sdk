class_name OWLinkListener
extends RefCounted
## A listener on 127.0.0.1, never another interface, for address links (an [code]ow://[/code] link, or the site's
## address for an element) clicked outside the game. A link clicked in a browser reaches a running game through a
## small forwarder the operating system runs ([code]addons/onlyworlds/ow-link/[/code], for Windows, registered by you),
## which hands it to this listener on the loopback interface.
##
## [codeblock]
## var listener := OWLinkListener.new(47616, func(link: OWAddress.Reading): show_element(link.world, link.type, link.id))
## var refusal := listener.start()   # "" when listening; "port_taken" when another game or editor has the port
## ...
## listener.stop()
## [/codeblock]
##
## The protocol is one line each way, the Unity SDK's own. A sender connects to 127.0.0.1:<port> and writes one address
## as UTF-8, ended by [code]"\n"[/code] ([constant MAX_LINE_BYTES] at most before it). The listener answers
## [code]ok[/code] when it read an address and handed it on, or [code]refused <reason>[/code], then closes. It can only
## deliver an address: no other verb, no file, no process.
##
## A connection carries one line, read whole by [method OWAddress.parse_link], so a line the address profile refuses
## is answered with the profile's own word and goes no further. An HTTP request a web page sends to the port is such a
## line ([code]GET / HTTP/1.1[/code] is no address).
##
## It runs on the main thread with no thread of its own: [method poll] takes the waiting connections and reads what
## has arrived, never waiting for more. While the main loop is a [SceneTree], [method start] connects [method poll] to
## [signal SceneTree.process_frame], so it is polled every frame; with another main loop, call [method poll] yourself.
## An accepted address reaches [code]on_link[/code] through [code]dispatch[/code], by default
## [method Callable.call_deferred] (at the end of the frame, outside the poll). A dispatch that declines (returns
## anything but [code]true[/code]) is answered [constant NO_RECEIVER], so the sender can try the next port.
##
## Unlike Unity's, a line is ended only by its [code]"\n"[/code]: Godot cannot see that a sender closed its side and
## still answer it, so a sender that closes before its newline is answered [constant NO_LINE] at the timeout, and
## nothing is handed on. [method try_send] and the forwarder always end the line.
##
## Two games, or a game and the editor, may run at once: a port already taken is [constant PORT_TAKEN] from
## [method start]. Stop the listener when you are done with it; the last reference to it going stops it too.

## The longest line the listener reads, in bytes, without its line ending.
const MAX_LINE_BYTES := 4096
## How long one connection may take to deliver its line, and a sender to hear its answer, in milliseconds.
const DEFAULT_TIMEOUT_MS := 2000
## The one interface it listens on.
const ADDRESS := "127.0.0.1"
## The answer to a line whose address was handed on.
const ACCEPTED := "ok"
## The answer to any other line starts with this, then names the refusal: one of the address profile's
## ([constant OWAddress.REFUSALS]) or one of the three below.
const REFUSED_PREFIX := "refused "

## The line ran past [constant MAX_LINE_BYTES] bytes.
const TOO_LONG := "too_long"
## No whole line arrived before the timeout.
const NO_LINE := "no_line"
## The address was read, but the dispatch did not take it.
const NO_RECEIVER := "no_receiver"

## Start: the port is held by another listener or process (another game, the editor), or reserved.
const PORT_TAKEN := "port_taken"
## Start: the port is not 0 to 65535.
const BAD_PORT := "bad_port"
## Start: this listener is already running.
const RUNNING := "running"
## Start: the platform has no sockets here (the web), or the socket failed for another reason.
const UNAVAILABLE := "unavailable"
## Start: [code]on_link[/code] takes neither one argument nor two, or the timeout is not above 0. (Unity throws for
## these when the listener is made.)
const BAD_ARGUMENT := "bad_argument"

## The most connections served at once; more wait, unread, until one is done.
const MAX_CONNECTIONS := 8
## The most bytes read past a refusal, so closing does not reset the connection before the answer.
const _DRAIN_BYTES := 65536
## How long that read may take, in milliseconds.
const _DRAIN_MS := 200

var _requested_port: int
var _on_link: Callable
var _dispatch: Callable
var _timeout_ms: int
var _server: TCPServer
var _connections: Array[_Connection] = []
var _polled_by: SceneTree

## One connection: the bytes read so far, and when it must have its line; then its answer's drain.
class _Connection:
	var peer: StreamPeerTCP
	var got := PackedByteArray()
	var deadline := 0
	var draining := false
	var drained := 0

## A listener for [param port] on 127.0.0.1 (0: a free port the system picks; read [method get_port]).
## [param on_link] receives each accepted address: [code]func(link: OWAddress.Reading)[/code], or
## [code]func(link: OWAddress.Reading, text: String)[/code] for the line as received beside it (its ending stripped:
## what a paste of the link would carry, kept for a reading that cannot be written back, such as a site address that
## names its world by slug). [param dispatch] is called with the call to [param on_link] as a Callable of no
## arguments and returns [code]true[/code] once it has queued or made it; anything else is answered
## [constant NO_RECEIVER]. Left out, the call is deferred to the end of the frame. [param timeout_ms] is how long one
## connection may take to deliver its line.
func _init(port: int, on_link: Callable, dispatch: Callable = Callable(), timeout_ms: int = DEFAULT_TIMEOUT_MS) -> void:
	_requested_port = port
	_on_link = on_link
	_dispatch = dispatch
	_timeout_ms = timeout_ms

func _notification(what: int) -> void:
	# The last reference went. A method of this object can no longer be called here, so the members are closed in
	# place; the frame signal lets go of a freed object by itself.
	if what == NOTIFICATION_PREDELETE:
		for c in _connections:
			c.peer.disconnect_from_host()
		if _server != null:
			_server.stop()

## The port it listens on while running; 0 when stopped.
func get_port() -> int:
	return _server.get_local_port() if _server != null else 0

## The address it listens on while running, always [constant ADDRESS]; "" when stopped.
func get_address() -> String:
	return ADDRESS if _server != null else ""

## True between a [method start] that answered "" and [method stop].
func is_running() -> bool:
	return _server != null

## Binds 127.0.0.1 and starts listening. "" when it listens; otherwise the refusal, one of [constant RUNNING],
## [constant BAD_PORT], [constant BAD_ARGUMENT], [constant PORT_TAKEN] or [constant UNAVAILABLE].
func start() -> String:
	if _server != null:
		return RUNNING
	if _requested_port < 0 or _requested_port > 65535:
		return BAD_PORT
	var takes := _on_link.get_argument_count() if _on_link.is_valid() else -1
	if (takes != 1 and takes != 2) or _timeout_ms <= 0:
		return BAD_ARGUMENT
	if OS.has_feature("web"):
		return UNAVAILABLE

	var server := TCPServer.new()
	var err := server.listen(_requested_port, ADDRESS)
	if err != OK:
		server.stop()
		# Godot answers a taken port, and on Windows a reserved one, as ERR_ALREADY_IN_USE; the rest is the socket's.
		return PORT_TAKEN if err == ERR_ALREADY_IN_USE else UNAVAILABLE
	_server = server
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		_polled_by = loop
		_polled_by.process_frame.connect(poll)
	return ""

## Stops listening and frees the port; connections still open are closed unanswered. Safe to call when stopped.
func stop() -> void:
	_close()

func _close() -> void:
	if _polled_by != null:
		if _polled_by.process_frame.is_connected(poll):
			_polled_by.process_frame.disconnect(poll)
		_polled_by = null
	for c in _connections:
		c.peer.disconnect_from_host()
	_connections.clear()
	if _server != null:
		_server.stop()
		_server = null

## Takes the connections waiting, reads what has arrived on each, and answers each whose line is whole or whose time
## is up. Never waits for bytes. Called every frame while the main loop is a [SceneTree]; call it yourself otherwise.
func poll() -> void:
	if _server == null:
		return
	while _connections.size() < MAX_CONNECTIONS and _server.is_connection_available():
		var c := _Connection.new()
		c.peer = _server.take_connection()
		c.peer.set_no_delay(true)
		c.deadline = Time.get_ticks_msec() + _timeout_ms
		_connections.append(c)
	var done: Array[_Connection] = []
	for c in _connections:
		if c.draining:
			if _drain(c):
				done.append(c)
		elif _read(c):
			done.append(c)
		if _server == null:
			return   # the dispatch stopped the listener
	for c in done:
		c.peer.disconnect_from_host()
		_connections.erase(c)

# True when the connection is done with. Reads only what has arrived: a read that met the sender's close would close
# this end too, and the answer could no longer go.
func _read(c: _Connection) -> bool:
	if c.peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
		return true
	var cap := MAX_LINE_BYTES + 2   # the line, then "\r\n"
	var n := c.peer.get_available_bytes()
	if n > 0:
		var from := c.got.size()
		var r: Array = c.peer.get_partial_data(mini(n, cap - from))
		if r[0] != OK:
			return true
		c.got.append_array(r[1])
		var newline := c.got.find(10, from)
		if newline >= 0:
			_answer(c, _take(c.got.slice(0, newline)))
		elif c.got.size() >= cap:
			_answer(c, REFUSED_PREFIX + TOO_LONG)
		return false
	if Time.get_ticks_msec() >= c.deadline:
		_answer(c, REFUSED_PREFIX + NO_LINE)
	return false

# The answer to one whole line, its "\n" gone: the address handed on, or the refusal.
func _take(line: PackedByteArray) -> String:
	if line.size() > 0 and line[line.size() - 1] == 13:
		line = line.slice(0, line.size() - 1)
	if line.size() > MAX_LINE_BYTES:
		return REFUSED_PREFIX + TOO_LONG
	# A leading UTF-8 BOM: the engine's decoding drops it, where the Unity SDK keeps it as U+FEFF, which no address
	# starts with. Refused as Unity refuses it.
	if line.size() >= 3 and line[0] == 0xEF and line[1] == 0xBB and line[2] == 0xBF:
		return REFUSED_PREFIX + "not_an_address"
	var text := line.get_string_from_utf8()
	var reading := OWAddress.parse_link(text)
	if not reading.ok:
		return REFUSED_PREFIX + reading.reason
	var work := _on_link.bind(reading) if _on_link.get_argument_count() == 1 else _on_link.bind(reading, text)
	var taken: Variant
	if _dispatch.is_valid():
		taken = _dispatch.call(work)
	else:
		work.call_deferred()
		taken = true
	return ACCEPTED if typeof(taken) == TYPE_BOOL and taken else REFUSED_PREFIX + NO_RECEIVER

func _answer(c: _Connection, answer: String) -> void:
	c.peer.put_data((answer + "\n").to_utf8_buffer())
	c.draining = true
	c.deadline = Time.get_ticks_msec() + _DRAIN_MS

# Reads what the sender still has in flight (a line past the cap), briefly, then lets the connection close: closing
# with bytes unread resets it, and the answer can be lost. True when the connection is done with.
func _drain(c: _Connection) -> bool:
	if c.peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
		return true
	if Time.get_ticks_msec() >= c.deadline or c.drained >= _DRAIN_BYTES:
		return true
	var n := c.peer.get_available_bytes()
	# All that has arrived, up to what the drain may still take: one piece a frame could leave a fast sender's bytes
	# unread when the time runs out.
	var r: Array = c.peer.get_partial_data(mini(maxi(n, 1), _DRAIN_BYTES - c.drained))
	if r[0] != OK:
		return true   # the sender closed: it has its answer
	c.drained += (r[1] as PackedByteArray).size()
	return false

## Sends [param link] to a listener on 127.0.0.1:[param port] and answers the line it said back: [constant ACCEPTED],
## or [constant REFUSED_PREFIX] and a reason; "" when nothing answered (no listener, a timeout), or when the link holds
## a line break, the port is not 1 to 65535 or the timeout is not above 0, and nothing was sent. It blocks the calling
## thread for up to [param timeout_ms]: never call it on the thread that polls a listener it sends to.
static func try_send(port: int, link: String, timeout_ms: int = DEFAULT_TIMEOUT_MS) -> String:
	if link.contains("\n") or link.contains("\r"):
		return ""
	if port <= 0 or port > 65535 or timeout_ms <= 0:
		return ""
	var deadline := Time.get_ticks_msec() + timeout_ms
	var peer := StreamPeerTCP.new()
	if peer.connect_to_host(ADDRESS, port) != OK:
		return ""
	while peer.get_status() == StreamPeerSocket.STATUS_CONNECTING:
		if Time.get_ticks_msec() >= deadline:
			peer.disconnect_from_host()
			return ""
		OS.delay_msec(1)
		peer.poll()
	if peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
		return ""
	peer.set_no_delay(true)
	if peer.put_data((link + "\n").to_utf8_buffer()) != OK:
		peer.disconnect_from_host()
		return ""
	var got := PackedByteArray()
	while got.size() < 256 and Time.get_ticks_msec() < deadline:
		peer.poll()
		var n := peer.get_available_bytes()
		if n > 0:
			got.append_array(peer.get_partial_data(mini(n, 256 - got.size()))[1])
			if got.find(10) >= 0:
				break
		elif peer.get_status() != StreamPeerSocket.STATUS_CONNECTED:
			break
		else:
			OS.delay_msec(1)
	peer.disconnect_from_host()
	var newline := got.find(10)
	if newline < 0:
		return ""
	return got.slice(0, newline).get_string_from_utf8().trim_suffix("\r")
