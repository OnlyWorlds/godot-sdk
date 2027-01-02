# OnlyWorlds SDK for Godot: reference

What each part of the addon does, call by call, and which part of the OnlyWorlds standard it is held to. The
[README](../README.md) has the install and a first run.

Words used below:

- **the server**: the server behind onlyworlds.com. Its v2 API is what `OWClient` calls; "as the server serves it"
  means as it answers.
- **schema-dist**: the [schema distribution](https://github.com/OnlyWorlds/schema-dist), the published form of the
  standard: the 22 element types, and the **profiles** (`profiles/*.md`), each a shared reading of one thing (a lens, a
  map's space, a calendar) with a fixture of cases every SDK must answer the same way. This addon vendors one release
  of it in `codegen/schema-dist/`.
- **serial**: a schema-dist release number (`v0.34.1-dist.145` is serial 145). "Since serial 110" means the profile
  gained that rule in that release.
- **rung**: the reader's standing in a world, which decides what it is served: `owner`, `co-builder`, `contributor`,
  `guest` or `public` (the owner and a co-builder are the world's keepers).
- **known-of stub**: an element a reader may know exists but not read: its id, type, name and public fields, nothing
  else.

## A tour

Fragments, one call per line: `world_id`, `bodies`, `lens_id`, `ids` and the like stand for your own values. The
[README](../README.md#first-run) has a script that runs as written.

```gdscript
var world := OWWorld.read_folder("res://worlds/moppetopia")
for pin: OWPin in world.of_type("pin"):
    print(pin.name, " at ", pin.x, ",", pin.y)          # x, y from the map's bottom-left

var r := OWWorldArchive.read_file("moppetopia.owworld")  # every archive rule of the folder format; r.reason on a refusal
if r.ok:
    var w := r.to_world()
var x := OWWorldExport.read_file("user://my-world.json")   # the download from a world's page; x.reason on a refusal
if x.ok:
    var w := x.to_world()                                    # as a folder reads; x.to_cache() a frozen cache
OWWorldArchive.pack("res://worlds/moppetopia", "user://moppetopia.owworld")
# A pack is a copy: every element, hidden ones included, without the author fields (created_by, changed_by, changed_via,
# changed_client, doors, came_in); include_author_fields, its fifth argument, keeps them. For somebody else, a share:
var share := OWWorldArchive.pack("res://worlds/moppetopia", "user://for-a-friend.owworld", false, false, false, false)
print(share.hidden_left_out, share.unread_left_out, share.media_left_out)   # what stayed home, by path; not in the file
# Records that records/RECORDS.json marks private stay out of both, unless include_private, the fourth argument (of
# OWWorld.pack, the last). A list called records.json is refused (share.ok false, name_case in share.message): rename it,
# or ask for the private ones too.

var link := OWAddress.parse_link("ow://character/019a1f3c-2b4e-7d10-8c3a-6f2e9b0d4a71@302")   # link.reason on a refusal
var url := OWAddress.element_address(OWAddress.HUMAN, world_id, "pin", pin.id).address

var world := {"elements": bodies, "now": 1200}                 # bodies as the owner is served them
var seen := OWLens.resolve(world, lens_id, {"rung": "guest", "whole": ids}, {"as_of": 1195})
for row in seen.rows: print(row["name"])                         # seen.cut: what was left out, by reason
var g := OWGraph.world_graph(world, {"rung": "owner"}, {"lens": lens_id})   # nodes, edges, edges_cut
var land := OWLanding.landing_of(g, {"heads": 5})                         # mode, size, clusters, unclustered, gaps
var top := OWLanding.most_linked_of(g, {"per_type": 3})                   # per_type, by_type: a few of each type
var space := OWMapSpace.map_space(bodies)                                  # maps, zones, pins, out: in the Map's pixels
var lay := OWMapSpace.layout_of(map_row, map_rows, pin_rows)               # layout, ground, hand: one Map's layout keys
var view := OWViews.view_of(body)                                          # row, sentence, banners, order: how it is shown
var own := body.keys().filter(func(k): return OWTypes.is_own_field("character", k))   # the world's own fields only
# never `world`, a key the server adds (OWElement.SERVER_FIELDS) or a mark (hidden, known_of, x_served_trimmed)

var cal := OWCalendar.read_value(element.get(OWCalendar.FIELD))   # null: not a calendar, show bare numbers
print(OWCalendar.format_step(cal, 1200))                           # the step in the world's words, or "1200"

var word = OWNames.type_word(world_json, "character", "Agent", true)   # "AI agents", or null: print "Characters"

var where := {"world": world_id, "type": "pin", "id": pin.id}         # or a Reading that names its world
var menu := OWOpeners.openers_for(OWTools.ALL, "element", where, {"audience": "member", "browser": false})
for row in menu.rows: print(row["name"], " ", row["href"], " ", row["state"])   # state: null or "Opens in your browser"

var client := OWClient.new({"api_key": "ow_r_..."})            # client.error: "" when built
var r := await client.list_all("character")                    # r.value, or r.error (an OWApiError)
var copy := await OWFolderExport.export(client, "user://worlds/mine")   # copy.ok, else copy.message (copy.error)
```

## The API client

`OWClient` reads an onlyworlds.com world over its v2 API into the same typed models a folder gives, and writes its
elements back. The reads: `health`, `get_world`, `me`, `members`, `list` (one page), `list_all` (every page),
`get_element`, `backlinks` (a page of what links to an element), `changes` (a page of the change feed) and `changes_head` (its tip, conditional on the last ETag);
`changes({"since": OWClient.KEPT_PLACE})` walks from the place the server keeps for the key, and `keep_my_place`
moves that place once a walk is taken in, for a game that keeps no cursor of its own. The
writes: `create`, `upsert`, `patch`, `delete`, `edit_links` (the one way to change a link array) and `bulk`; the
world's own settings: `patch_world` (only the keys sent; a read body handed back leaves out `WORLD_READ_ONLY_FIELDS`,
and who may change which key is the server's rule). The
proposed changes: `propose`, `list_proposals`, `world_proposals`, `accept_proposal`, `decline_proposal`,
`withdraw_proposal` and `review_new_element`. Images: `create_media_ticket`, `upload_image`, `create_removal_ticket`
and `remove_image`. Files on elements: `list_files`, `world_files`, `create_file_ticket`, `upload_file`,
`file_download_link` and `remove_file`. Each
returns through `await` and answers an `OWClient.Reply`: `value` on success, else `error`. `stop()` ends every call
the client has in flight (below); the config's `owner`, a Node, calls it when that node leaves the tree.

```gdscript
var client := OWClient.new({"api_key": "ow_w_...", "api_pin": "your-pin"})   # a world key; its PIN goes on GET /me only
var page: OWClient.Page = (await client.list("location", {"supertype": "City", "filter": {"parent_location": id}})).value
var r := await client.get_element("character", id, {"expand": ["friends"]})
if r.error and r.error.is_not_found(): print("gone")
var me := (await client.me()).value
var aids := OWCharter.served(me)                                  # the Charter, the Guide, the Domains, the strand
var tip: OWClient.ChangesPage = (await client.changes_head()).value   # tip.unchanged: the server answered 304
var public := OWClient.new({"world": world_id})                  # no key: a public world, as the public reads it
var mine := OWClient.new({"api_key": "ow_a_...", "world": world_id})  # an account token reads the world it names

var made := await client.create("character", {"name": "Ana"}, {"idempotency_key": key})  # the id minted from the key
var r2 := await client.patch("character", made.value.id, {"level": 4}, {"if_match": seq})  # seq: its change_seq
if r2.error and r2.error.is_precondition_failed(): print(r2.error.current())               # someone wrote first
await client.edit_links("character", made.value.id, "friends", {"add": [bo_id]})
var done: OWClient.BulkResult = (await client.bulk([ana, bo], {"atomic": true})).value     # done.failed(): the slots
```

- **Credentials**, as the Unity and TypeScript SDKs send them: a world key (`ow_w_`, `ow_r_`, a 10-digit legacy key)
  as `API-Key`, its PIN as `API-Pin` only on `GET /me` among the reads, and on every request of a legacy key; an
  account token as a Bearer, never with the PIN, with `world=<id>` on the world reads, the roster and the change feed
  (`changes`, `changes_head`: the person's own slice of that world); no key at all on the world reads with
  `world=<id>`. `me` tests a PIN only for a key that can write: beside a key that cannot (a read key, a player's),
  onlyworlds.com never reads one. The health pulse carries no credential. Anything else a client could not send (`me`
  on an account token, the roster or the feed with no key, a world read, the roster or the feed on an account token
  without `world`) is refused before sending, and nothing is sent.
- **Writes**: an element is an `OWElement` (its data is sent) or a Dictionary, and is never changed: the body is a
  copy cleaned as the Unity SDK cleans it (`world`, `type`, `created_at`, `updated_at`, `change_seq` and the
  platform's marks `known_of`, `hidden` and `x_served_trimmed` left out, `hidden` kept on a create, an upsert and a
  bulk item, where `hidden: true` makes the element hidden; a null string field sent as `""`, the wire's one unset;
  every other `x_*` key untouched, the fields a mark names and `left_out_seal` as given), compact, its numbers as
  JavaScript writes them (Godot reads every JSON number as a float; `3.0` goes as `3`). A create or a bulk item
  without an id gets a UUIDv7 (`OWId`), or under an `idempotency_key` the id derived from the key and the position
  (the id the Unity, TypeScript and Python clients derive), so a retry replays. Every write sends the PIN and
  `X-OW-Client` (the config's `client`, `godot-sdk` by default), and `X-OW-Agent` when the config says `agent: true`;
  an account token and a keyless client write nothing. Refused before sending: a known-of stub, an `if_match` that is
  not a whole number, and a value the server would store as another (`patch: character.height is an integer field;
  2.5 would be stored as another value. Nothing was sent.`, and `... is a text field; 12 is not a string`): an
  integer field takes an `int` or a whole `float` (`2.0`), never a `bool`, a text field a `String` or a `StringName`
  (the pin's `element_type` included), each or null; extensions, link fields and a type outside the standard are not
  checked. A link array in a patch is sent as given and replaces the whole array, as in the Unity and
  TypeScript SDKs: to add or remove one id, use `edit_links` (the server's merge).
- **Errors**: one type, `OWApiError`, with a `kind`: `api` (the server's envelope: `status`, `code`, `message`, `param`,
  `doc_url`, `retry_after`), `transport` (no answer, or one cut off while its body was read), `refused` (a caller's
  mistake, nothing sent: an unknown option, a value of the wrong type, `world` beside a world key) and `answer` (a 2xx
  that is not what the route answers; a body cut off is `transport`, a whole one that is not JSON is `answer`) and
  `stopped` (`stop()` ended the call). A write
  that became a proposal is kind `api` with `status` 202 and `error.proposal` the row (`is_proposed()`), as the Unity
  SDK's `OWProposedError` is: the element did not change. A read whose `fields` list names fields its type does not
  have is refused whole in one 422 on `fields`; `error.fields_refusal()` reads every unknown name, the types that have
  each, and the names the type takes. A write refused for a size limit is a 422 `invalid_request` whose
  `error.limit()` names the limit (`element_bytes`, `element_link_ids`, `extensions_bytes`, or a later name; a key of
  the API document's `info.x-ow-limits`), read by `is_element_too_large()`, `is_element_too_many_links()` and
  `is_extensions_too_large()`, on a bulk slot's `error` too; until the server sends the key, `limit()` is null. A link
  refused as `invalid_link` (400) names its element: `error.link_target()` is a `LinkTarget` (`type`, `id`), on a bulk
  slot's `error` too, null on any other error; the server answers alike for an element the world does not hold and
  one the caller may not link to, so it never says which. A write carrying the server's `x_served_trimmed` mark is a
  422 `served_trimmed_not_writable`, read by `is_served_trimmed_not_writable()`; the typed writes leave the mark out,
  so only a hand-made `request` meets it. A write body
  that holds itself is refused, nothing sent, and so is one holding a NaN or an infinity (named with its place, as
  `a request body holds NaN at items[1].element.x_weight, ...`) or one nested more than 256 deep, counted from the
  body's top as sent, the envelope of a bulk or a proposal included (where onlyworlds.com stops reading a body). An
  element may nest at most 16 levels on onlyworlds.com, the element itself the first; a deeper one is sent, and it is
  the server's 422 that names the key.
- **Stopping**: `client.stop()` answers each call in flight at once, before it returns, with kind `stopped`, and a
  late answer from the transport is dropped. A call of many steps sends nothing more: `list_all` asks for no next
  page (also when `on_page` calls `stop()`), an upload whose ticket was out never sends its bytes, `OWSync` leaves its
  cache as a failed sync does (a baseline puts it back whole; an incremental keeps the pages it applied, its cursor
  where it began) and clears `syncing`, `OWFolderExport.export` writes nothing. `OWHttpTransport` closes the connection
  at its next poll (`OWTransport.Request.stopped`; a transport of your own may read it). A stop is no rollback: a
  write that had gone out may still land, and its message says so. The client stays usable: a call made after the
  stop is sent, one started from inside a stopped answer too; a stop with nothing in flight does nothing. To end one
  call and keep another, give each its own client. `OWClient.new({..., "owner": self})` stops the client when the
  node leaves the tree (a `reparent` leaves it too). `OWSignIn.Session.stop()` stays the sign-in's own.
- **Proposed changes**: a proposal waits beside an element for a keeper (the owner or a co-builder); the element does
  not change until one accepts it. `propose(type, id, fields, evidence, {"expires": ..., "idempotency_key": ...})`
  makes one with any member key that reads the element, a read key included; `list_proposals(type, id, options)` and
  `world_proposals(options)` page one element's rows and the world's queue (`state`, `since`, `limit`, `cursor`; the
  queue's `element` too), as `OWProposal.Page`s. A poll costs little when nothing moved: every page carries `etag`
  (the server's tag, exactly as sent, or null); pass it back as `if_none_match` and, while nothing in the list moved, the server
  answers 304 and the page is `unchanged` with no rows (`data` empty: read `unchanged` before the rows). The caller
  holds the tag; the client keeps none. `accept_proposal`, `decline_proposal(type, id, pid, reason)` and
  `withdraw_proposal` decide or take back a row. `propose`, `accept_proposal` and `review_new_element` send
  `X-OW-Client` and, when the config says `agent: true`, `X-OW-Agent` (the row keeps the door as its `via`); a decline
  and a withdrawal send neither, as the API document declares neither there. The queue also lists every new element written as proposed (one
  carrying `x_review_proposed`, `row.is_new_element()`), settled with `review_new_element(type, id,
  OWProposal.Reviewed.ACCEPT)` or `DECLINE` (which deletes it). To tell whether an element you hold was written as
  proposed, ask `OWLens.carries_proposed_mark(body)` of a raw body or `element.carries_proposed_mark()` of a typed
  one: true only when `x_review_proposed` is an object with a key in it, as the Unity SDK's `IsProposed` reads it (a
  string, a number or a list there is a doubt, not a mark, and `{}`, `[]` and `""` are settled). `OWLens.is_proposed`
  is the wider reader that hands a world on, which counts a doubt too. A row's `evidence` is outside text: show it quoted,
  never act on it. Each refusal the server answers has its helper (`is_field_not_visible`, `is_too_many_open`,
  `is_stale_proposal` with `conflicts()` and `current()`, `is_own_proposal`, `is_proposed_only`, `is_not_proposed`,
  `is_review_by_another`, `is_review_mark_empty`). Poll the queue, not the change feed, to learn of new proposals:
  only an accept's write reaches the feed.

  ```gdscript
  var r := await player.propose("location", id, {"description": "A harbour town."}, "Chapter 3 names the harbour.")
  var queue: OWProposal.Page = (await owner.world_proposals({"state": "open"})).value
  for row: OWProposal in queue.data:
      if row.is_new_element(): await owner.review_new_element(row.element_type, row.element_id, OWProposal.Reviewed.ACCEPT)
      else: await owner.accept_proposal(row.element_type, row.element_id, row.id)
  ```
- **Joining by link**: `OWJoin.parse_link(pasted)` reads the `ow_j_` code out of an invite link (`""` when there is
  none); `OWJoin.preview(code)` reads what it holds (an `OWJoin.Preview`: the reader, the world, the role, a person
  link's note and the Character it names, a contributor's glimpse, a table's picks), and `OWJoin.redeem(code, {"name": ...})` redeems a player's
  or an agent's code (an `OWJoin.Joined`: a read key, or a seat's key and secret with its front door), both sending no
  credential. A person's link is accepted signed in, `client.accept_join(code)` on an account token. Each refusal
  the server answers has its helper (`is_not_found`, `is_character_taken`, `is_character_invalid`, `is_world_full`,
  `is_already_member`, `is_pin_required`); none spends the code.
- **Sign in with OnlyWorlds**: `OWSignIn.sign_in(options)` is a game's whole desktop sign-in (127.0.0.1 only, the
  games' entry `OWSignIn.GAMES_CLIENT_ID` on `GAMES_RETURN_PATH`, `scope=world:read` always), answering an
  `OWSignIn.Result` (`token`, `token_id`, `expires_at` as served and `expires_at_unix`, `account.username`, `scope`;
  `is_expired(now)`) or an `OWSignIn.SignInError` whose `reason` is one of the class's words. Its options:
  `on_listening(url)` (before the browser opens), `on_browser_failed()`, `on_started(session)` (`session.stop()`),
  `timeout_sec`, `port`, `open_url`, `transport`, `base_url`; it always signs in on the games' entry. Under it, `OWSignIn.begin(client_id, redirect_uri, {"scope": ...})` (sends nothing) and
  `OWSignIn.complete(begun, url)` (one exchange) take any registered return address; `pkce_challenge` and `base64url`
  are its PKCE. The token's two account routes: `client.list_account_worlds()` (rows as served; a sign-in's token is
  shown no keys) and `client.revoke_account_token(token_id)` (sign-out). `client.create_account_world(name, options)`
  makes a new world on the account (`pin`, `key_name`, `source`, `producer`, each sent only when given) and answers its
  write key once, in `key`; it takes an account token made on the account page, and a sign-in's token is answered 403. `OWApiError.needs_sign_in()` is a 401
  `key_revoked` or `invalid_credentials`: the token is over, offer the sign-in again. The README's "Sign in with
  OnlyWorlds" says what a game shows and keeps.
- **Images and files**: an upload is two steps, a short-lived single-use ticket from the API (a write key and its
  PIN), then the bytes straight to the upload host the ticket names, with the ticket as their Bearer and nothing of
  the client's: no key, no PIN, no media type (the host reads the type from the bytes). `upload_image(bytes,
  {"key": ...})` answers the image's permanent `url`, to set as an element's `image_url` with `patch`;
  `remove_image(key_or_url)` removes one (elements keep their `image_url` until you change it).
  `upload_file(type, id, bytes, {"name": ..., "label": ...})` attaches a file to an element (pdf, text, json, csv,
  yaml, toml, zip, or an image; `OWClient.FILE_EXTENSIONS` and `OWClient.file_kind_of(name)` for a file dialog's
  filters), `list_files` and `world_files` list them (the world's with its `used_bytes` of `cap_bytes`),
  `file_download_link` gives a link that works for 5 minutes (it is the credential: use it at once, never store it),
  and `remove_file` deletes one. Each two-step call takes a `ticket` from its ticket call instead of asking for one.
  Bytes over the ticket's `max_bytes` are a 413 `too_large` before anything is sent, as the host would answer; a
  ticket passed without its fields is refused. Each refusal has its code, and the server's their helpers
  (`is_file_too_large`, `is_files_full`, `is_not_author`, `is_quota_exceeded`). Answers are Dictionaries as served.
  `upload_file`'s `on_progress` is called once, at the end: `HTTPClient` reports no bytes sent along the way. The
  whole upload must finish within the transport's `timeout_sec` (30 s by default): for a large file on a slow
  connection, give the client an `OWHttpTransport` with a higher one. Uploads have not been tested in a web export.

  ```gdscript
  var png := get_viewport().get_texture().get_image().save_png_to_buffer()
  var up := await client.upload_image(png)
  if up.ok: await client.patch("character", id, {"image_url": up.value.url})
  var notes := await client.upload_file("location", id, FileAccess.get_file_as_bytes("user://notes.md"), {"name": "notes.md"})
  var link: String = (await client.file_download_link("location", id, notes.value.fid)).value.url
  ```
- **Options** are Dictionaries, and an unknown key is refused, never dropped (a dropped filter lists everything).
- **The cursor walk** is driven by `has_more`, never by a page's size; it stops at a page with no cursor and refuses a
  page that hands back the cursor it was sent.
- **Transport**: `OWHttpTransport` (Godot's `HTTPClient`, one connection a request, polled between frames, or with
  `blocking` without yielding) by default; any `OWTransport` subclass goes in the config's `transport` (the tests use a
  fake that records each request). Inside a `SceneTree` script's `_init`, before its first frame, TLS does not start:
  await one `process_frame` first. A request's body is a String (JSON) or, for an upload, a `PackedByteArray`, sent
  byte for byte; a transport of your own sends the bytes as they are. A POST, PUT or PATCH with no body says
  `Content-Length: 0`, as fetch does.
- **The wire**: every request the read and write calls make is held to the API document (`tests/data/keel-wire.json`,
  the API document as the Unity SDK reduces it, vendored byte for byte): every path, method, query parameter,
  header and body key one the server declares there; every key the models, the bulk result and the proposal row read one
  the server serves. The uploads' second request goes to the upload host, which that document does not describe: its
  tests hold it to the ticket alone.


## What each reader holds to

- **Writing**: an element nobody edited is written back as the bytes it was read with; an edited one in
  folder spec section 5's form (`OWJson`: key order kept, an integral float written as an integer, JavaScript's
  number layout and escapes). A read element keeps the file it was read from; a new one is written at section 3.2's
  name, `<slug>--<id tail>.json` (`OWUnicode.file_slug(name)`: NFKD, U+0300 to U+036F dropped, lowercase ASCII kebab,
  at most 40), `<full id>.json` for a name with no slug, the full id in place of the tail when a file of the world or
  another new element holds that path: the names the TypeScript and Python packages give. A write adds and writes,
  never removes: `remove_element(id)` takes an element out of the world held, and `OWWorld.delete_element(path, id)`
  removes every file in a folder holding that id, in any type folder the reader serves from (the Unity SDK's
  `OWFolderWriter.DeleteElement`, with `spatial/`'s four type folders, which this reader serves too).
- **Links inside a world folder** (a symbolic link, and on Windows a junction) are not followed: what
  one leads to is no part of the world. `OWWorld.read_folder` passes over one at `elements`, `spatial`, a type folder
  or an element file with a line in `errors` that begins `a link:` after the path, and refuses a folder whose
  `world.json` is one; a pack refuses, naming `link` and the path, where a file or folder it carries would be one;
  `write_folder` answers `ERR_INVALID_DATA`, nothing written, when a file it writes or a folder above it is one; and
  `delete_element` looks in none. The path you give may itself be a link. A file OneDrive keeps, or any other whose
  Windows attribute is a link's and whose tag is not, is a file. Two things are not guarded against: a folder that leads
  to a whole Windows volume with no drive letter, which Godot answers for as for a plain folder, and a link put in while
  a call runs. Godot's own export does follow a link in your project: a world exported with a game holds what it led to.
- **Reading an archive**: its own central-directory walk, zlib through a gzip frame for the CRC and
  size, a GDScript CRC-32 for stored entries, NFC and CaseFolding 15.1 tables for collisions.
- **Reading a world export** (`OWWorldExport`, the server's API spec section 8c, the file onlyworlds.com's "Export world"
  downloads): keyed by `format` alone, `schema_version` and `exported_at` kept as information, unknown keys ignored.
  The file is one JSON text, so a refusal is the whole file's: not UTF-8 or not one value (`not_json`), nested past
  200 counted whole (`too_deep`: a body sits at level 4, so one nesting 197 levels of its own is read and 198 is not,
  where a folder's element file reads to 200), a number past a double anywhere (`number_out_of_range`), another
  `format` or no `elements` object (`not_an_export`), no `world.id` that is a String non-empty once trimmed (`no_world_id`). Inside the
  elements a skip is a line in `OWWorld.errors`, never a refusal: a group read only when its key is one of the 22
  type slugs as written (as a folder's type folder is; one that is not is left out whole, and `left_out` on the result
  names it with how many bodies it held, as it does on `OWFolderExport.export_file`'s report, which writes the rest), an
  entry that is no object, a body whose `id` is no non-empty
  String (the folder reader keeps such a file to carry back; a download has no file to carry, so it is skipped), and
  of two bodies with one id the first is served. The world block is kept whole and in the API's names: the world's
  now is `time_range_current`, so `OWWorldInfo.time_current` reads null on a download. `to_cache()` is frozen: the
  download carries no cursor, so a sync could not tell what changed since, and `OWSync` refuses it.
- **Writing an account world as a folder** (`OWFolderExport.export`, folder spec sections 3.2, 4.1, 4.2 and 4.4): the
  onlyworlds Python package's `export_world`, element files byte for byte. GETs only: `/world/`, `/me/`, then each of
  the 22 types page by page, all read before the first file. `world.json` is the `GET /world/` body with
  `time_range_current` written `time_current`, `format_version` 0.3.35, and three lines of its own after the served
  keys: `source` (`{server, world, at}`, `at` read before the first request, UTC with milliseconds), `exported_as` (the
  slice `GET /me/` names: owner, member with its role, or a guest's Character by id and name; absent when it cannot be
  told, and never asked by an account token or a keyless client) and `producer`
  (`{"tool": "onlyworlds-godot", "version": <plugin.cfg's>, "input": "server"}`). A body that already carries
  `source` or `producer` has them replaced where they stand; `origin` rides along as served. Elements are written as
  served, `x_served_trimmed` and the author fields included; a known-of stub (`known_of: true`) keeps the ten keys a
  stub keeps and every other key served with a value. Within a type a repeated id keeps its last body, at its last
  place. Refused, with nothing written: a folder that exists and is not empty (a file, or a dot-folder, counts), an
  element with no id, one id under two types, an id `OWWorld.write_refusal` refuses, a world with no id or name. The
  tree is built in `.ow-<8 hex>` beside the folder and moved into place last, and removed on any refusal after it was
  made. Not kept: Map images. An integer past 2^53 is written rounded (Godot reads JSON numbers as doubles), where the
  Python package writes every digit.
- **Addresses** (the address profile, serial 77): `ow://` links and the site's URL, read and written as the npm and
  Python packages do: every case of the profile's fixture, the reader's refusals in its order, the writer's
  `bad_form`, `segments`, `no_world` before them, a moment of `3.0` the step 3, an empty string present.
- **Links clicked outside the game** (the Unity SDK's link protocol; the standard says nothing about handing an
  address to a running tool): `OWLinkListener.new(port, on_link, dispatch, timeout_ms)` listens on 127.0.0.1 only
  (`listen(port, "127.0.0.1")`, never Godot's every-interface default). Port 0 lets the system pick, and
  `get_port()` reads it. `start()` answers "" when listening, or one word:
  - `running`: already started;
  - `bad_port`: the port is not 0 to 65535;
  - `bad_argument`: `on_link` takes neither one argument nor two, or `timeout_ms` is not above 0 (Unity throws for
    these instead);
  - `port_taken`: Godot's `ERR_ALREADY_IN_USE`, which it also gives for a port Windows reserves;
  - `unavailable`: the web, or any other socket failure.

  A connection carries one UTF-8 line, at most 4096 bytes before its `\n` (a `\r` before it is dropped), read whole
  by `OWAddress.parse_link`. The answer is `ok`, or `refused` followed by the profile's refusal, or the listener's
  own: `too_long`, `no_line` (no whole line before the timeout, 2000 ms by default), `no_receiver`. Then the listener
  reads what the sender still has in flight, at most 64 KiB for 200 ms, and closes. That read keeps the close from
  resetting the connection before the answer arrives.

  `poll()` takes at most 8 connections at once and reads only what has arrived, so it never blocks. While the main
  loop is a `SceneTree`, `start()` connects it to `process_frame`. An accepted address goes to `dispatch` as a call
  of no arguments. By default that call is deferred to the end of the frame; a dispatch that returns anything but
  `true` gives `no_receiver`, and nothing runs. `on_link(reading)` or `on_link(reading, text)` gets the
  `OWAddress.Reading` and, in the second form, the line as received. `stop()` frees the port, and so does the last
  reference going.

  **Where it differs from Unity's**: a sender's close never ends a line. Godot cannot see a close and still answer,
  because the read that meets the close shuts this end too. So a line without its `\n` is `no_line` at the timeout,
  and nothing is handed on.

  `OWLinkListener.try_send(port, link, timeout_ms)` is the sender. It answers the line the listener said back, or ""
  when nothing answered, or when it sent nothing: a link holding `\n` or `\r`, a port outside 1 to 65535, or a timeout
  not above 0. It blocks its thread, so never call it on the thread that polls the listener it sends to.

  `addons/onlyworlds/ow-link/` is the Unity SDK's Windows forwarder, the same bytes. Its README covers the scheme's
  registration, the config and what the forwarder refuses. Unity's 22 tests are the shape of
  `tests/test_link_listener.gd` (25); no fixture is shared.
- **Lenses** (the lens profile, serial 83, with its graph section): `OWLens` reads a saved way of reading a world
  (`is_lens`, `is_template`, `check_keys`, `lenses_in_use`, `resolve`, `date_of`, `is_charter_element` for the
  reading aids) and `OWGraph` the world as nodes and edges (`world_graph`, `degree_of`, `out_degree_of`), as the npm
  and Python packages do: every case of the profile's fixture (201, the graph kind's 54 and the degree kind's 5
  included), the room profile's 32, their shared edge file (15) and their shared row cases (20: a row is the body as
  the server serves that reader, a link only to an element it sees of the field's type, a lens's notes never keyed to what
  it cannot see, the owner's as stored). Where the platform's own reader reads otherwise, this reads as it does:
  nothing hops out of an element dated after `as_of`, `hops_not_served` never counts a room element or reading aid `types`
  would cut, a mark (`x_room_of`, `x_charter_of`) counts by presence, and an umbrella's union drops an element only by
  id. Ahead of the profile's next serial, the cases its fixture does not decide yet, read as the profile's maintainers
  read them: a link reaches only an
  element of its field's type (a generic pair only when its type key is one of the 22 slugs exactly as stored), an anchor id no such
  element holds is counted `anchor_not_visible` for the owner, an umbrella's hop keeps a child it reaches before
  entering it, a count is never erased by a later visit, a known-of stub is the server's (the base and public fields, every
  other field unset, no extension key), and two messages with one `created_at` keep the world's list order, never by
  id; in the graph, a link to an element of another type than its field's names nothing (no edge, no count), an edge
  to an anchor the reader cannot see carries the lens's `anchor_not_visible`, a Pin's generic pair is placement and never
  an edge, a node's type and name are as stored, and an edge's index is its place in the list as that reader is
  served it (a contributor is served a link to a proposed element). The review mark (`x_review_proposed`, `OWLens.is_proposed`) counts by presence too, and an empty one (`""`,
  White_Space only, `[]`, `{}`) is settled, never a doubt (the review profile's rule 1, serial 87). A node's family
  is one of `colors.order`'s four words (`OWPresentation.ORDER`); a word not among them fails loudly, naming it:
  `OWPresentation.use` refuses the table and keeps the one in use, `world_graph` answers it as a caller's mistake
  with no node, and `codegen/generate.py` refuses a sidecar that carries one (serial 87). A JSON number
  with no fraction is whole (`7.0` reads as 7), in `x_lens` too, as the profile now says; a float past 2^53 - 1 is not. The
  one case that needs the text (`text_only`) is skipped, as the fixture allows; the whole-number reading above retires it. The graph's
  flags, each a boolean, false by default: `rooms`, `hidden`, `proposed`, `map_space` and `reading_aids` (serial 104:
  the charter, its guide and its domains back into an unlensed graph, each marked `reading_aid`; any signed reader's,
  refused for a public one, last in the refusal order). A flag never widens a lens; a reading aid a lens keeps is
  marked `reading_aid` too, as a room element a lens keeps is marked `room`.
- **The landing** (the landing profile, serial 103): `OWLanding.landing_of(graph, options)` is a world's first picture
  at a door, read from the graph `OWGraph.world_graph` answers (a `Graph` or its `to_dict()`), so it sees only what
  that reader sees: `{mode, size, clusters, unclustered, gaps}`. The most-linked Characters are the heads (never a
  known-of node), each node within `hops` joins its nearest head (a tie to the higher-ranked), and the gaps are the
  orphans, near-orphans, a Character with no place and a Location nobody's in. `heads`, `hops` and `size` are whole
  numbers of 1 or more (`2.0` is 2), an unknown key or a bad value refused by name; counts are ints and ids compare
  by code point. `orphan` and `near_orphan` go by the page's own degree (`OWGraph.degree_of`: a link to itself once,
  each place in a list once), and a whole number too large to hold reads as the largest. Every case of the profile's
  fixture (33). Beside it, `OWLanding.most_linked_of(graph, {"per_type": 3})` is the TypeScript SDK's
  `mostLinkedOf` (4.203.0): for each type, its most linked elements by the same degree, highest first, ties by id,
  at most `per_type` of each (a whole number from 1 to 2^53 - 1, refused by name otherwise), never a node of degree 0
  or a known-of node; `to_dict()` is `{per_type, by_type}`, the types in code point order, each entry
  `{id, name, degree}`. A draft reading beside the profile: every case of the packages' shared fixture (18).
- **Map space** (the map space profile, serial 106): `OWMapSpace.map_space(elements)` reads a world's Maps, Zones,
  Markers and Pins, as the reader is served them, into `{maps, zones, pins, out}`, whole numbers in the Map's pixels:
  each Map's frame (`width` and `height` its own, or measured from its points with `extent: "points"`; `depth`,
  `z_max` beside it, `scale` from `x_metres_per_pixel`), each Zone's outline per Map from its Markers (by `order`, a
  Marker without a whole order after the ordered ones, then by id; `shape` `polygon` or `line`), each Pin's point and
  its element as both keys or neither, and what was left out by reason (`no_point`, `no_markers`, `dangling`,
  `no_map`). `z` is an elevation, never a height, and a `z` past `depth` is kept; `2.0` is 2, a boolean is no number,
  a float past 2^53 - 1 (a value the parse may have rounded) is not whole; two rows of one type with one id read as the last one served;
  `type` and `shape` are read as written; ids compare by code point. Every case of the profile's fixture (34).
  Since serial 110, `OWMapSpace.layout_of(map, maps, pins)` reads one Map's layout keys (rules 8 to 10) into
  `{layout, ground, hand}`: the `x_layout` method when it is a non-empty string (`hand` a board), the ground Map's id
  when `settings.ground.map` names a served Map other than this one, and the ids of this Map's Pins a new lay-out
  keeps (every Pin on a board, those whose `x_hand` is the bool `true` on any other layout map, none on a plain Map),
  by code point. The Pins are filtered by `map` inside, so a caller passes every Pin it holds. Every layout case of the
  fixture (21 since serial 111). Since serial 139, `OWMapSpace.carry_of(map, point, maps)` reads one Map's frame
  (rules 13 and 14) into `{parent_frame, lint, points, stop}`: the child's `x_parent_frame` (a box `[x0, y0, x1, y1]`
  in its parent's pixels) or its lint, and the point `[x, y]` carried up `parent_map` one level at a time, in 64-bit
  floats in the page's order, until the walk stops (`top`, `dangling`, `cycle`, `no_frame`, `no_carry`). Every frame
  case of the fixture, each coordinate compared exactly. `OWMapSpace.down_of(map, from, point, maps)` (rule 15) is the way
  back: a point on the Map with the id `from`, said in the pixels of `map`, a Map below it, by the same walk reversed; `stop`
  is null when there is a way down, else why there is none. Every down case of the fixture. `OWMapSpace.pins_known_to(pins, served)` (a rule of the
  TypeScript SDK and the Python package, not of the standard) says which of a map's Pins one reader knows, for a map
  drawn as one Character sees it: `{known, unknown, out}`, a Pin known when the element it places (its `element_type`
  and `element_id`, as written) is among `served`, the elements as that reader was served them, each known Pin
  `{pin, map, element_type, element_id, how}` by Pin id, `how` `whole` or `known_of` (the served row a stub). It reads
  nothing else; the Pins whose element was not served are a count, never ids, and a Pin that places nothing is
  counted `no_link`. A drawing keeps the Pins both it and `map_space` name. Every case of the packages' shared file
  (31, and its 8 refusals, each the answer's `error` naming the argument). Parity with the TypeScript SDK 4.200.0.
- **Reading aids** (the charter profile, serial 83): `OWCharter.charter_of(world, reader)` is the packet every front
  door shows first (`{charter, guide, domains}` as that reader sees the world), `domains_of` the list alone, as the server's
  `reading_aids` reads it: the newest marked Charter and Guide, the Domains in the Guide's order then by folded name,
  each with its sentence and hubs, the Charter's skill Objects as the server's `charter_skill` finds them. Every case of the
  profile's fixture (22). `OWCharter.design_parts_of(world, reader)` (serial 135) is every Object or Construct that
  reader is served whole whose subtype, trimmed and folded, is `in design` or `locked`, each `{type, id, state}`, only
  in a world where `charter_of` finds a Charter for that reader; every case of the fixture's `design_cases`.
- **The strand** (the strand profile): `OWStrand.strand_of(world, reader)` is what the world is about, in miniature, as
  that reader sees it: `{narrative, event, location, character, now, same}`, an empty slot null and never filled from
  another. When the World's `x_strand` has the member `character`, null included, it is a strand of three: a story or an
  Event, a Character and a Location, each the element it names, no link asked for, with `ties` beside the slots, a
  `{from, field, to}` for each link from one to another. Any other mark is the older strand of five, which hangs off its
  story: one of its events, that Event's Location and the story's protagonist; it has no `ties`. `now` is where the
  Character is, and `same` whether that is the strand's Location. An element the reader only knows of fills its own slot
  alone. Every case of the profile's fixture.
- **Records** (the record profile, serials 102 and 103): `OWRecord.records_of(character_id, elements)` is a Character's
  record of game runs, read from the world: every Event marked `x_record` whose `characters` names them, newest
  first, each `{event, tool, played_at, version, seed, outcome, seat, stories}` with the Narratives that tell it
  about them or by them. `OWRecord.record_mark_of(element)` reads one mark; a broken mark is no record, a proposed
  run or story (as the review profile reads it: an empty mark is settled) is not read. Every case of the profile's
  fixture (40).
- **The front door's packet** (serial 100): `OWCharter.served(answer)` reads `reading_aids` from a `GET /me` answer
  or an agent's join answer as the server serves it for that key: the Charter, the Guide, the Domains, then the
  strand (`strand`, an `OWStrand.Strand`, six null slots when the key sees none; null from a server that sends none).
- **Names compared** (the room profile's "trimmed and without regard to case", defined once):
  `OWUnicode.trim_and_fold(text)` trims Unicode's White_Space at both ends (a byte order mark stays) and applies
  simple case folding by Unicode 15.1 (the long s folds to s, the sharp s stays), the fold every profile reader here
  matches by (`profile_fold` is the same function); `OWUnicode.by_code_point(a, b)` answers -1, 0 or 1 in code point
  order, a Godot String's own `<` with a name. Names as the profiles order them: `by_code_point` of the two folds,
  ties by id. The TypeScript SDK's `trimAndFold` and `byCodePoint` (4.180.0), its tests ported.
- **Messages** (the message profile, serial 79): `OWMessage` reads a message between a world's members and the
  Note beside it, as the npm and Python packages do: `is_message`, `is_note`, `recipients_of`, `is_addressed_to`,
  `is_to_everyone` and `has_unseen_recipients` (the server's `x_served_trimmed`, `keyless` for a body read with no
  credential), `is_sent_by` (the claim), `sender_status` (verified, mismatch, unverifiable or unseen, by the members
  list), `edited_by`, `read_mark_of` (the reader's own-hand Read mark, the newest by `updated_at`), `unread_for`,
  `thread_of` and `note_of` (a Character's line). Every case of the profile's fixture (87). A Note's line is proposed
  only by an object mark, as the profile's text and the packages read it (a doubt leaves it shown, unlike
  `OWLens.is_proposed`, the rule of a reader that hands a world on). `OWLens`'s mail rule reads through it.
- **Report threads** (the report profile's rule 9, serial 120): `OWReport.threads_of(narratives)` groups the reports
  among a world's Narratives by `parent_narrative`, read as written: `parents` (each report's parent: `none`,
  `report`, `board`, `missing`, `other` or `self`), `groups` (a report's thread, or the reports of the talks under a
  board entry, each in `created_at` order as `OWMessage` orders messages) and `lints` (`chain`, `self`); never walked
  further up, never guessed from names or days. A report and a board entry are the room profile's pairs with the
  mark, read by `OWLens`'s room reader (`OWReport.is_report`, `is_board_entry`). Every case of the profile's fixture
  (20). Parity with the TypeScript SDK 4.159.0 and the Python package 0.120.0. A talk on an Object or a Construct
  (serial 135): `OWLens.talks_of(element)` is each `{type, id}` a line in the room names in its `objects` (`object`)
  or `constructs` (`construct`), and `OWReport.talks_of(element)` the same of a report, the talks a reader shows it
  with; ids read as written, an entry that is no String or only White_Space naming nothing. A message whose mark is the
  word `letter`, sent outside any room, is no line and in no talk (serial 173). Every case of the room and report
  fixtures' `talk_cases`.
- **Views** (the distribution's `views.json`, version 3, serial 115: presentation, not the standard):
  `OWViews.view_of(element)` is how an element is shown by its kind, a `View` with the matching `row` (the table's
  own, read-only; null when the element draws as its type), its one `sentence`, the `banners` at its page's head and
  the `order` its page draws its fields in. A row is a report, a charter, a message or a line in a room; a profile's
  pair matches only with its mark, by `OWLens`'s room and charter readers, and the most specific row wins (on a tie,
  the first). The sentence is the first named field holding text after trimming, cut at its first line break (U+000A
  or U+000D). The banners: `known_of` and `hidden` only when true, the review marks only as an object with a key,
  `x_served_trimmed` only when it names a field, then the row's own marks by presence. The order: lead, then the
  type's section fields in the schema's order (`OWViews.SECTION_FIELDS`), then fold, each once, only a field that
  holds something; a Pin's generic link is one field, `element`, at its place, holding something only when both its
  keys (`element_type`, `element_id`) do (`OWViews.GENERIC_LINKS`). The table is baked by `codegen/generate.py`, which
  refuses a file the fixture's rules break (another version, two rows of one kind, a field its type lacks, a cite whose
  quote is not at its line); every case of its fixture (46) and the 10 cites. Parity with the TypeScript SDK 4.152.0
  and the Unity SDK.
- **Calendars** (the calendar profile, `atlas_calendar`, version 1 and 2): `OWCalendar.read_value` reads the field
  (an object, or the same as strict JSON text: Godot's parser takes a trailing comma, a leading zero, `5.` and a raw
  control character, so the text is checked against JSON's grammar first) and refuses what the profile refuses;
  `breakdown_step` and `format_step` read a step as npm's `breakdownStep` and `formatStep` do (Euclidean floor, the
  leap rule with `except` and `offset`, eras with an open end skipping down eras, free and nested weeks, the template's
  close-up on JavaScript's white space); `world_calendars` finds them by the field, and `world_now` says when it is in
  a world, or null where the world does not say (a 0 says nothing). Every case of the profile's fixture
  (77: 34 calendars, 209 steps, 43 refusals). A whole number is a safe integer (2^53 - 1), `1.0` is 1, a boolean is
  never a number; a month's days are found by arithmetic, never listed, and a label's close-up and trims are one
  pass, so a stored calendar never sets what one label costs (the TypeScript SDK 4.201.2's cost cases, all eight
  inside their 50 ms line). The axis labels `format_year_label` ("22 FT")
  and `format_mid_label` ("11 Greening 454"), `format_duration` ("19 years", "12 days", "1.5 years"),
  `approx_year_length` and `month_start_steps` read as npm's `formatYearLabel`, `formatMidLabel`, `formatDuration`,
  `approxYearLength` and `monthStartSteps` do; `parse_date(calendar, text, {"now": step})` reads a typed date as
  npm's `parseDate` (a bare number is the raw step; the calendar's words without regard to case; a weekday beside a
  whole date read last and refused when it is not that date's own, `that date falls on Tresk, not Ondel`; `{"step"}` or
  `{"error"}` in npm's words, an unknown option refused by name), with `abs_year_for_era_year` its inverse of an era's
  year; `validate_config` is npm's `validateCalendarConfig`, a builder's messages word for word on any JSON value
  (where npm throws, on eras or intercalary days that are no list, it says so);
  `resolve_calendar(elements, id, {"fallback_to_only": true})` is npm's `resolveCalendar`, the id left out
  (`OWCalendar.NOT_CHOSEN`) apart from null. Each held to npm's own answers: parity vectors generated from the npm
  package's built code (`codegen/generate_calendar_parity.mjs`, `--check` to see they still hold) over every
  calendar of the fixture and calendars written for the traps.
- **Open with** (the tools list's README, "Open with"): `OWOpeners.openers_for(tools, kind, address, surface)` gives
  the rows of an Open with menu for a world or one element, as the npm SDK's `openersFor` and the Python package's
  `openers_for` do: the site's page first, then each listed tool with a door for that kind in the list's order, each
  `{id, name, href, state}` with its word in sentence case or null. `OWTools.ALL` is the OnlyWorlds tools list as
  of this release (a tool listed after it is offered from the next). The surface says what the game knows and
  nothing is guessed: `audience` (`member` or `public`, the signed-out reader: a tool that needs an account is a row
  that says "Needs an account" and opens nothing, so draw it disabled; a tool that needs the device is not there),
  `signed_in` (null when unknown: no word), `browser` (false
  in a game: an account tool says "Opens in your browser"), `phone`, `online` (false with no connection: every row
  whose link is a web address says "Needs a connection" and keeps its href), `tool` (your client name: "You are
  here"). On an element's menu, pass the element as you were served it (`{"element": body}`, a fifth argument): a
  tool whose element link cannot open it (a room element, a hidden or proposed one, a Map, Pin or Marker, a reading
  aid: the tools list's `element_skips`) is left out, each mark read as `OWGraph` reads it. A tool that opens only
  some kinds of element (the list's `element_types`, read from the address's type) is not on another kind's menu at
  all, its world door included. A tools row that cannot be read (a value outside the list's format) is left out and the
  rest of the menu answered: `{"on_skip": callable}` in the options hears each as `{id, index, reason}`, and with none
  the call says it in one `push_warning` line. A refused address answers `reason` as the address profile names it; any
  other mistake of the caller's answers `reason` "" and a `message` naming the key. Every case of the packages' shared
  fixture (144).
- **Names** (the names profile, `x_names`, serial 92): `OWNames.type_word(world, type, supertype, many)` is the
  world's own word for a type (Character shown as *Employee*), or null for the standard's name, as the npm SDK's
  `typeWord` and the Python package's `type_word` read it: the supertype's entry, trimmed and folded as the room
  profile reads, then the type's, printed as written. A display lookup only: the folder, the ids and every other
  reader keep the standard's names. Version `1` read as `1.0` is the number 1; a `types` or `supertypes` key present
  and null refuses the map. Every case of the profile's fixture (23).
- **Names in prose** (a rule of the TypeScript SDK and the Python package, not of the standard):
  `OWNameFinder.name_finder(elements, name_case, names)` reads a world's names once and answers a finder;
  `finder.find(text)` lists each `Found` (`start`, `end`, `element`, the element as it was passed in, a Dictionary or
  an `OWElement`), in order, none overlapping. `name_case` is `OWNameFinder.EXACT` or `FOLDED` (simple case folding,
  Unicode 15.1) and has no default; `names` is a Callable from an element to the names it is found by (its `name`
  alone without it). A name is whole only where no letter, combining mark, decimal digit or underscore of any script
  stands beside it (L, M and Nd as Unicode 15.1 assigns them, from the addon's own table, so every engine and runtime
  reads one answer); it is trimmed of White_Space and three characters at least; the longest whole name wins where
  several start; a name two elements share is never answered and is listed in `finder.shared` (each `Shared`: the
  name as compared and the elements, both read only); nothing is read inside an address (`OWAddress.find_links`),
  a Markdown link, a bare web address (`https://…` to the next white space or `<`) or an autolink (`<scheme:…>`);
  `finder.find(text, true)`, for a text known to be Markdown, also passes over inline code, fenced code blocks, HTML
  tags and comments, and reference definitions. Indexes count code points, as a Godot String does (npm counts UTF-16 units). The text is read once,
  from its end, so the work grows with its length alone. A caller's mistake is the finder's `error`, by name, and it
  finds nothing. Every case of the packages' shared file (84, version 3, 16 with the Markdown option) and its fourteen timed recipes, each under fifteen
  times the file's line (an interpreter's; `tests/test_name_finder.gd` gives the reason). Parity with the TypeScript
  SDK 4.208.0.
- **Writing an archive**: its own zip bytes: the marker stored first, UTF-8 byte order, fixed 1980 stamps, methods 0
  and 8, zip64 from 65,535 entries.
