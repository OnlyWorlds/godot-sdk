extends RefCounted
## OWClient.backlinks: one page of GET /{type}/{id}/backlinks, what links to an element, through a fake transport. Its
## query, its path, its options fence and the page it reads. The world reads of an account token and of no key are
## test_client.gd's sweep; the keys held to keel's document are test_client_wire.gd's. Mirrors the TypeScript SDK's
## backlinks (4.235.0) and the Unity SDK's OWBacklinksTests.

const Fake := preload("res://tests/fake_transport.gd")
const BASE := "https://example.test/api/v2"

func _make(fake, page_size := 0) -> OWClient:
	var config := {"api_key": "ow_r_test", "base_url": BASE, "transport": fake}
	if page_size > 0:
		config["page_size"] = page_size
	return OWClient.new(config)

func test_bare_sends_the_clients_page_size_and_nothing_else(t) -> void:
	var fake = Fake.new()
	fake.body = "{\"data\":[],\"has_more\":false,\"next_cursor\":null}"
	var r: OWClient.Reply = await _make(fake, 50).backlinks("location", "l1")
	t.ok(r.ok, "answered (%s)" % r.error)
	t.eq(fake.last().method, "GET", "")
	t.eq(fake.last().url, BASE + "/location/l1/backlinks?limit=50", "the route, the page size alone")
	t.eq(fake.last().headers.get("API-Key"), "ow_r_test", "")
	t.done()

func test_every_option_goes_in_the_typescript_sdks_order_fields_joined_by_commas(t) -> void:
	var fake = Fake.new()
	fake.body = "{\"data\":[],\"has_more\":false}"
	await _make(fake).backlinks("location", "l1", {"view_as": "public", "cursor": "c 2", "limit": 7,
		"fields": ["name", "birthplace"], "field": "location", "source_type": "character"})
	t.eq(fake.last().url, BASE + "/location/l1/backlinks?source_type=character&field=location&fields=name%2Cbirthplace"
		+ "&limit=7&cursor=c%202&as=public", "")
	t.done()

func test_refusals_send_nothing(t) -> void:
	# The TypeScript SDK's options fence (test/options.test.mjs, backlinks#2): an option it does not name is refused
	# before anything is sent; so is a value of the wrong type, and a type or an id that is not one path segment.
	var cases := [
		[["location", "l1", {"sourceType": "character"}], "unknown option 'sourceType'"],
		[["location", "l1", {"world": "w2"}], "unknown option 'world'"],
		[["location", "l1", {"limit": "5"}], "limit is an int"],
		[["location", "l1", {"fields": "name"}], "fields is an Array"],
		[["location", "l1", {"source_type": 3}], "source_type is a String"],
		[["location", "a/b", {}], "not one path segment"],
		[["", "l1", {}], "not one path segment"],
	]
	for case in cases:
		var fake = Fake.new()
		var a: Array = case[0]
		var r: OWClient.Reply = await _make(fake).backlinks(a[0], a[1], a[2])
		t.ok(r.error != null and r.error.kind == OWApiError.REFUSED and r.error.message.contains(case[1]),
			"%s: %s (got %s)" % [a, case[1], r.error])
		t.eq(fake.calls.size(), 0, "%s: nothing sent" % [a])
	t.done()

func test_the_first_page_reads_its_rows_their_marks_the_counts_and_the_total(t) -> void:
	var fake = Fake.new()
	fake.body = ("{\"data\":[{\"id\":\"c1\",\"type\":\"character\",\"name\":\"Mira\",\"supertype\":\"ferrywoman\","
		+ "\"subtype\":\"\",\"via\":[\"location\",\"birthplace\"],\"known_of\":true,\"x_record\":\"ledger\","
		+ "\"birthplace\":\"l1\"},{\"id\":\"p1\",\"type\":\"pin\",\"name\":\"Ostvik\",\"supertype\":\"\",\"subtype\":\"\","
		+ "\"via\":[\"element\"],\"hidden\":true}],\"has_more\":true,\"next_cursor\":\"n1\",\"counts\":{\"character\":"
		+ "{\"elements\":1,\"fields\":{\"location\":1,\"birthplace\":1}},\"pin\":{\"elements\":1,\"fields\":{\"element\":1}},"
		+ "\"event\":{\"elements\":0,\"fields\":{}}},\"total\":2}")
	var r: OWClient.Reply = await _make(fake).backlinks("location", "l1")
	t.ok(r.ok, "answered (%s)" % r.error)
	var page: OWClient.Backlinks = r.value
	t.eq(page.data.size(), 2, "")
	var mira: OWClient.BacklinkRow = page.data[0]
	t.eq([mira.id, mira.type, mira.name, mira.supertype, mira.subtype], ["c1", "character", "Mira", "ferrywoman", ""], "")
	t.eq(mira.via, ["location", "birthplace"], "")
	t.eq(mira.known_of, true, "")
	t.eq(mira.hidden, null, "a row that does not say")
	t.eq(mira.extra, {"x_record": "ledger", "birthplace": "l1"}, "a mark, and a key asked for with fields, kept")
	t.eq(page.data[1].hidden, true, "")
	t.eq(page.data[1].via, ["element"], "a Pin's element")
	t.ok(page.has_more, "")
	t.eq(page.next_cursor, "n1", "")
	t.eq(page.total, 2, "")
	t.eq(page.counts.keys(), ["character", "pin", "event"], "")
	t.eq(page.counts["character"].elements, 1, "")
	t.eq(page.counts["character"].fields, {"location": 1, "birthplace": 1}, "")
	t.eq(page.counts["event"].elements, 0, "zeros included")
	t.done()

func test_a_later_page_has_no_counts_and_no_total(t) -> void:
	var fake = Fake.new()
	fake.body = "{\"data\":[],\"has_more\":false,\"next_cursor\":null}"
	var page: OWClient.Backlinks = (await _make(fake).backlinks("location", "l1", {"cursor": "n1"})).value
	t.eq(page.counts, null, "")
	t.eq(page.total, null, "")
	t.eq(page.next_cursor, "", "")
	t.ok(not page.has_more, "")
	t.eq(page.data, [], "")
	t.done()
