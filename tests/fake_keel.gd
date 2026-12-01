extends "res://tests/fake_transport.gd"
## A scripted keel for the sign-in's tests: answers by method and path (the query ignored), records every request, and
## can hold an answer until the test calls [method release], or forever (a stalled request). A request with no route
## answers no answer, saying so, so a stray call is loud. Nothing reaches a network.

signal released

const BASE := "https://keel.test/api/v2"
## The token the exchange mints here. Fake, and never a real one.
const TOKEN := "ow_a_new"
## The exchange's 200 on the games' entry, key for key as keel writes it (accounts/signin_api.py, the exchange's body):
## the end 720 hours out, written by Python's isoformat with its microseconds.
const GRANTED := {"token": TOKEN, "token_id": "t1", "token_type": "bearer",
	"expires_at": "2026-12-30T20:50:00.123456+00:00", "account": {"id": "u1", "username": "ann"}, "scope": "world:read"}

var _routes: Array = []

## Answers [param method] [param path] (after [constant BASE]) with this status, body and headers, every time.
func route(method: String, path: String, answer_status: int, answer_body: String, answer_headers := {}) -> void:
	_routes.append({"method": method, "path": path, "status": answer_status, "body": answer_body,
		"headers": answer_headers, "failure": "", "hold": false})

## Answers no answer, with the transport's reason (a dropped connection).
func route_fail(method: String, path: String, reason: String) -> void:
	_routes.append({"method": method, "path": path, "status": 0, "body": "", "headers": {}, "failure": reason,
		"hold": false})

## As [method route], but the answer waits for [method release]; without it, it never comes.
func route_held(method: String, path: String, answer_status: int, answer_body: String, answer_headers := {}) -> void:
	route(method, path, answer_status, answer_body, answer_headers)
	_routes[-1]["hold"] = true

## The exchange answers [constant GRANTED], with [param changes] set and the keys in [param drop] left out.
func grant(changes := {}, drop := []) -> void:
	var body := GRANTED.duplicate(true)
	for k in changes:
		body[k] = changes[k]
	for k in drop:
		body.erase(k)
	route("POST", "/auth/token", 200, JSON.stringify(body))

func release() -> void:
	released.emit()

## The requests sent to [param method] [param path], in order.
func sent(method: String, path: String) -> Array:
	return calls.filter(func(r): return r.method == method and _path(r.url) == path)

static func _path(url: String) -> String:
	return url.trim_prefix(BASE).get_slice("?", 0)

func send(request: OWTransport.Request) -> OWTransport.Response:
	calls.append(request)
	var path := _path(request.url)
	for r in _routes:
		if r["method"] == request.method and r["path"] == path:
			if r["hold"]:
				await released
			var out := OWTransport.Response.new()
			out.status = r["status"]
			out.body = r["body"]
			out.headers = r["headers"]
			out.failure = r["failure"]
			return out
	var miss := OWTransport.Response.new()
	miss.failure = "fake keel: no route for %s %s" % [request.method, path]
	return miss
