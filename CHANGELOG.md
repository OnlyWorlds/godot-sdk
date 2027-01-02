# Changelog

Notable changes to the OnlyWorlds SDK for Godot. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); this project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

**Where it stands.** 0.35.0 is the latest release. `onlyworlds-godot-0.35.0.zip`, on the repository's Releases page,
holds the addon folder to copy into a game, and a zip of a commit holds that folder alone; the [README](README.md) has the install and a first run. What a game can
do with it: read and write an OnlyWorlds world over the onlyworlds.com API and on disk (world folders, `.owworld`
files and the one-file download from onlyworlds.com), as typed elements of all 22 types, saving an edit by sending only what changed, and taking an element out of a world folder; let a player sign in with
their OnlyWorlds account, read their own worlds and make a new one; change a world's own settings, such as its current time; hold a world in the game and keep it current from the API's change
feed, or let the server keep its place in that feed; let a player join a world by an invite link, and propose changes the world's owner accepts or declines in the game; set an element's image and attach files to it; ask what links to an element; stop a call in flight from a Cancel button or when a scene leaves; read what one Character knows; tell a world's own fields from the keys the server adds; and read a world it holds
without a server (as a graph, as map geometry, by its own calendar, as one reader may see it), each reader giving the
same answers as the other OnlyWorlds SDKs on a shared set of test cases. Built and tested on Godot 4.7 and 4.8, the standard
build. The entries below are in the detail a maintainer needs; the history before this file is in the git log.

## [Unreleased]

## [0.35.0] - 2027-01-02

A world's private records, those its `records/RECORDS.json` marks `"private": true`, now stay out of every pack, a copy
and a share alike, unless you ask for them. They went along in the two cases below. **If you keep private records and handed
on a world file made by this addon, look at what is in it**: `OWWorldArchive.read_file(path).files` lists it.
(`OWWorldArchive.pack_files` still writes exactly the files you hand it.)

### Added

- **`OWWorld.pack` takes `include_private`**, its last argument, false when not given: true carries the private records, as
  the same argument of `OWWorldArchive.pack` does.

### Fixed

- **A copy made with `OWWorld.pack` no longer carries private records.** It did in every version since 0.1.0, for a world
  opened from an `.owworld` or built from files (`OWWorld.from_files`), while `OWWorldArchive.pack` left them out of a
  folder's. Now both leave them out, of a copy and of a share, as the standard asks of every world file. The world you
  hold keeps them, and `write_folder` writes them as before. For your own whole copy, pass `include_private`. Without it,
  a copy is now refused, as a share was, when `RECORDS.json` cannot be read: nothing then says which records are private.
- **Private records stay home when their list is called `records.json`.** Under another spelling than `RECORDS.json`, such as
  `records.json` or `Records.json`, it counted as no list, so the private records went into the world file without a
  word: from `OWWorldArchive.pack` and `pack_folder` on a disk that keeps letter case (Linux, as a rule), since 0.1.0, and
  from a share made by `OWWorld.pack` on any system. On Windows, and on a Mac as a rule, a folder packed with either of
  those names left them out. Now each of these refuses such a world: the message says `name_case` and names the file, and
  nothing is written. Rename it to `RECORDS.json`, or pass `include_private`. A world that holds such a file opens as before.

## [0.34.0] - 2027-01-02

What goes along when you hand a world to somebody else now follows the standard's rules, and two ways a file could carry
more than you meant are closed: read the next two paragraphs if you have handed one on. A minor release because it adds
public API (below). Nothing you call is renamed.

**Have you handed on a share made by an earlier version?** A share is a pack with `include_hidden` false. It carried every
picture under `media/`, those of hidden elements among them, and one made by `OWWorld.pack` also carried every other file
the world was read with: a tool's own folder (`.atlas/`), which can hold whole copies of hidden elements, the records
marked private, and `world.json`'s `api` block. `OWWorldArchive.read_file(path).files` lists what a file holds.

**Did an `.env` with a key lie in a world folder you zipped?** Then look in what you made from it. In 0.33.0 and before, a
world opened from an `.owworld` kept every file in it, and `OWWorld.pack` wrote them all on, into a copy and a share
alike: an `.env` from a folder zipped whole by hand went along. If you handed such a file on, **change the key**. A world
read from a folder (`OWWorld.read_folder`) and a folder packed (`OWWorldArchive.pack`) never carried it.
`OWWorldArchive.pack_files` writes exactly the files you hand it, then and now: give it an opened file's `files` and an
`.env` among them goes along.

### Added

- **`Packed.media_left_out` and `Packed.outside_left_out`**, beside `hidden_left_out` and `unread_left_out`: the pictures a
  share leaves out because nothing in it names them, and the files that are no part of a share at all. Each file left
  out is in one of the four lists, by path, and none of them is said inside the share. On a copy only
  `outside_left_out` can hold any (below).

### Fixed

- **A share no longer carries the pictures of what it leaves out.** A file under `media/` is in a share only when something
  in the share names it: an element or `world.json` with the file's path in one of its texts, as written or
  percent-encoded, or a Map by its `image_media_id`, whose picture and note go together. If a picture you wanted is in
  `media_left_out`, write its path into the element it belongs to. These are the standard's rules for a world handed on
  ([the README of schema-dist](https://github.com/OnlyWorlds/schema-dist/blob/main/README.md#handing-a-world-on), serial
  181), and its 40 shared cases pass.
- **Where two files hold one id, a share carries the one you see.** It left both out. Now the one the folder reader serves
  is in it and the other is in `unread_left_out`; when any of them is hidden, none is carried, as before.
- **A share made by `OWWorld.pack` holds the world and nothing else**: no tool's folder, no file beside the world's own, no
  record its producer marked private, and no `api` block in `world.json`. `OWWorldArchive.pack` already left these out,
  but for an `api` block asked for with `keep_api`, which a share now never carries.
- A share reads an element file by JSON's own grammar: one with a trailing comma, which Godot's parser forgives and other
  readers refuse, stays out and is named in `unread_left_out`.
- A copy, which is what a pack makes unless you ask for a share, carries the whole world as before, hidden elements and
  unnamed pictures included.
- **A copy made by `OWWorld.pack` leaves out every file that is no part of a world**: an `.env` or any other file beside the
  world's own, and a name that begins with a dot or ends in `.meta` under `elements/`, `spatial/` and `media/`. A tool's own folder
  (`.atlas/`) and all of `records/` go along. The result names what stayed out in `outside_left_out`, and the world you
  hold keeps it: `write_folder` writes it as before. Parity with the TypeScript SDK's `writeWorldFile`.
- **`OWWorld.pack` leaves `world.json`'s `api` block out of a copy too.** The block links a world folder to onlyworlds.com,
  and the standard says a world file has none; `OWWorldArchive.pack` already left it out. The world you hold keeps its
  block. To keep it in a private copy, pack the folder with `OWWorldArchive.pack` and `keep_api`. As there, a `world.json`
  that has the block and is not UTF-8 is refused.
- **A pack leaves out `came_in` with the other author fields.** The owner of an open world can show its visitors by which
  way each element came in, and then an element read without a key carries `came_in`, and the world how many of each. That
  speaks of the world you read, not of the file you hand on. `OWWorldArchive.pack` and `OWWorld.pack` now leave it out of
  every element file, and `world.json` loses its own and keeps every other key. Only a world read as the public has any.
  With `include_author_fields` a pack carries them as before, and a folder export keeps them.
  `OWWorldArchive.AUTHOR_FIELDS` is the standard's own list, six names now, and `OWTypes.is_own_field` says `came_in` is no
  field of the world.

### Changed

- The map demo (`demo/world_map.gd`) draws the picture its Map holds by `image_media_id` first, found by the same rule as a
  share's. It looked for the file `image_url` names and then took the first image in the Map's folder, so a picture since
  replaced could show. Where the id names none, it looks as before.
- `OWClient.patch_world` leaves `came_in` out of what it sends (`WORLD_READ_ONLY_FIELDS` holds it), so a world read as the
  public can still be handed back whole. Parity with the TypeScript SDK 4.299.0.
- **The tools list** at `635fa00` (the OnlyWorlds tools list): Subs, the convoy game, opens a whole world, so it is on a
  world's Open with menu too, where it took only a Character. Draw and Bring your world are rows of `OWTools.ALL`; neither
  opens a world by a link, so `OWOpeners.openers_for` offers neither.
- An exported folder's `world.json` says `"format_version": "0.3.35"`, the folder format's version since serial 181. That
  version writes down what a share carries (above); nothing else in a folder changes, and a folder that says 0.3.34 reads
  as before.
- If you show whom a message is from: the standard's [message page](https://github.com/OnlyWorlds/schema-dist/blob/main/profiles/message.md)
  now has a sender that `OWMessage.sender_status` calls `unverifiable` read "from Mara (not confirmed)", and keeps "claims
  to be from Mara" for a `mismatch`. The answers are as before.
- The schema pin is serial 183 (the standard's 00.34.02). Seventeen fields say in plainer words what they are for, in the
  models' doc comments. No type or field moved.

## [0.33.0] - 2026-12-29

A minor release because it adds public API (below): a point on a wide Map can be brought down to a closer one, and an
invite made for an AI says what the AI is called. Nothing you call is renamed.

### Added

- **A join preview says what an AI is called** (`OWJoin.Preview.agent_name`): a link made for an AI can carry the name its maker gave it. Read it
  before you redeem and send it as the agent's name; it is null when they gave none, and on every other link.
- **`OWMapSpace.down_of(map, from, point, maps)`: a point on a Map, in the pixels of a Map below it** (the map-space profile's [rule
  15](https://github.com/OnlyWorlds/schema-dist/blob/main/profiles/map-space.md); parity with the TypeScript SDK
  4.285.0's `downOf`). For a tap on a region that lands in a town, or a road drawn on the wide Map that a closer one shows:
  the other way from `carry_of`, with the same four-part answer. Where there is no way down, `stop` says why and the point
  is brought no part of the way. The shared fixture's 28 `down_cases` are replayed. `carry_of` answers as before.

### Changed

- The schema pin is serial 178. The two new rules since 176 are for tools that show a book chapter by chapter (two
  Characters who turn out to be one person, and a name an element is given later, both on the [reveal
  page](https://github.com/OnlyWorlds/schema-dist/blob/main/profiles/reveal.md)), which this SDK has no reader for: nothing
  you call changes.

## [0.32.0] - 2026-12-26

A minor release because it adds public API (below): a world's strand may be three things a person chose, with the links that
tie them. Nothing you call is renamed, and a strand of the older form reads as before. If you show a strand, a world may
now begin with a Character or a Location alone: its `narrative` is null while the other slots are filled.

### Added

- **`OWStrand.strand_of` reads a strand of three** ([the strand profile](https://github.com/OnlyWorlds/schema-dist/blob/main/profiles/strand.md), serial 175): a story or an Event, a Character and a Location,
  each what a person chose. The World's `x_strand` is one when it has the member `character`, null included. Its slots
  ask for no link, so a chosen Character stands there whoever the story's `protagonist` is, and a world may begin with any
  one of them. `ties` on the answer says how they belong together, one `{from, field, to}` for each link from one to
  another, and `OWStrand.MEMBERS_OF_THREE` names the mark's members. A front door's strand (`OWCharter.served`) carries its
  ties as served.
- A mark without `character` is read exactly as before: its `ties` is null and `to_dict()` writes no such key.

### Changed

- The schema pin is serial 176. The shared strand fixture holds 87 cases where it held 42 (serial 175). The room fixture
  holds two more cases on what a line hangs on, which has no reader here yet: a message whose `x_room_of` is no text, a
  list with the word `letter` in it included, is a line like any other, as `OWLens.talks_of` already read it (serial 176).

## [0.31.0] - 2026-12-26

A minor release because it adds public API: `OWCalendar.world_now(world)`, which says when it is in a world. Upgrade if
your game or tool opens world folders other people made: a link inside such a folder no longer brings files from outside
the world into it, or into the `.owworld` you pack from it. A world's download that holds a type this addon does not know
is written as a folder now, without that group. Nothing you call is renamed.

### Added

- **`OWCalendar.world_now(world)`: when it is in a world**, or nothing where the world does not say (the calendar
  profile's "The world's now", serial 174; parity with the TypeScript SDK 4.280.0's `worldNow`). It reads a folder's
  `world.json` (`time_current`) and the API's world body (`time_range_current`). A 0 says nothing, since it is what a
  world holds that nobody ever set, and the second key is read past a first one that says nothing.

### Fixed

- **A lens in a world whose now was never set no longer cuts what is dated after 0.** `OWLens.resolve` and
  `OWGraph.world_graph` took the default 0 for a date, and an Event of the year 1205 was left out as lying in the
  future. A reading that asks for 0 still gets 0.
- **A world folder is read, packed, written and removed from through no link.** A symbolic link inside the folder, and on
  Windows a junction, was followed wherever it led: files outside the world were read as its elements, a
  pack put them into the `.owworld` (whatever lay in a folder linked under `records/` or `media/` too), `write_folder`
  wrote over them, and `delete_element` could delete one. Now `OWWorld.read_folder` passes over a link and names it in
  `errors` (`elements/location: a link: not followed, so what it leads to was not read`), and a `world.json` that is a
  link counts as none; a pack (`OWWorldArchive.pack`, `pack_folder`) refuses with the reason `link` and the path;
  `write_folder` answers `ERR_INVALID_DATA` before anything is written; `delete_element` looks in no linked folder or
  file. The TypeScript and Python packages' folder readers pass over a link too.
  **If you keep links in a world on purpose**, such as a type folder shared by two worlds, its elements are no longer
  read: put the files themselves in the folder. The path you pass may still be a link, or lie under one, and a world kept
  in OneDrive reads as before: its files can carry a link's attribute on Windows and are told apart from links. One case
  is still followed: a folder that leads to a whole Windows volume with no drive letter.
- **A world's download that holds a type this addon does not know is written as a folder.** `OWFolderExport.export_file`
  refused the whole file for a group whose key is not one of the 22 element types; now it leaves that group out whole and
  writes the rest, and no body of it is read as another type. It is never silent: the report's new `left_out` maps each
  such key to how many bodies it held, and a warning names them. `OWWorldExport`'s result has the same `left_out`, which
  covers `to_cache()` too; `to_world()` goes on naming each in `errors`. **If you relied on the refusal to catch a
  misspelt type**, read `left_out`. The TypeScript and Python packages leave out the same groups.
- **A download whose `elements` is missing or is no object is refused** (`not_an_export`), by `OWWorldExport.read` and by
  `export_file`, with nothing written. It read as a world with no elements, and `export_file` wrote an empty folder for a
  file that had none. An empty world's download says `{}` and reads as before.

### Changed

- A message marked `letter`, one member's message to another sent outside any room, is in no talk: `OWLens.talks_of`
  answers an empty Array for it, where it named the Objects and Constructs the message links. A game that shows the
  talk on an element by this call no longer shows those messages there. The word counts only as written: `Letter`, or
  the word with a space round it, is still a line. Such a message is still a room element, and is unread for its
  recipient like any other.
- The schema pin is serial 174. The shared calendar fixture gains 16 cases of a world's now and the shared lens fixture
  three; the room fixture gained the cases for the word `letter` (serial 173), and the message fixture one (serial 172).
  The new profile on ties to a Location, who lives there, who holds it and who works there, has no reader here yet.

## [0.30.0] - 2026-12-23

A minor release because it adds public API: `OWApiError.is_id_deleted()`. When a game sends an element this world
deleted and the server refuses it, the game can now tell that from an id that is merely taken. The README also says
what a key shipped in a game shows its players, and how to ship without one. Upgrade from 0.29.1; nothing you call is
renamed.

### Added

- `OWApiError.is_id_deleted()` (409 `id_deleted`, new on the server): a create under the id of an element this world
  deleted, by someone who may not put it back. The world's owner, a co-builder and whoever deleted it can; from anyone else
  nothing is written. Leave that element out and go on, and never send it under a new id, which makes a copy of what was
  deleted. In a bulk write it is that item's slot. Parity with the TypeScript SDK 4.274.0, its test vector ported.

### Changed

- The list of OnlyWorlds tools at `defd462`, as the TypeScript and Python SDKs carry it. No row a game reads differs.
- The schema pin is serial 171. The shared record fixture gains a case, a marked Event that names no Character and so is
  on nobody's list, which this package already answered.
- The README called a read key (`ow_r_`) the one to ship in a game. One the world's owner made also reads the elements
  they hid, so a game that ships it hands those to its players. It now says so, and names the two ways that keep it in:
  a public world read with no key, by its id, and a file packed without what is hidden.

## [0.29.1] - 2026-12-22

A patch release. The list of OnlyWorlds tools this package carries is current again: a visitor looking at a
public world's Character is offered Subs, the convoy game, with no account. Upgrade from 0.29.0; nothing you call is renamed.

### Changed

- **The tools list** at `602fc32` (the OnlyWorlds tools list): Subs now opens a public world's Character with nothing
  signed in, so `OWOpeners.openers_for` offers it to a visitor as a plain row, no longer as one that needs an account.
- The README says how a world on disk travels in an exported game: a world folder's JSON goes along, an `.owworld` file
  only when the export's filter names `*.owworld`.

## [0.29.0] - 2026-12-21

A minor release, because the public names gain one, `OWLayoutAnchors.GROUP_RANK`. Institution is now drawn in pink and Trait in blue, the standard's new drawing defaults (serial
170), and a layout keeps its shape when a type's colour changes. Upgrade from 0.28.5; nothing you call is renamed.

### Changed

- **Institution is drawn in pink and Trait in blue** (the standard's drawing defaults, serial 170): `OWPresentation.group_of`
  answers them so. The four colours themselves stay, and a picture already laid out keeps its shape. A game that
  drew either type by its default colour shows the new one.

### Fixed

- **`layout_by_kind` and `layout_around` no longer follow the colours a type is drawn in.** The kinds
  stand in the order the layout page gives them, read from the shared fixture's `groups` and `group_order`; until now
  the order came from the presentation file's colour groups, which held the same words. When a type's colour changes,
  its picture keeps its shape. No point moves with this release.
- The schema pin is serial 170, and the client's reference says onlyworlds.com stores a value at most 16 levels
  deep (it was 200); a deeper one is sent and answered by the server's 422, which names the key.

## [0.28.5] - 2026-12-20

A patch release. A visitor's menu of tools now offers Tactical Tangle as a plain row on a public world, since Tangle
opens one with nothing signed in; and the schema pin moves to serial 169, the folder format to 0.3.34. Upgrade from
0.28.4; nothing you call is renamed.

### Changed

- **Schema pin to serial 169** (`v0.34.1-dist.169`), and the folder format to 0.3.34: an exported `world.json` now says
  `"format_version": "0.3.34"`. The folder format now says a writer never emits `__MACOSX`, `.DS_Store` or
  `Thumbs.db` at any depth, `records/` and `media/` included, which this addon already did since 0.28.4. The world file
  test set's three new OW-4 cases run here: a reader holds none of the four such names inside `records/` and `media/`,
  and the source they come from packs as its two writer cases say (the four left out, every other file byte for
  byte). The rest of the serial is nothing this addon reads; the generated models changed in their serial stamp only.

- **The tools list** at `417b8be` (the OnlyWorlds tools list): Tactical Tangle now opens a public world with nothing
  signed in, so `OWOpeners.openers_for` offers it to a visitor as a plain row, no longer as one that needs an account.

## [0.28.4] - 2026-12-20

A patch release. A world file and a folder write no longer carry the files an operating system leaves in a folder
(`__MACOSX`, `.DS_Store`, `Thumbs.db`), as the folder format now rules; and the schema pin moves to serial 168. Upgrade
from 0.28.3; nothing you call is renamed.

### Changed

- **Schema pin to serial 168** (`v0.34.1-dist.168`), and the folder format to 0.3.33: an exported `world.json` now says
  `"format_version": "0.3.33"`, its one changed byte. The standard now says any text field may hold Markdown, which a
  reader shows as it is or draws (never raw HTML, never a fetched image); this addon hands a text over as it is, so a
  game that draws one runs the standard's 26 cases (`fixtures/folder-reader/markdown-in-text.cases.json`). A calendar
  may carry an `x_identity_key`, so two worlds' dates can be told comparable (`profiles/identity.md`, 29 cases);
  nothing here compares two worlds' dates. A saved `by-links-3d` Map may say where the method's 0 lies
  (`x_layout.settings.origin`, three whole numbers), so a tool can hand its Pins back as `held`, each less `origin`, at
  a held unit of 1; nothing here saves or reads back such a Map. The method's fixture holds one case more, 117, which
  the layout already answered as written. The generated models changed in their serial stamp only.
- **`OWCharter`'s documentation passes on one more sentence of the charter profile**: a world's house rules may narrow what an AI does
  in the world, never rule its connection to it (the credentials it holds, where it keeps them, and the address, world
  and headers its calls carry). A game that hands a Charter to an AI tells it so. No answer moves.

### Fixed

- **A world file and a folder write leave out `__MACOSX`, `.DS_Store` and `Thumbs.db`** at any depth, `records/` and
  `media/` included, as the folder format's OW-4 now rules: the operating system writes them, never a producer.
  `OWWorldArchive.pack` and `pack_folder` no longer carry them from a folder (`Thumbs.db` and anything under `records/`
  went in before), `pack_files` leaves out any it is handed, and `OWWorld.to_files`, so `write_folder` and
  `OWWorld.pack`, leaves out any among `other_files`. A reader already ignored them; any other name, `thumbs.db`
  included, keeps what it had.

## [0.28.3] - 2026-12-16

A patch release. The image and file tickets send the client's name, as the element writes do, and Windrose's
links in the tools list carry `{from}`. Tested on Godot 4.8 as well as 4.7. Upgrade from 0.28.2; nothing you call is
renamed.

### Changed

- **The image and file tickets name the client.** `create_media_ticket()` (so `upload_image()` too) and
  `create_file_ticket()` (so `upload_file()` too) now send `X-OW-Client` with the client's name (the config's
  `client`, or `godot-sdk` when none is given), as the element writes do. The server's API document declares the
  header on `POST /media/ticket` and the 22 `POST /{type}/{id}/files` routes, and the server names the tool in its
  record of a ticket refused at a world's daily count. Nothing the server answers changes. Parity with the TypeScript
  SDK 4.256.7, its test vector ported.
- **`OWTools` repinned at the tools list's `c49b245`: Windrose's links carry `{from}`.** Its world and element links
  now end in `&from={from}`, which `OWOpeners.openers_for` fills as it fills every other row's, so Windrose can tell a
  press from onlyworlds.com. Still eight rows (tools.json sha256 `8a9d4be3…`), the same pin as the TypeScript SDK
  4.258.1.
- Tests only: the wire document re-vendored from the Unity SDK, which refetched the server's API document
  (`a56c47f90a30`); it declares `X-OW-Client` on the image and file ticket routes, and no route, body key or error
  code moved.

### Documented

- **Tested on Godot 4.8** (stable since 2026-12-10) as well as 4.7: CI runs the whole job (the drift checks, the
  suite, the written promise and the release zip in an empty project) on 4.7.2 and 4.8, and the suite passed on 4.8 on
  Windows as well, the engine's refused file names among it. The README's Install line names both.

## [0.28.2] - 2026-12-15

A patch release. Validation gives an era whose direction is anything but `"down"` the up check, as the reading
already counts it, so an era running up with its end before its start is reported. `OWApiError.limit()` documents
the three world totals onlyworlds.com now refuses a write past. Upgrade from 0.28.1; nothing you call is renamed.

### Changed

- **`OWApiError.limit()` names a world's three totals**: keel now refuses a write that would take a world past 50,000
  elements, 16 MB of text or 250,000 links with a 422 whose `limit` is `world_elements`, `world_bytes` or
  `world_links` (the numbers are in the API document's `info.x-ow-limits`). The reading was already an open string;
  its documentation names the three, and a test reads each with no element predicate claiming it.

### Fixed

- **Validation gives an era whose direction is anything but `"down"` the up check**: its end must come after its
  start, as the reading already counts it up. Parity with the TypeScript SDK 4.256.4.

## [0.28.1] - 2026-12-15

A patch release for the calendar. An era whose `abbrev` is not a string prints the era's name, as the standard now
says. Validation no longer reports an open era as overlapping a later era whose direction is anything but `"down"`.
Calendar arithmetic near the ends of a 64-bit int is exact or refused, never a wrapped number: a year near the top
reads exactly, and a typed date past the range is refused instead of landing in the wrong era. The schema pin moves
to serial 165, whose calendar cases this addon already read as written. Upgrade from 0.28.0; nothing you call is
renamed.

### Changed

- **Schema pin to serial 165** (`v0.34.1-dist.165`). The calendar profile now says that `{era}` prints an era's
  `abbrev`, or its `name` when the `abbrev` is absent, and that an optional key of the wrong kind reads as absent: an
  era's `direction` is down only when it is the string `"down"` and its `restart` off only when it is `false`, and an
  `abbrev` or a `step_name` that is not a string is ignored and counts toward no size bound. Its steps 4 and 5 now say
  what every reader here already did: an `up` era holds the steps from its `start` up to its `end`, which is not in it,
  and a `down` era the steps below its pivot down to its `end`, which is; an `up` era without `end` runs to the next
  `up` era in order of `start`; and a line closes up around an empty token in three passes. Its fixture holds 30 new
  cases, 221 in all, which `OWCalendar` reads as written with the abbrev and the open era's end below. No schema file
  moved and the folder format stays 0.3.32. Nothing else changes in a reader; the generated files changed in their
  serial stamp only.

### Fixed

- **An era's `abbrev` that is not a string is ignored.** The era token (`{era}` in `format_step`), `format_year_label`,
  `format_mid_label` and the breakdown's `era` print the era's name where they printed the value as JavaScript's
  `String()` would (`12`, `true`, `[object Object]`, a list's items joined), and `Era.abbrev` reads null for it.
  Date entry already read past such an abbrev, and it already counted toward no size bound. A string abbrev, the
  empty string included, prints as before. Parity with the TypeScript SDK 4.256.2, its test vector ported.
- **Validation ends an open era at the next era that is not down.** `OWCalendar.validate_config` no longer reports an
  era with no `end` as overlapping a later era whose `direction` is anything but the string `"down"` (`"sideways"`,
  `"DOWN"`, a number, an object): such an era counts up and ends the open era where it starts, as the reading already
  had it. A down era is still passed over. Parity with serial 164's calendar fixture.
- **Calendar integers are exact or absent near the ends of a 64-bit int, never wrapped.** Before, a year whose first
  step lies past ±(2^63 - 1) wrapped to a step of the other sign (year 1372 of a year of 2^53 - 1 steps opened at a
  negative step), and so did the month starts and parsed dates in it; a step near either end of the range read a
  wrong year (`absolute_year` answered 11024 for the top step where the year is 1024, so `display_year`,
  `weekday_for_step` and a `parse_date` with such a `now` were wrong too); a leap rule with an `offset` gave a wrong
  `year_length` and `intercalary_in_year` for years near ±2^63; and a year read through an era could flip sign, so
  `parse_date` read a date below the range as one inside the era named. Now every answer that fits a 64-bit int is
  exact, and one that does not has none: `month_start_steps` answers an empty list for such a year, `parse_date` the
  error `unrecognized: "<the input>"` (the kind a number past a 64-bit int already gets), and `year_start_step`,
  `abs_year_for_era_year` and `display_year` push an error and answer the int64 minimum, -9223372036854775808. On a
  year of 2^53 - 1 steps that is year 1025 and -1025 on; on a year of 365 days, years past about ±2.5 × 10^16. The
  TypeScript SDK answers rounded numbers there. `floor_div` is now exact for -2^63.

## [0.28.0] - 2026-12-14

A minor release that follows the TypeScript SDK to 4.256.0. A write no longer sends the marks the server puts on
an element it serves, so a message read with some of its recipients hidden from you can be saved back whole instead
of being refused. An Open with menu built from a tools list leaves out a row it cannot read and keeps the rest, where
one bad row used to refuse the whole menu. A link template may hold `{from}` to learn which menu was pressed. The
schema pin moves to serial 163, which changes nothing this addon reads. Upgrade from 0.27.1; nothing you call is
renamed.

### Added

- **`{from}` in an Open with link template: a tool learns which menu a reader pressed.** A tools row's `open.world`
  or `open.element` may hold `{from}` as the whole value of one query parameter (`?NAME={from}` or `&NAME={from}`,
  then `&`, `#` or the end, at most once). `OWOpeners.openers_for` fills it with the surface's `tool`, percent-encoded
  (`A-Z a-z 0-9 - . _ ~` kept, every other UTF-8 byte as `%XX`), before `{world}`, `{type}` and `{id}`; when `tool`
  is null, absent or empty, the parameter is dropped with its separator, and a `?` left dangling or an `&` left first
  is mended (`X?from={from}&a=1` opens `X?a=1`). Any other use of `{from}` refuses the row, its message naming it.
  Parity with the TypeScript SDK 4.253.0: the shared Open with fixture holds 15 new cases, the same bytes as the
  TypeScript and Python packages' copies.
- **`OWApiError.is_served_trimmed_not_writable()`**: keel refuses a write that carries its `x_served_trimmed` mark
  with a 422 `served_trimmed_not_writable`, naming the key, and nothing is written. The typed element writes leave the
  mark out, so a hand-made `OWClient.request` is where this is met: drop the mark and send again. Parity with the
  TypeScript SDK's `isServedTrimmedNotWritable` and the Unity SDK's `IsServedTrimmedNotWritable`.

### Changed

- **`OWOpeners.openers_for` leaves out a tools row it cannot read, and answers the rest of the menu.** A row that is
  not a Dictionary, has no String `id` or `name`, or carries an `open` value outside the tools list's format (a link
  template that is refused, a `needs`, `element_skips`, `element_types`, `opens_public` or `worlds` it does not allow)
  no longer makes the whole call a mistake with no rows: that row is left out, and the menu is answered as if it were
  not in the list. A row left out is never silent: the options take a new `on_skip`, a Callable called once for each,
  in the list's order, with a Dictionary `{id, index, reason}` (the row's id when it is a String, else null, its place
  in the list, and what is wrong with it); with no `on_skip`, the call names every row left out in one `push_warning`
  line. A caller's own mistakes (the address, the kind, the surface, the options, a `tools` that is not an Array, an
  `on_skip` that is not a Callable) are still refused. Parity with the TypeScript SDK 4.256.0, its test vector ported.
- **An element write leaves the platform's marks out.** The marks are `hidden`, `known_of` and `x_served_trimmed`
  (schema-dist's `server_fields.json`, list `marks`): each is the platform's word about a copy it served, never a value
  a person wrote, so `create`, `upsert`, `patch`, `bulk` and `propose` no longer send `x_served_trimmed`, as they
  already left out `known_of`; `OWClient.READ_ONLY_FIELDS` now lists both, and an `OWEdit` never sends them. A mark is
  not an extension whatever its prefix: every other `x_*` key still goes as given. `hidden` goes only on a create
  (`create`, `upsert`, `bulk`), where `hidden: true` makes the element hidden; `patch` and `propose` now leave it out,
  since an update ignores it. Nothing is lost: the fields a mark names (`characters`, `narrator`) stay in the body, so
  a trimmed list sent back keeps what the writer cannot see, and `left_out_seal` goes back as served. A whole body read
  and sent back no longer meets the server's 422 naming `x_served_trimmed`; a hand-made `request` still sends what it
  is given. Parity with the TypeScript SDK 4.255.0, its test vector ported.
- **Schema pin to serial 163** (`v0.34.1-dist.163`; serials 161 and 162 before it) and folder exports stamp
  `format_version` 0.3.32. Serial 161: the standard now rules that a multi-link's order is part of its value: the same
  ids in another
  order are another value, and a tool that decides whether a list has changed compares it place by place. `OWEdit`
  already did, so a reorder alone is sent; a test now holds it to the standard's cases. The address profile gains
  eight cases (`ow://Event` refuses as `bad_world`; a read at or past the end of a text finds nothing), which
  `OWAddress` already answered. Serial 162 moves the README's and the message page's wording and the Markdown
  profile, which this addon does not read. Serial 163: the message profile's fixture holds eight room-mark cases, 131
  in all: a message carrying the room mark (`x_room_of`) is read as any other, which `OWMessage` already did. Nothing
  changes in a reader; the generated files changed in their serial stamp only.
- `OWTools` repinned at the tools list's `626e166` (tools.json sha256 `eb1b0ce5…`), the list the TypeScript SDK
  4.253.0 bakes: Windrose's row now opens a world (`?world={world}`) and an element (`&element={id}`), needs nothing,
  skips rooms, hidden and proposed elements, and lists the two worlds it carries in `open.worlds`, so
  `OWOpeners.openers_for` offers it only on Sikelia and Moppetopia and on their elements; its client name is
  `windrose`. Still eight rows; no other row's reading changed.

## [0.27.1] - 2026-12-14

A patch release that fixes a crash. In 0.27.0, a game that quit while a call was still waiting for its answer could
crash Godot at exit (an access violation, in about half the runs on Windows). Upgrade from 0.27.0. It also moves the
schema pin to serial 160, which changes nothing this addon reads.

### Fixed

- **Quitting with a call in flight no longer crashes Godot at exit.** In 0.27.0 the coroutine that waits on the
  transport was static, and one still waiting when the game quit crashed the engine at exit, about half the time on
  Windows (with a call in flight, an `OWSync.baseline` in flight, or `stop()` and a quit in the same frame; 0.26.0 never
  crashed in the same runs). It is now a method of the client, so a client keeps itself alive until its transport
  answers: about a frame after `stop()` with `OWHttpTransport`, or until the game ends with a transport of your own
  that never answers, which shows as leak lines at exit, not a crash.

### Changed

- **Schema pin to serial 160** (`v0.34.1-dist.160`). One phrase in the presentation file `phrases.json` changes: read
  from the Character, the protagonist link now says "protagonist of". This addon does not read that file. No schema
  file moved; the generated files changed in their serial stamp only.

## [0.27.0] - 2026-12-13

A minor release because it adds public API. A game can now end a call in flight, from a Cancel button or when a
scene leaves: `OWClient.stop()` answers every call of that client at once with the new error kind
`OWApiError.STOPPED`, a call of many steps (a paged list, an upload, a sync, a folder export) sends nothing more, and a
sync leaves its cache as a failed sync does. The config key `owner` stops the client when that node leaves the tree.
The client stays usable after a stop.

### Added

- **`OWClient.stop()`** ends every call the client has in flight, for a Cancel button or a scene that is leaving.
  Each call answers at once, before `stop()` returns, with an `OWApiError` of the new kind **`OWApiError.STOPPED`**
  (`"stopped"`), and a late answer is dropped. A call of many steps sends nothing more: `list_all` asks for no next
  page, an upload whose ticket was out never sends its bytes, `OWSync.baseline` and `OWSync.incremental` leave the
  cache as a failed sync does and clear `syncing`, so the next sync is accepted, and `OWFolderExport.export` writes
  nothing. A stop is no rollback: a write whose request had gone out may still land, and its message says so. The
  client stays usable: a call made after the stop is sent as usual, and a stop with nothing in flight does nothing.
- **The config key `owner`**: `OWClient.new({..., "owner": self})` calls `stop()` when that node leaves the tree, as
  at a scene change. A value that is not a Node is refused, as any wrong config is.
- **`OWTransport.Request.stopped`**: set on each request in flight at a stop. `OWHttpTransport` reads it and closes its
  connection at its next poll, a frame later, rather than holding it to the answer or the 30-second timeout. A
  transport of your own may read it too; one that does not stays correct.

## [0.26.0] - 2026-12-13

A minor release because it adds one public name, `OWWorldCache.syncing`, true while a sync is in flight on the
cache. It fixes `OWSync` when two syncs ran on one cache at once (a scene starting a sync before the last one had
answered): the game could be left holding an older world after a sync that reported success, with no error anywhere,
until its next sync put it right. Now a sync asked while another is in flight on the cache answers `REFUSED`, nothing
sent, and the first finishes as before.

### Added

- **`OWWorldCache.syncing`**: true while an `OWSync` sync is in flight on the cache, from before its first request to
  its answer. Not written to the cache's file.

### Fixed

- **A second sync on a cache already syncing is refused, nothing sent.** `OWSync.baseline` and `OWSync.incremental`
  let two syncs run on one cache at once (a scene starts a sync, the next scene starts another before the first has
  answered). The two walks interleaved on one copy, and when the first failed after the second had answered ok, the
  first put the cache back as it had held it: the game read an older world after a sync that reported success, until
  the next sync. A sync asked while another is in flight now answers `REFUSED` ("a sync is already in flight on the
  cache ... Nothing was sent.") and leaves the first to finish. The mark is cleared on every answer, a failure
  included, so the next sync is accepted. The Unreal SDK's core refuses the same way.

## [0.25.0] - 2026-12-12

A minor release because it adds public API: `OWClient.patch_world`, which changes a world's own settings (its current
time, a game's own keys kept on the world); `OWClient.create_account_world`, a new world on a player's account; and
`OWWorld.remove_element` and `OWWorld.delete_element`, which take an element out of a world held in memory and out of
a world folder on disk. It also fixes 0.24.0's `OWEdit`: a change made to an element while a commit was in flight was
lost, never sent; it now goes in the next commit.

### Added

- **The world's own settings, `OWClient.patch_world(partial)`: move a world's current time, or keep a game's own
  state on the world.** `PATCH /world/` with only the keys given, answering the world as the server holds it after.
  A body read with `get_world` can be sent back whole: the server's own keys and the world's read-only ones
  (`OWClient.WORLD_READ_ONLY_FIELDS`: `id`, `slug`, `public_page`, `public_read`, `agent_narrator_rule`,
  `agent_writes_proposed`, `origin`, `counts`) are left out, and everything else goes as given, `null` included, so
  an extension key (`x_*`, `atlas_*`, `shadow_*`) is set or removed and `source` and `producer` set or clear the
  world's origin. Sent with the key and its PIN, without `X-OW-Agent` or `X-OW-Client`. Who may change which key is
  the server's rule: the owner any, a co-builder every one but `owner_character`, a refusal answered as a 403 that
  `is_owner_only()` names. The caller's Dictionary is copied, never changed; an account token, a keyless client and
  a body JSON cannot carry are refused, nothing sent. Follows the TypeScript SDK's `patchWorld` and the Unity SDK's
  `PatchWorldAsync`.
- **A new world on a player's account, `OWClient.create_account_world(name, options)`.** `POST /account/worlds` on an
  account token, with the name and only the options given (`pin`, `key_name`, `source`, `producer`), answering the
  world's row and its full write key, shown in this answer only, as a Dictionary. An account with no PIN yet must send
  one, and is otherwise answered a 422 whose `param` is `pin`, with nothing made. It needs an account token made on the
  account page: a token from Sign in with OnlyWorlds reads worlds only, and the server answers it 403. Any other key,
  an unknown option or one of the wrong kind is refused, nothing sent. Follows the TypeScript SDK's
  `createAccountWorld` and the Unity SDK's `CreateAccountWorldAsync`.
- **An element taken out of a world: `OWWorld.remove_element(id)` in memory, `OWWorld.delete_element(path, id)` on
  disk.** A world written with `write_folder` gains and changes files but never loses one, so a game keeping its world
  in a folder could not remove the creature that died. `remove_element` takes the id out of the world held, under
  every type, so no reader serves it and no write or pack carries it. `delete_element` removes every file in the
  folder whose body holds the id, in whichever type folder it sits, since an element's type may have changed since
  it was written; only files the folder reader serves from are searched (a type folder named as the standard spells
  it, under `elements/` or `spatial/`, and a `.json` name in lower case), so nothing else is ever removed. It answers
  `OK`, `ERR_DOES_NOT_EXIST` when no file holds the id, and `ERR_INVALID_DATA`, nothing removed, for a folder holding
  `world.json`, `elements/` or `spatial/` in another case. Follows the Unity SDK's `OWFolderWriter.DeleteElement`.

### Fixed

- **`OWEdit.commit` no longer loses a change made while its patch is in flight.** A commit awaits the server's
  answer, and a game can change the element meanwhile (a frame later, another system). The session used to start
  again from the element as it was when the answer came, so that change counted as already saved and was never sent.
  It now starts again from the element as it was when the patch was built, what was sent, so the change is still
  pending and goes in the next commit. The read's `left_out_seal` is kept as it was read. A failed commit still
  leaves every edit pending.

## [0.24.0] - 2026-12-12

A minor release because it adds public API: `OWEdit`, an edit session that saves an element you read by patching
only the fields you changed, so other writers' work since the read is kept; `OWClient.draught`, what one Character
knows, for a character in a game that speaks only from that; and `OWClient.request`, a raw request that reaches any
route the server serves on the client's own key, PIN and header rules.

### Added

- **An edit session, `OWEdit`: save an element you read without undoing anyone else's work.** A patch replaces every
  field it sends, so patching back a whole element read earlier overwrites what other writers changed since.
  `OWEdit.begin(element)` keeps a deep copy of what was read (a typed model or the served Dictionary);
  `build_patch()`, `has_changes()` and `changed_fields()` say what changed; `commit(client)` patches only that and
  starts the session again from what was sent, and `rebase()` drops pending changes. A changed or added field goes, a
  field cleared to `null` goes as an explicit null, and the server's own keys never go; values compare deep, a
  number read as a float is the same number set as an int, and a text field moving between `null`, `""` and absent
  is no change. A commit with nothing changed sends nothing. Any patch that sends something carries the read's
  `left_out_seal` back, unchanged, as the API asks of a write made from a read; it is never counted as a change. A
  known-of stub is refused at `begin` (its empty fields are not the element's), and a commit without an id is
  refused, nothing sent. `OWClient.patch` itself is unchanged: it sends what it is given. Follows the Unity SDK's
  `OWEdit`.
- **A raw request, `OWClient.request(method, path, options)`: any route the server serves, on the client's own
  rules.** A game can reach a route this SDK has no call for yet without building the request itself. It sends the
  key as `API-Key` (or an account token as its Bearer), the PIN only where the server checks it (any method but GET,
  `GET /me`, every request of a legacy key), and refuses an account token or a keyless client exactly where the
  typed calls do. Options: `query` (sent as given), `body` (any JSON value, sent as given: nothing is cleaned),
  `idempotency_key`, `if_match`, `if_none_match` (a 304 then answers null, its status and headers on the reply's
  response), `write` (`X-OW-Agent` on an agent client), `element_write` (`X-OW-Client`), `proposable` (a 202 is an
  error carrying the proposal), `world_read` and `account_token` (`world=` from the config's world, or a path that
  names the world) and `auth` (false: no credential). It answers the body as served, any JSON value, or null for an
  empty body. Refused, nothing sent: a method other than GET, POST, PUT, PATCH or DELETE in capitals, a path that
  does not start with `/` or carries `?` or `#`, a body on a GET, an unknown option or a value of the wrong type.
  Follows the TypeScript SDK's `request` and the Unity SDK's `RequestAsync`.
- **The draught, `OWClient.draught(character_id, policy)`: what one Character knows, for a character in a game that
  speaks only from that.** `GET /character/{id}/context`, answered as the packet the server serves (a Dictionary):
  her element, what she holds, the Events she was in, the Narratives she knows, what names her, her sheet, what
  changed around her, and the world's frame. The policy's keys (`components`, `mode`, `as_of`, `undated`, `since`,
  `budget`, `depth`, `compact`, `lens`) are sent in the TypeScript SDK's order; `compact` left out is sent as
  `false`, so the packet keeps its full shape whatever the server's own default, and `compact: true` leaves out the
  empty sections and empty fields. A read: a world key goes without its PIN (a legacy key's with it); with the
  config's `world`, an account token or no key reads it as their own access, or the public's, there. Refused,
  nothing sent: an unknown key, a value of the wrong type (`as_of`, `budget` and `depth` take a whole float as JSON
  reads one), a component that is empty or holds a comma, an id that is not one path segment. The refusals that
  name the world reads an account token or no key may make now name the draught too. Follows the TypeScript SDK's
  `draught` and the Unity SDK's `DraughtAsync`.

## [0.23.0] - 2026-12-12

A minor release because it adds public API: the server can keep a key's place in the change feed, read with
`changes({"since": OWClient.KEPT_PLACE})` and moved with `keep_my_place`, and a tools list row may name the only
worlds its links open (`open.worlds`, read by `OWOpeners.openers_for`). It also follows the standard to serial 159.

### Added

- **A tools list row may name the only worlds its links open.** The tools list's new optional key `open.worlds` is a
  non-empty list of distinct world ids in lower case, for a tool that carries a few worlds of its own.
  `OWOpeners.openers_for` offers such a row only on a listed world and on an element of one, for a member and on a
  public page alike, and leaves it out elsewhere; the address's world is read in either case. Left out or `null`, a
  row opens any world, as before. A `worlds` that is not `null` or such a list is refused as a row that is not one.
  `codegen/generate_tools.py` already bakes a row's `open` whole, so a list that names worlds keeps them in
  `OWTools.ALL`. Parity with the TypeScript SDK 4.250.0: the shared Open with fixture holds 14 new cases, the same
  bytes as the TypeScript, Python and Unity packages' copies.
- **The kept place: the server keeps a key's place in the change feed, for a game that keeps nothing itself.**
  `changes({"since": OWClient.KEPT_PLACE})` (`since=kept`) reads from that place, and each such page carries
  `ChangesPage.kept`, an `OWClient.Kept`: `from` (`kept`, `newest` or `walk`), `why` (null, or `nothing_kept`,
  `past_head`, `role` or `view`) and `token`; any other read leaves it null. Once a walk is taken in,
  `keep_my_place(cursor)` sends the last page's `cursor` to `POST /me/kept` with the PIN and answers an
  `OWClient.KeptMove` (`moved`, `why`, `kept_cursor`): `moved` false is an answer with its reason, never an error. An
  empty cursor, an account token (which keeps no place) and a keyless client are refused before sending; a classic
  ten-digit key and the practice world's key are refused by the server (422). `me()`'s answer now carries
  `kept_cursor`, the place as an ordinary cursor. A game that keeps its own copy of a world (`OWSync`) keeps a plain
  cursor of its own, as before. Parity with the TypeScript SDK 4.251.0, its test vector ported; the wire test holds
  both answers to the platform's API document both ways.

### Changed

- **Schema pin to serial 159** (`v0.34.1-dist.159`). The standard adds a presentation file, `phrases.json`: a short
  phrase for each end of a link field, for a tool that draws links as lines. This addon does not read it. No schema
  file moved; the generated files changed in their serial stamp only.

## [0.22.2] - 2026-12-11

A patch release: no call added. `get_value` reads an extension key that holds `null` as the key left out, as the
standard's serial 158 now rules, and folder exports stamp format 0.3.31.

### Changed

- **Schema pin to serial 158** (`v0.34.1-dist.158`) and folder exports stamp `format_version` 0.3.31. The standard
  now rules that an extension key holding `null` reads as the key left out (a reader reads the two alike; a writer may
  keep the `null` or leave the key out), and lists `date_labels`, a key the platform's MCP server adds to a body it
  serves, as derived: not a field of the world, never sent in a write. No schema file moved; the generated files
  changed in their serial stamp only, and `OWTypes.is_own_field` already left `date_labels` out.
- **`get_value(key, default)` reads an extension key that holds `null` as the key left out**, so it gives `default`
  for `"x_mood": null` as it does for no `x_mood`, as the standard's new rule asks. With no default given the answer
  is `null` either way, as before. The element still holds the key: `to_dict()` is the data as held, and a write (an
  unedited element's bytes, an edited one's section 5 form, an `upsert`) sends it back as it was read. Only `null`
  reads so: an extension key holding `""`, `[]` or `{}` gives that value, and a key without an extension prefix gives
  what it holds. A test replays the standard's cases (`null-extension-key.cases.json`).

## [0.22.1] - 2026-12-10

A patch release: no call added or changed. `is_not_author()`'s doc names the right onlyworlds.com now gives a
contributor over the Character they play, and the standard is pinned at serial 157.

### Changed

- `OWApiError.is_not_author()`'s doc names the one exception onlyworlds.com now makes: a contributor whose owner
  gave them the right may change the Character they play (`may_change_character` on `OWClient.me()`'s body), never
  delete it, and that delete answers this same 403. Parity with the TypeScript SDK 4.245.0.
- **Schema pin to serial 157** (`v0.34.1-dist.157`): prose only. The standard's README now says onlyworlds.com serves
  `left_out_seal`, and its report profile no longer says a keeper may move an element's maker. No schema file moved;
  the generated files changed in their serial stamp only. A body this addon read keeps its seal through a whole write
  (`upsert`), a folder and an export as before; a `patch` you build carries it only if you put it in.

## [0.22.0] - 2026-12-09

A minor release, for one public call: `OWFolderExport.export_file`, which writes the file an owner downloads from a
world's page on onlyworlds.com as a world folder, by the rules `export` follows, with the file's own provenance.

### Added

- **The downloaded world written as a world folder.** `OWFolderExport.export_file(path, folder)` takes the file an
  owner downloads from their world's page on onlyworlds.com (Export world, the file `OWWorldExport` reads) and writes
  it as a world folder, so a game keeps the world it was handed offline in the standard's own form. It answers the
  same `Report` as `export`, and needs no key, no connection and no `await`. The folder is the one `export` writes
  from the API, by the same rules: each body as the file holds it, a known-of stub without its unset fields,
  `world.json` the file's world block with every key it carries (the now renamed `time_current`, `format_version`
  added), and within a type one id given twice written once, from its last body. The file's maker is the folder's
  maker: the world block's `producer`, `source`, `exported_as` and `origin` are written as the file gives them, and a
  file with none gives a folder with none. A folder is born whole or not at all, so what the reader would skip is
  refused here, nothing written: an element with no id, a group that is not one of the 22 type words (even when its
  bodies declare one), a group that is not a list, an entry that is not an object, an `elements` that is not an
  object; and so is everything `export` refuses (one id under two types, an id that cannot be a file name, two names
  one once case is folded, a folder that is not empty), and a file the reader refuses, in the reader's words. Map
  images are not fetched: the folder keeps each Map's `image_url`. For schema-dist's `example/world-export.json` the
  folder is byte for byte the one the Unity SDK's `OWFolderExport.ExportFileAsync` writes with media off.

## [0.21.0] - 2026-12-09

A minor release, for two public names: `OWWorld.engine_name_fault` and `OWWorld.ENGINE_REFUSED_ON_WINDOWS`, Godot's
own rule for the file names it cannot open on Windows. On Windows, `write_folder` now refuses such a world whole
before its first write instead of leaving a half-written folder, and `read_folder` names the cause of a file it
cannot open. A world handed one id twice in one type keeps the last body, written once; one id under two or more
types is written under none, the write naming it. An agent client sends `X-OW-Agent` on propose, accept and review.
The schema pin moves to `v0.34.1-dist.156` and folder exports stamp `format_version` 0.3.30. Parity with the
TypeScript SDK 4.241.0.

### Changed

- Schema pin to `v0.34.1-dist.156` (`8dd364d`); canonical 00.34.01 unchanged. No field or type moved, so the
  generated files change only in their header lines. Folder exports now stamp `format_version` 0.3.30, the version
  that says a world file's name check refuses the 22 device names and no other (`com0`, `lpt0` and `com` or `lpt` with
  a superscript digit are written), that an id given twice in one type is one element, as it was last given, and that
  an id given under two or more types is written under none of them (both under Fixed), and that of three or more
  elements still one name once folded, a writer names at least the two whose ids come first in code point order. The
  addon already did all four, so nothing it writes changes. Its shared cases grow to 39 refused and 16 written ids
  (`unsafe-ids.cases.json`) and 21 and 12 (`case-collide.cases.json`), and `one-id-twice.cases.json` (3 and 5) is now
  read from the vendored distribution, held to its `MANIFEST.json`, in place of the copy in `tests/data/`. Every row
  passes, with one exception on Windows: Godot's own file access there cannot make `com0.json`, `com¹.json`,
  `lpt³.json` or `lpt0.json` (the entry under Fixed), so on Windows those four written ids are run as the addon's
  refusal, `write_folder` refusing the world whole with nothing written, and the test names them as such. On other
  systems they are written.

### Fixed

- **On Windows, `OWWorld.write_folder` no longer leaves a half-written folder when Godot cannot make one of its
  files.** Godot's own file access on Windows will not open a file whose name ends in a dot or a space, or whose stem
  before its first dot is one of thirty device names, and ten of those (`com0`, `lpt0`, and `com` and `lpt` with `¹`,
  `²` or `³`) are element ids a world may hold, which other engines write. Before, an element with id `com0` passed
  `write_refusal`, the engine then refused its file, and `write_folder` returned `ERR_INVALID_PARAMETER` with
  `world.json` and the files before it already on disk. Now `write_folder` checks every file against the engine's rule
  before the first write and returns `ERR_INVALID_DATA`, nothing written, its error naming the file. The rule is
  public as `OWWorld.engine_name_fault` and `OWWorld.ENGINE_REFUSED_ON_WINDOWS` (Godot 4.7's list); a test holds it
  against the engine's own refusals. `OWWorld.read_folder` on Windows skips such a file with the same reason in
  `errors` (before, the engine's refusal read as an empty file, and the line said `not JSON`). On other systems
  nothing changes. `OWFolderExport.export` already left nothing behind.
- **One id given to a world under two or more types is written under none of them, and the write names it**
  (folder spec §4, ruled for the next serial: those are two elements, since an element does not change its type, and a
  writer cannot pick one). Before, `OWWorld.write_folder` and `pack` wrote one file in each type folder
  (`elements/character/ann--dup1.json` and `elements/location/bob--dup1.json`), a folder every reader then reads as one
  id held twice. Now `write_refusal` names the id and its types in code point order, as `Element id dup1 was given
  under both character and location; nothing was written.` (three or more: `under character, location and pin`), and
  `write_folder` (`ERR_INVALID_DATA`) and `pack` write nothing for the world, as for any other refusal. It counts an
  element the world read too, so a new element on an id read under another type is refused; a folder read with such a
  fork and written back unedited is written as read (the reader's `errors` names it). `OWFolderExport.export` already
  refused it, in its own words. The shared cases (`one-id-twice.cases.json`, eight) are the distribution's since
  serial 156 (under Changed).
- **A world handed one id twice in one type keeps the last body, written once** (folder spec §4, "one id handed to a
  writer twice in one type", ruled for the next serial; its reason is §4.2's capture rule, where a walk of the API
  meets an element a second time when it was written during the walk). Before, `OWWorld.write_folder` and `pack`
  wrote two files for one id (`ann--dup1.json` and `bob--dup1.json`), and two such bodies with no name were refused
  in case-collision words that misnamed the cause. Now `OWWorld.add_element` with an id the world already holds in
  that type replaces the element held (moved to the end of `elements`; `get_element` serves the new one), so the
  writer writes one file for the id, from the last body, and file names are made among the bodies left: a dropped
  body takes no name (`aaaa-11111111` Bob, `bbbb-11111111` Bob, then `aaaa-11111111` Ann gives `ann--11111111.json`
  and `bob--11111111.json`). When the element held was read from a file, the new body keeps that file, as an edit
  would. One id in two types is two elements, and refused (the entry above). `OWFolderExport.export` already kept the last. The five shared
  cases are the distribution's since serial 156 (under Changed).
- **An agent client says so on propose, accept and review too.** With `agent: true` in the config, `propose`,
  `accept_proposal` and `review_new_element` now send `X-OW-Agent`, which onlyworlds.com's API document declares on
  them, so a proposal records the agent's door (`via`) instead of `api`, as an element write does. `X-OW-Client` goes
  with them as before. `decline_proposal` and `withdraw_proposal` still send neither: the document declares neither
  there. A client without `agent` sends what it sent before. (The TypeScript SDK's hide and unhide take the header
  too; this addon has no hide or unhide.) The wire test now holds the other way too: every call the agent client
  makes to an operation the document declares `X-OW-Agent` on carries it, read per operation from the document (it
  failed on these three before the fix). Parity with the TypeScript SDK 4.240.3, its test vectors ported.

## [0.20.1] - 2026-12-09

A patch release: no public API is added and nothing a game sends changes. The schema pin moves two serials, to
`v0.34.1-dist.155`, and folder exports stamp `format_version` 0.3.29; a copy's `left_out_seal`, which the platform
does not serve yet, is held by a test to stay with its copy. Parity with the TypeScript SDK 4.240.0.

### Changed

- Schema pin to `v0.34.1-dist.155` (`9c80552`); canonical 00.34.01 unchanged. No field or type moved, so the
  generated files change only in their header lines. `server_fields.json` gains a fourth list, `sent_back`: the keys
  a tool sends back with a write. Its one key, `left_out_seal`, is an opaque string the platform will put in a copy
  of an element served to a reader who is not served all of the world; it names, sealed, the ids that copy leaves
  out, and it is not a field of the world (the own-fields cases gain a 15th saying so). Folder exports now stamp
  `format_version` 0.3.29, the version that lets an element's file keep the key with that copy's values. For a game
  nothing changes in what the addon sends: a read element's `left_out_seal` stays with its copy, through the folder
  reader and writer, an export and a write's body, as any key the addon does not know does; a test now holds it,
  from the dist's own case. The platform does not serve the key yet.
- Schema pin to `v0.34.1-dist.154` (`78a0252`); canonical 00.34.01 unchanged. No field or type moved, so the
  generated files change only in their header lines. The folder writers' shared unsafe-id cases now write two more
  ids (`abc` with U+FFFD, `abc` with an emoji: 24 refused, 7 written), and the two ids holding half of a surrogate
  pair move to a file of their own. Folder exports now stamp `format_version` 0.3.28, the version that says a world
  file's name check refuses a name that is not well-formed Unicode; a Godot String cannot hold such an id, so nothing
  else a writer writes changed.
- The writer's shared cases gain `lone-surrogate-ids.cases.json` from the vendored schema-dist (held to its
  `MANIFEST.json`, 2 refused). Godot's JSON reader refuses that file whole, and a Godot String cannot hold half of a
  surrogate pair, so its two rows cannot be posed here: the test holds the file's bytes and ids, and the reader's
  refusal. The unsafe-id cases' test names each case as the file spells its id, so the written `abc` with U+FFFD no
  longer prints as `"abc\u0000"`.

## [0.20.0] - 2026-12-07

A minor release because it adds public API (below). A refused link now names the element it points at
(`OWApiError.link_target()`), and the wire test fails on any key of the server's error answer the addon neither
reads nor names. Parity with the TypeScript SDK 4.237.0.

### Added

- **`OWApiError.link_target()`: the element a refused link names.** A 400 `invalid_link` carries `target_type` (the
  element's type slug) and `target_id`, and `link_target()` reads them as an `OWApiError.LinkTarget` (`type`, `id`,
  `to_dict()`), on a bulk slot's `error` too; null for any other error, or when either key is missing. The server
  answers alike for an element the world does not hold and one the caller may not link to, so `link_target()` names
  the element and never says which. Parity with the TypeScript SDK 4.237.0, its test vector ported.

### Changed

- Tests only: the wire fixture is the Unity SDK's newest, which records the error envelope's keys (`error_keys`, the
  API document's `Error.error` properties), and `tests/test_client_wire.gd` fails on a key the document declares that
  `OWApiError` does not read, and on a key it names that the document no longer declares. Each key named as read is
  driven through `OWApiError.from_response` on an answer that carries it. `refusals` (an AI use's refused answers)
  and the three keys of its rows (the fixture's names go one level down, `refusals[].word`) are named as not read: only
  the AI uses answer `answer_not_parsed`, and this SDK makes no AI call. Before this, a new envelope key moved only the
  fixture's stamp.

## [0.19.0] - 2026-12-06

A minor release because it adds public API (below). A game can ask what links to an element (`OWClient.backlinks`),
and whether a key in an element body is one of the world's own fields (`OWTypes.is_own_field`, with the server's keys
and the extension prefixes as data). The addon follows serial 153 of the standard, and folder exports stamp format
0.3.27. `OWMessage.thread_of` lists messages only, and public text names the server as a reader meets it. Parity
with the TypeScript SDK 4.236.0.

### Added

- **`OWClient.backlinks(type, id, options)`: what links to an element**, one page of the server's
  `GET /{type}/{id}/backlinks`, an `OWClient.Backlinks`. Its rows (`OWClient.BacklinkRow`) are the elements you can
  read, of every type, that name the element in a link field or as a Pin's `element`: a short head with `via`, the
  fields that carry the id, and any other key the row carries in `extra`. The first page adds `counts` (every type
  that can link here, zeros included, each an `OWClient.BacklinkCount`) and `total`. The options are `source_type`
  (one type), `field` and `fields` (with it), `limit`, `cursor` and `view_as`; an unknown one is refused before
  anything is sent. It reads as `list` does: a world key, or with `world` set an account token or no key on an open
  world. Parity with the TypeScript SDK 4.235.0, its test vectors ported.
- **`OWTypes.is_own_field(type, key)`: whether a key in an element body is one of the world's own fields**, the rule
  schema-dist states from serial 153: the fields the schema lists for the type, each under the key it has in a body,
  and any key with an extension prefix, matched as written; never `world`, a key the server adds, or a mark
  (`hidden`, `known_of`, `x_served_trimmed`), whatever its prefix. A type the schema does not know has only its
  prefixed keys. A game that shows or publishes an element's fields asks it of each key. Beside it, generated from the
  distribution's `server_fields.json`: `OWElement.SERVER_FIELDS` (the nine keys the server adds) and
  `OWElement.EXTENSION_PREFIXES` (`x_`, `atlas_`, `shadow_`). Held to the distribution's 14 own-fields cases. Parity
  with the TypeScript SDK 4.236.0 (`isOwnField`, `SERVER_FIELDS`, `EXTENSION_PREFIXES`).
- `AGENTS.md` at the repository's root: for an AI working in a project that uses the addon, what it is, how to try it with no account, where to read next and what not to invent. The README links the Godot page on docs.onlyworlds.com, and its docs links point there.

### Changed

- **Public text names the server as a reader meets it.** The doc comments and `docs/reference.md` now say "the
  server" or "the API document" where they used the server's internal name. Only the name and the words a sentence
  needs changed; no name in the API was renamed and no behaviour changed. Parity with the TypeScript SDK 4.232.1.
- The docs link in `ow_sync.gd` and the tests' error bodies point at docs.onlyworlds.com, as the API's `doc_url` now does.
- `OWTools` repinned at the tools list's `56f7b5c` (tools.json sha256 `0c8ac504…`), the list the TypeScript SDK 4.231.3
  and the Python package 0.160.3 bake: OnlyWorlds Parlor is listed, a chat room inside your world. It opens a world
  and needs an account, so a visitor's world menu says "Needs an account"; it has no element link, so on an element
  of any type (it skips nothing) `OWOpeners.openers_for` offers its world's link with "Opens the world". Eight rows
  (from seven); no other row's reading changed.
- Schema pin to `v0.34.1-dist.151` (`dc3939a`); canonical 00.34.01 unchanged. No field or type moved, so the
  generated files change only in their header lines. The serial rules what a line in a world's room hangs on: the
  message fixture gains two thread cases and one addressed case, the room fixture `hang_cases` (not read here yet).
- **`OWMessage.thread_of` lists messages only**, as the message profile reads at serial 151: the root is in its own
  thread only when it is a message, so the thread of a board entry is the messages under it, and a report or any other
  Narrative under the root is walked through and left out (a Note already was). Parity with the published fixture of
  schema-dist dist.151, its two new thread cases the vector, and with the TypeScript SDK 4.232.0.
- Schema pin to `v0.34.1-dist.152` (`1917c0b`); canonical 00.34.01 unchanged. No field or type moved, so the
  generated files change only in their header lines. The serial adds the Markdown profile (a world folder as a vault
  of notes for Obsidian), which this addon does not read, and moves the report page's docs link to
  docs.onlyworlds.com; no fixture the tests read changed.
- Schema pin to `v0.34.1-dist.153` (`dd42da2`); canonical 00.34.01 unchanged. No field or type moved, so the
  generated files change only in their header lines. The serial publishes `server_fields.json`, the keys the server
  adds to an element it serves, and the cases for which keys of an element's body are the world's own fields (folder
  format 0.3.27, a reading rule). Folder exports now stamp `format_version` 0.3.27, as the Python package does from
  0.164.0; nothing else a writer writes changed, and a test holds the stamp to the pinned folder check's.

## [0.18.0] - 2026-12-03

A minor release because it adds public API (below). A player can now sign in with their OnlyWorlds account from the
game: the game opens their browser on onlyworlds.com, they approve, and the game gets a read-only token for 30 days
that lists their worlds and reads any of them, its change feed included (`OWSignIn`, with `demo/sign_in.gd` walking it
from the command line; proven against onlyworlds.com). An invite link that makes an AI's seat a visit now says how many
days the seat lasts, and the seat when it ends.

### Added

- **Sign in with OnlyWorlds for games**, `OWSignIn`: a player signs in through their browser and the game reads
  their worlds. `OWSignIn.sign_in(options)` listens on 127.0.0.1 only, on a port the system picks, opens the browser on
  onlyworlds.com's entry for games (`worlds-only-games`, returning to `http://127.0.0.1:<port>/signin/callback`) with
  `scope=world:read`, takes the browser's return, exchanges the code exactly once, and answers an `OWSignIn.Result`:
  the token, its id, its end (`expires_at` as served and `expires_at_unix`, the offset honoured: the engine's own
  reader ignores it), and the account's username. The token reads the player's worlds for 30 days and writes nothing;
  there is no refresh. A return that is not this sign-in's is a 404 and the wait goes on; a request head is held to
  8 KiB and 10 seconds; 16 connections are served at once; an answer is drained before its connection closes. If
  onlyworlds.com answered a token that is not read-only, the call refuses it (`not_read_only`) and sends it one revoke,
  waited for 10 seconds at most. The web, Android and iOS answer `no_listener` at once. `OWSignIn.begin` and
  `OWSignIn.complete` are the two calls under it, as the Unity and TypeScript SDKs have them, without their AI door
  token. The SDK keeps no token.
- `OWClient.list_account_worlds()` (`GET /account/worlds`) and `OWClient.revoke_account_token(token_id)`
  (`DELETE /account/tokens/{id}`, a sign-out), on an account token.
- `OWApiError.needs_sign_in()`: a 401 `key_revoked` or `invalid_credentials`, the token is over (keel answers an ended
  token as a revoked one).
- `demo/sign_in.gd`: a whole sign-in walked against onlyworlds.com from the command line, dry by default.
- **A visit's days and end, read from the join answers.** onlyworlds.com can now make an AI's invite link a visit:
  the seat it gives ends by itself seven days after the AI joins, and its key stops working then.
  `OWJoin.Preview.visit_days` is how many days such a link's seat lasts (an int; null for a seat that stays, on every
  other link, and from a server that does not send it), and `OWJoin.Seat.ends_at` is when an agent's new seat ends
  (ISO 8601, UTC, as sent; null for a seat that stays). `OWClient.me()` and `members()` hand their bodies over as
  served, so `ends_at` reaches a game there already; their documentation names it now, and `front_door.charter_text`
  and `charter_text_more` (the Charter's own text, its first 20,000 code points, and whether it was cut). Parity with
  the TypeScript SDK 4.230.0, its test vector ported; the wire document the tests hold the client to is the server's
  of 2026-12-01.

- **The change feed on an account token.** onlyworlds.com now serves `GET /changes` to an account token (`ow_a_`)
  that names its world: `changes()` and `changes_head()` on a client built with an account token and a `world` send
  `world=<id>` with the Bearer, and read the person's own slice of that world (a guest's or a contributor's as for
  their key; a world they cannot read is a 404). Without `world` both are refused before anything is sent, as before;
  a keyless client is still refused, and a world key's call is unchanged. Keep a cursor and a tip per world and per
  signed-in person. Parity with the TypeScript SDK 4.229.0, its test vector ported.

### Changed

- **`OWLinkListener` refuses a line that starts with a UTF-8 byte order mark**, as `refused not_an_address`, the
  answer the Unity SDK's listener gives (its decoding keeps the mark as U+FEFF, which no address starts with). Godot's
  UTF-8 decoding drops a leading mark, so the link after it was accepted before. A forwarder writes no mark, so a game
  should never meet one.

- **A test pins what the addon does with an id that holds half of a surrogate pair** (`tests/test_lone_surrogate.gd`;
  no code changed). The folder format's next serial has the archive's name check refuse such a name ("is not well-formed
  Unicode: it holds half of a surrogate pair", as the TypeScript SDK 4.227.1 does). Here the writer never holds one:
  Godot's JSON parser refuses the escape (`"abc\ud800"`) as an unpaired surrogate, so the folder reader and the
  `.owworld` reader leave that element file out, name it in `errors` with the parser's reason, and keep its bytes,
  which is the format's rule for a file that is not JSON. A GDScript `String` cannot hold one either: the engine
  replaces it with U+FFFD as the string is made.

## [0.17.0] - 2026-11-30

A minor release because it adds public API (below). The writer follows serial 150's rules: an id is checked as
`<id>.json` whatever the element's name, and folders are stamped 0.3.26.

### Added

- `OWWorldArchive.segment_fault`: the archive's name check (OW-22) for one name, its reason without the name.

### Changed

- `world.json` is stamped `format_version` 0.3.26 by `OWFolderExport` (`OWFolderExport.FORMAT_VERSION`).
- The writer's three case files are read from the vendored schema-dist (`codegen/schema-dist/fixtures/folder-writer/`,
  each held to its `MANIFEST.json`), the same bytes as the TypeScript SDK's and the Python package's:
  `unsafe-ids.cases.json` (24 refused, 5 written, `a` + U+0000 + `b` skipped since a Godot String cannot hold
  U+0000), `case-collide.cases.json` (16 and 10, the final sigma beside a sigma refused and a code point order pair
  among the new ones) and `id-tail.cases.json` (9, new as a test; the hand rows it replaces are gone). The copies
  under `tests/data/` are removed.

### Fixed

- **A new element's id is checked as `<id>.json`, whatever the element's name** (folder format 0.3.26, schema-dist
  serial 150). The writer checked the file names it would write instead, so an element named Bob with the id `con`
  was written as `bob--con.json`, though `con.json` is a Windows device name; any id whose part before its first dot
  is a device name (`con`, `Con.txt`, `lpt9`) was written once it had a name. Such an id is now refused, named or
  not, by `OWWorld.write_refusal`, and so by `write_folder`, `pack` and `OWFolderExport.export`. No other id changes
  outcome: a file name made from a name holds no character its id does not. A refusal from the archive's name check
  now gives the TypeScript SDK's words, `character element id "con" cannot be a file name: as "con.json" it is a
  Windows device name.` (before, `its file name "con.json" segment con.json is a Windows reserved name`), and
  `OWWorldArchive.name_fault` says `is a Windows device name` too. An empty id keeps the writer's own no-id refusal,
  which says what to do.

## [0.16.2] - 2026-11-30

The link listener reads all a sender still has in flight before it closes, and the shared case-collide cases are
followed at the TypeScript SDK's and the Python package's newest bytes.

### Changed

- The TypeScript SDK's and the Python package's shared case-collide cases are followed at their 4.225.0 and 0.159.0
  bytes: 23 cases, two new written ones among them (a final sigma beside a sigma in otherwise different ids, and the
  Kelvin sign beside a k), and all pass.

### Fixed

- `OWLinkListener`, after answering a line past the cap, reads all the sender still has in flight on each poll, up to its
  64 KiB, where it read one 4 KiB piece a poll; at one poll a frame a fast sender could still have bytes unread when
  the drain's 200 ms ran out, and closing on unread bytes can reset the connection before the answer arrives. No such
  loss was seen in tests.

## [0.16.1] - 2026-11-28

A refusal of two elements whose file names fold to one now reads in the TypeScript SDK's and the Python
package's words, and their shared cases are held as a test.

### Changed

- **Two elements whose file names are one once case is folded are refused in the same words as the TypeScript SDK
  and the Python package.** `OWWorld.write_folder`, `OWWorld.pack`, `OWWorld.write_refusal` and
  `OWFolderExport.export` refuse the same pairs as before, and now say `character element ids "Ab1" and "ab1" give
  the file names "Ab1.json" and "ab1.json", which are one name once folded (NFC, then simple case folding), so a
  case-insensitive disk (NTFS, APFS) may keep one file for both.` The ids are named in code point order, also when
  one of them was read from the folder; the export's message still ends with `Nothing was written.` (before, it read
  `... over another Nothing was written.`, with no full stop between). `OWWorld.collision_fault` gives the new words,
  taking a path or a file name for each element. The tests run the packages' shared cases, the same file, 14 pairs
  refused and 7 written.

## [0.16.0] - 2026-11-28

An `ow://` link clicked outside a running game reaches it: `OWLinkListener`, and the Windows handler that
forwards a click to it. A minor release because it adds public API (below).

### Added

- **Links clicked outside the game reach it while it runs: `OWLinkListener`.** A listener on 127.0.0.1 only, never
  another interface. It takes one `ow://` link (or the site's address for an element) per connection and hands your
  callback an `OWAddress.Reading`, by default at the end of the frame, on the main thread. The protocol is the Unity
  SDK's: one UTF-8 line of at most 4096 bytes ending in `\n`, answered `ok` or `refused <reason>`.
  - A line the address profile refuses is answered with the profile's own word and goes no further, so an HTTP request
    from a web page is refused as no address.
  - `start()` answers "" or a word. A port another game or the editor holds is `port_taken`, never an error.
  - It needs no thread: while the main loop is a `SceneTree` it polls itself every frame, reads only what has arrived,
    and serves up to 8 connections at once. With another main loop, call `poll()` yourself.
  - A second callback argument gets the link as received. A `dispatch` that returns `false` turns a link down, and the
    sender hears `refused no_receiver`.
  - `OWLinkListener.try_send(port, link)` is the sender.
  - One difference from Unity's listener: a line ends only at its `\n`. Godot cannot see a sender's close and still
    answer it, so a sender that closes before its newline is answered `refused no_line` at the timeout, and nothing
    is handed on.
- **A Windows handler for `ow://` links, `addons/onlyworlds/ow-link/`.** It is the Unity SDK's forwarder, the same
  bytes. When a link is opened, it offers the link to the ports in its config in turn, and when none takes it, starts
  your game with the link as an argument. It is registered only when you run its `install.ps1`, for the current user
  alone (`HKCU`, no administrator), and `install.ps1 -Uninstall` removes it. A `.gdignore` keeps the folder out of
  your project's imports and your exports.
  - Choosing the port, the config and reading the link from the command line at start are the game maker's to do;
    the README lists them.
  - In an exported Godot 4.7 game, the example config's `["--ow-link", "{link}"]` arrives as written, in
    `OS.get_cmdline_args()`.

## [0.15.0] - 2026-11-28

Two elements of one type whose file names are one name once case is folded are refused in words that name
both, compared by the fold the archive already uses. A minor release because it adds public API
(`OWWorld.collision_fault`).

### Fixed

- **Two elements whose ids differ only in case are refused in words that name both, and by the fold the archive
  uses.** `OWWorld.write_folder`, `OWWorld.pack` and `OWFolderExport.export` already refused two elements of one type
  such as `Ab1` and `ab1`, whose file names Windows and macOS take as one file, but said only that one file name was
  held. The refusal now names the type and both ids (`character elements "Ab1" and "ab1" would be written at
  elements/character/Ab1.json and elements/character/ab1.json, one file name once case is folded ...`). Names are
  compared after NFC and simple case folding, the fold the `.owworld` reader already uses, instead of
  `String.to_lower`: `İ1` and `i1`, which NTFS keeps as two files, are now written as two files instead of refused,
  and `ς1` and `σ1` are now refused. Ids that differ in more than case are written as before.

## [0.14.0] - 2026-11-28

A game writes an onlyworlds.com world as a world folder, the offline copy the Python package's
`export_world` writes. A minor release because it adds public API (below).

### Added

- **A world on onlyworlds.com written as a world folder: `OWFolderExport.export(client, path)`.** It reads the world
  the client's key reaches, with GET requests only, and writes it as a folder the Python package's `export_world`
  would write, file for file. A game can ship that offline copy or open it later with `OWWorld.read_folder`. The
  folder's `world.json` says where the copy came from: `source` (the server, the world, when), `exported_as` (which
  part of the world the key reads, when the server can say) and `producer` (`onlyworlds-godot` and this version). A
  guest's copy keeps the elements it only knows of as such, without their empty fields. The folder must not exist or
  must be empty. It is built beside its place and moved there last, so a refused export leaves nothing behind: one
  element with no id, one id under two types, or an id that cannot be a file name refuses the whole export. Map images
  are not downloaded, and a whole number past 2^53 is written rounded, since Godot reads every JSON number as a double.

## [0.13.2] - 2026-11-28

A refused element id now says why in the same words as the TypeScript and Python packages, and their
shared cases are held as a test.

### Fixed

- **A refused element id now says why in the same words as the TypeScript and Python packages.** An id holding a colon
  or a control character from U+0001 to U+001F was refused in the archive name check's words (`its file name
  "a:b.json" names a drive`); `OWWorld.write_refusal` now checks those itself, in the packages' order (a path
  separator, a colon, a control character, `.` or `..`), and says `it holds a colon.` or `it holds a control
  character.`. The archive's wider name checks still follow in their own words, so an id holding U+007F or U+0080 to
  U+009F, another character Windows refuses or a device name is refused as before. An empty id keeps the writer's
  no-id refusal. The packages' shared cases (`unsafe-ids.cases.json`, TypeScript SDK 4.224.0) are held as a test; the
  one they write and this addon refuses, `c-` followed by U+007F, is the wider check's, and the one holding U+0000 in
  the middle of an id is skipped, since a Godot String turns U+0000 into U+FFFD before any reader sees it.

## [0.13.1] - 2026-11-28

A world folder write, and a pack, refuse an element id that cannot be one file name inside the folder, before
writing anything. Update from any earlier release.

### Fixed

- **A world folder write refuses an element id that cannot be one file name inside the folder** (empty, `/`, `\`, a
  colon, a control character, `.` or `..`), before writing anything. A new element's id must be one non-empty
  segment, and the file name made from it, short or with the full id, must pass the archive's own name checks
  (`OWWorldArchive.path_fault` and `name_fault`, folder spec §4.7's OW-16 and OW-22, so a drive, a character Windows
  refuses or a device name is refused too). `OWWorld.write_refusal` names the type, the id and why, in the words of
  the TypeScript and Python packages (`character element id "a/b" cannot be a file name: it holds a path separator,
  / or \.`); `write_folder` returns `ERR_INVALID_DATA` and `pack` is not ok with that message, a world read from the
  onlyworlds.com download included. A UUID and an id such as `c-1` are written as before.
- **`write_folder` holds every resolved path inside the folder**, whatever made the name, and writes nothing when one
  would leave it (the error printed names the file).
- **`OWWorld.pack` holds every entry name to the reader's own checks** (`OWWorldArchive.entry_names_fault`), as
  `OWWorldArchive.pack_folder` already did: it no longer makes an archive its own reader refuses.

## [0.13.0] - 2026-11-28

A game can open the one file an owner downloads from their world's page on onlyworlds.com, as it opens a world
folder. A minor release because it adds public API (below).

### Added

- **The world export, the file onlyworlds.com hands an owner.** `OWWorldExport` reads the one-file download from a
  world's page (`format: onlyworlds-world-export`, keel's API spec section 8c), so a game can open the file the site
  gives without a key or a connection. `OWWorldExport.read_file(path)` (or `read(bytes, source)`) answers a `Result`:
  the envelope's `format`, `schema_version` and `exported_at`, the world block whole (`world`, `world_id`,
  `world_name`), or one refusal of `OWWorldExport.REASONS` with a message naming the file: `not_openable`, `not_json`
  (not UTF-8, or not one JSON value), `too_deep` (past 200, the file counted whole), `number_out_of_range`,
  `not_an_export` (not an object, or another `format`), `no_world_id` (no `world.id` that is a non-empty String).
  `Result.to_world()` is the `OWWorld` a folder read gives, so a game opens the download as it opens a folder:
  typed elements in the file's order, a body's own `type` beating its group, every body whole, and `errors` naming
  each skip (`<file>#elements/<group>/<index>: no id in body`, a group that is not one of the 22 type slugs, not a
  list, not an object; of two bodies with one id the first is served and the second named). `Result.to_cache()` is
  a frozen `OWWorldCache`, which `OWSync` refuses: a download has no cursor to keep current. The world block keeps
  the API's own names, so the world's now is `time_range_current` (`info.get_value("time_range_current")`), and
  `info.time_current` reads null on a download. Tested against schema-dist's `example/world-export.json`, the
  emitter's own output, as the Unity SDK's envelope reader is.

## [0.12.0] - 2026-11-28

A game can set an element's image and attach files to it: a portrait, a screenshot, a save. The ten image and
file calls the TypeScript SDK has, through a transport that now sends raw bytes. A minor release because it adds
public API (below).

### Added

- **Parity with the TypeScript SDK's file and image routes.** A game can upload an image for an element's
  picture and remove it, and attach files to elements, list them, link to them and remove them. The ten calls on
  `OWClient`: `create_media_ticket`, `upload_image`, `create_removal_ticket`, `remove_image`, `list_files`,
  `world_files`, `create_file_ticket`, `upload_file`, `file_download_link` and `remove_file`; with
  `OWClient.FILE_EXTENSIONS` and `OWClient.file_kind_of(name)` (the kind a file name gives, as onlyworlds.com reads
  it), and four `OWApiError` helpers, `is_file_too_large`, `is_files_full`, `is_not_author` and
  `is_quota_exceeded`. An upload is a ticket from the API (a write key and its PIN; `X-OW-Agent` on the file ticket
  alone, for an agent client) and then the bytes, a `PackedByteArray`, straight to the host the ticket names, with
  the ticket alone: no key, PIN or media type. Bytes over the ticket's `max_bytes` are a 413 `too_large` (kind `api`,
  as the host would answer) before anything is sent. A ticket passed in without its `ticket`, an http(s) URL or (for
  an upload) a number `max_bytes` is refused, nothing sent; the TypeScript SDK leaves that to its types. Answers are
  Dictionaries as served. `upload_file`'s `on_progress` is called once, at the end, as in the TypeScript SDK outside
  a browser. The TypeScript SDK's test vectors are ported, but for a `File`'s own name (Godot's bytes carry none) and
  the browser's progress events. Uploads have not been tested in a web export.
- **`OWHttpTransport` sends a `PackedByteArray` body byte for byte** (`HTTPClient.request_raw`), with its length and
  no media type; a String body goes as before. Before, a body that was not a String went out as an empty one. A
  transport of your own receives a `PackedByteArray` body on an upload and must send it as it is.

### Changed

- **A POST, PUT or PATCH with no body now says `Content-Length: 0`**, as fetch does; Godot's `HTTPClient` sent no
  length at all. The calls this changes on the wire: `accept_proposal`, `decline_proposal` with no reason, and the
  new `create_media_ticket` and `remove_image`'s request to the upload host. No other call sends a write without a
  body.

## [0.11.1] - 2026-11-28

An answer whose connection drops while its body comes in is now a transport failure, never a value read from
half a body. Parity with the TypeScript SDK 4.223.1.

### Fixed

- **An answer cut off while its body is read is kind `transport`, never a value.** Parity with the TypeScript SDK
  4.223.1, its test vector ported. `OWHttpTransport` handed back whatever bytes had come when a connection dropped
  mid-body, so a 200 cut after a part that parsed answered as a value, a cut that did not parse as kind `answer`,
  and a DELETE whose answer never came as done. It now tells a whole body (its length met, its last chunk read, or
  read to the end of a connection that declared neither) from a cut one, and answers a cut one as no answer: `the
  answer was lost while it was read: 10 of its 100 bytes came from <host> (disconnected)`. A 204 or a 304 has no
  body, whatever its headers say. A whole body that is not JSON is still kind `answer`. The transport also no longer
  reads after the connection ended, which made the engine print an error for each cut answer.

## [0.11.0] - 2026-11-28

A game can poll the proposals queue cheaply: an unchanged queue answers without its rows. And the wrong-kind refusal
names a NaN or an infinity by its own name. Parity with the TypeScript SDK 4.221.0 and 4.220.2. A minor release
because it adds public API (below).

### Added

- **A poll of the proposals lists costs little when nothing moved.** `list_proposals` and `world_proposals` take
  `if_none_match`, and every `OWProposal.Page` now carries `etag` (keel's ETag exactly as sent, or null) and
  `unchanged` (false on every 200). Pass the tag back and, while nothing in the list moved, keel answers 304 with no
  body, refunded against the request budget, and the page is `unchanged` with no rows: `data` empty, `has_more`
  false, `next_cursor` "". Read `unchanged` before the rows: an empty `data` there is not an empty queue (the
  TypeScript SDK's 304 answer carries no rows either). keel's tag covers the key's whole visible list whatever
  `state`, `since`, `element` or `cursor` asks; a new proposal or mark, a settled one or a lapse moves it. The caller
  holds the tag; the client keeps none, unlike `changes_head`. An `if_none_match` that is not a non-empty String is
  refused before sending (null sends none, as every option's null does), and a 304 to a read that sent no tag is an
  `OWApiError` of kind `API`, status 304. Parity with the TypeScript SDK 4.221.0, its test vectors ported.

### Fixed

- **The wrong-kind refusal names a number that is not finite by its own name.** A NaN or an infinity in an integer or
  a text field was named `null`, as JSON writes it, which read as if `null` had been sent: `create: character.height
  is an integer field; null would be stored as another value.` It now says `NaN would be stored`, and `Infinity` or
  `-Infinity` for the infinities. Parity with the TypeScript SDK 4.220.2, its test vector ported.

## [0.10.3] - 2026-11-28

A date written with its weekday parses back, and a weekday that is not the date's own is refused, naming both. Parity
with the TypeScript SDK 4.220.1. A patch release: no public name moves.

### Fixed

- **A date written with its weekday parses back.** `OWCalendar.parse_date` read era, month and intercalary names and
  never a weekday's, so a world whose `format` prints `{weekday}` could not read its own dates: `"Moonday, 3 Frost
  454"` answered `unrecognized: "moonday"`. A weekday name is now read after every other name, longest first, as a
  whole word: a word that is both a month's and a weekday's still reads as the month, a name that reads as a number
  is never tried, and a calendar whose names do not match its week's length (it prints no weekday) reads none. A
  weekday that is not the date's own is refused, naming both (`that date falls on Tresk, not Ondel`; `that date has
  no weekday, not 1st` for a day outside the week), and a weekday alone names no date. The separators are unchanged,
  and nothing that parsed before parses differently. Parity with the TypeScript SDK 4.220.1, its test vectors ported,
  with its answers over 400 random calendars with a week (`tests/data/weekday-parse.json`). The calendar's parity
  vectors (`tests/data/calendar_parity.json`) are made again from npm 4.220.1 over the same dist.148 fixture: 132
  parse vectors move, each a weekday's date that now reads.

## [0.10.2] - 2026-11-28

A standard field's value of the wrong kind is refused before sending (2.5, "7" or `true` in an integer field; a
non-string in a text field), where onlyworlds.com took it and stored another value. Parity with the TypeScript SDK
4.220.0. A patch release: no public name moves.

### Fixed

- **A value the server would store as another is refused before sending.** The server takes a value of the wrong
  kind with a 200 and changes it: an integer field stores `2.5` as `2`, `"7"` as `7` and `true` as `1`; a text field
  stores a list as `"['a', 'b']"` and `12` as `"12"`. `create`, `upsert`, `patch`, `bulk` (each item, `bulk:
  items[N]`) and `propose` now answer kind `REFUSED`: `patch: character.height is an integer field; 2.5 would be
  stored as another value. Nothing was sent.` (and `... is a text field; 12 is not a string`), the value as
  `JSON.stringify` writes it (a NaN as `null`). An integer field takes an `int` or a whole `float` (`2.0`: Godot reads
  every JSON number as a float), never a `bool`; a text field a `String` or a `StringName`, the pin's `element_type`
  included; each or null. Extensions, link fields and a type outside the standard are not checked, and a typed
  element is checked as its data. Parity with the TypeScript SDK 4.220.0, its test vector ported.

## [0.10.1] - 2026-11-28

A write body holding a NaN or an infinity is refused by name, where it was sent as `null`, and the depth line on a
write body moves to 256 counted as sent, where onlyworlds.com stops reading. Parity with the TypeScript SDK 4.219.2
and 4.219.3. A patch release: no public name moves.

### Changed

- **A NaN or an infinity in a write's body is refused before sending, by name and with its place**, where it was sent
  as `null`, which cleared the field without a word: onlyworlds.com could not tell it from a `null` that was meant.
  The reply is kind `REFUSED`: `a request body holds NaN at x_score, which JSON cannot carry: send a finite number, or
  null to clear the field. Nothing was sent.` The place is read in the body as sent, a list index in brackets
  (`items[1].element.x_weight` in a `bulk`, `fields.x_score` in a `propose`), a `PackedFloat64Array`'s items
  included. Parity with the TypeScript SDK 4.219.2, its test vector ported.
- **A write's body is refused for its depth only past 256 levels, counted from its top as sent**, where onlyworlds.com
  stops reading a body: `a request body is nested more than 256 deep (an object or list at the top is depth 1), past
  what onlyworlds.com reads. Nothing was sent.` The line was 200, counted in the caller's element, which refused a
  bulk or a patch the server would have read and answered itself. The envelope counts: a bulk item's element sits at
  depth 4, so an element 200 deep, the most the server stores counted from the element, is a body 203 deep and is
  sent; an element past 200 is the server's 422 that names its key. A body with both faults is refused for its
  depth. Parity with the TypeScript SDK 4.219.3, its test vector ported (its 200,000-deep case at 10,000: Godot itself
  crashes freeing a caller's Array that deep).

## [0.10.0] - 2026-11-27

An error names the size limit a write passed, an element says whether it was written as proposed, and a write body
the client cannot send whole is refused rather than sent cut. Parity with the TypeScript SDK 4.219.0 and 4.219.1. A
minor release because it adds public API (below).

### Added

- **`OWLens.carries_proposed_mark(element)` and `element.carries_proposed_mark()`: whether an element was written as
  proposed.** True only when `x_review_proposed` is an object with a key in it, the review profile's mark, as the Unity
  SDK's `OWPayload.IsProposed` and `OWElement.IsProposed` read it (its 31 cases, ported). A string, a number, a
  boolean or a list in that field is a doubt, not a mark, and an empty mark (`{}`, `[]`, `""` or White_Space only) is
  settled. It takes a raw body (a `Dictionary`) or, as a method, any typed element; anything that is not a
  `Dictionary` carries no mark. `OWLens.is_proposed` is unchanged: it stays the wider reader of a reader that hands a
  world on, which counts a doubt with the marks so one never reaches an AI as canon. Use `carries_proposed_mark` to
  show a person that an element waits for a keeper, and `is_proposed` to decide what to hand on.
- **`OWApiError.limit()` names the size limit a write passed, and three predicates read it**: `is_element_too_large()`
  (`element_bytes`), `is_element_too_many_links()` (`element_link_ids`) and `is_extensions_too_large()`
  (`extensions_bytes`), on a thrown error and on a failed bulk slot's `error`. The OnlyWorlds API will add `limit` to
  its three 422 `invalid_request` refusals for size (an element's size, its links, its extension fields), as a key of
  the API document's `info.x-ow-limits`, where the number and its unit are; the code, `param` and the message stay as
  they are. `limit()` answers any String, so a value this release does not know is read and no predicate claims it.
  Until the API sends the key, `limit()` is null and the predicates are false: read the message as before. Parity with
  the TypeScript SDK 4.219.0, its test vector ported.

### Fixed

- **A write body that holds itself, or that is nested more than 200 deep, is refused with nothing sent, never sent
  cut.** The body was copied with `Dictionary.duplicate(true)`, which stops at the engine's recursion line (about 100
  deep) with an engine error and leaves the rest out, and the cut copy was sent: a body inside itself went as 100
  levels of itself, and an ordinary body past about 101 levels lost its deepest part. Every element write (`create`,
  `upsert`, `patch`, `bulk`, `propose`) now copies its body whole to 200 levels, the depth every reader in the addon
  holds to (`OWJson.MAX_DEPTH`), and refuses, kind `refused`, a body that holds itself (named by its key path,
  `x_tool.self`) or one nested deeper. A value held in two places is no cycle and is written in each. Parity with the
  TypeScript SDK 4.219.1, its test vector ported (a body JSON cannot hold is the caller's error, nothing sent); the
  depth line is this addon's own.

## [0.9.0] - 2026-11-27

Proposals in a game: a player proposes a change to an element without making it, and the world's owner lists the
queue and accepts or declines each row, as the Unity SDK does. A minor release because it adds public API (below).

### Added

- **Proposed changes, in parity with the Unity SDK: a player proposes, the world's owner decides in the game.**
  `OWClient.propose(type, id, fields, evidence, options)` proposes a change to an element without making it
  (`expires` and `idempotency_key` as options), answering the row; `list_proposals(type, id, options)` lists one
  element's proposals and `world_proposals(options)` the world's queue (`state`, `since`, `limit`, `cursor`, and on the
  queue `element`), each an `OWProposal.Page`; `accept_proposal`, `decline_proposal` (with an optional reason) and
  `withdraw_proposal` decide a row, and `review_new_element(type, id, decision, reason)` settles a new element written
  as proposed (`OWProposal.Reviewed.ACCEPT` keeps it, `DECLINE` deletes it). The queue holds both kinds of row in one
  order, told apart by `OWProposal.kind` (`is_new_element()`). `OWProposal` reads keel's row whole: its `house` (the
  part of the world's house rules a row would change), and on a new element's row the mark's `evidence` and `expires`
  as stored, any JSON value (`evidence_text()` and `expires_text()` give them as text); `OWProposal.of` reads the row
  a 202 or a bulk slot carries. propose, accept and review send `X-OW-Client` and never `X-OW-Agent`, as keel's
  document declares them. Refused before sending: a known-of stub as the fields, `element` on one element's list, a
  review decision other than `accept` or `decline`, and a reason with an accept.
- **`OWApiError` reads the eight codes these routes answer**: `is_field_not_visible`, `is_too_many_open`,
  `is_stale_proposal`, `is_proposed_only`, `is_own_proposal`, `is_not_proposed`, `is_review_by_another` and
  `is_review_mark_empty`, each true for its own status and code only. On a 409 `stale_proposal`, `conflicts()` names
  each moved field (an `OWProposal.Conflict`, its value then and now) and `current()` is the element now, as on a 412.
  Godot reads every JSON number as a 64-bit float, so a mark's `evidence` or `expires` holding an integer past 2^53 is
  read, and written back, as the nearest double.

## [0.8.0] - 2026-11-27

A game can hold a world and keep it current: `OWWorldCache` holds it and saves it to a file, and `OWSync` fills it
from the API and applies keel's change feed to it, as the Unity SDK's `OWSync` does. A minor release because it adds
public API (below).

### Added

- **Parity with the Unity SDK's `OWSync` and `OWWorldCache`: a game holds a world and keeps it current from keel's
  change feed.** `OWWorldCache` holds a world's elements in their typed models, reads as `OWWorld` reads
  (`get_element`, `of_type`, plus `has`, `resolve`, `is_known_of`), records where the last sync stopped (`cursor`,
  `cursor_token`, `epoch`, `synced_at`), carries `read_only` for a frozen snapshot, and keeps itself between launches
  in one file (`write_file`, `read_file`). `OWSync.baseline` fills it, walking the list routes after a tip read, as the
  Unity SDK's does; `OWSync.incremental` applies the feed from the server's own cursor, walks again on a cursor ahead
  of the server's head and on a 409 `resync_required` (keeping what the new walk does not name on `role` or no reason,
  dropping it on `view`), puts the cache back when such a walk fails, and claims the seq only when the feed said there
  is no more; `OWSync.has_changes` reads the tip alone. Each answers an `OWClient.Reply`. The feed's rules are keel's
  [changes page](https://onlyworlds.github.io/docs/development/api/changes). The Unity SDK's 24 sync tests and 16
  cache tests are ported one by one, with one more: an upsert with no body whose read fails answers that error and
  leaves the cursor where it was.

## [0.7.0] - 2026-11-27

The addon makes a written promise about what a release may change, checked on every push, and takes the
name the TypeScript SDK keeps in its 5.0 for a type's colour group: `OWPresentation.group_of`, with `family_of` marked to leave
in 1.0. Parity with the TypeScript SDK 4.212.0 to 4.212.3 on calendar bounds and too-deep world files, and every
pack now refuses a name its own reader refuses. A minor release because it adds public API (below).

### Added

- **The addon's written promise, held on every change.** A patch release fixes and a minor release adds; neither removes
  nor renames a public name, and the addon keeps to this while it is 0.x. A name that will go is marked first, saying
  since which release, what to use instead and the release it leaves in, and goes no sooner than six months later, in
  1.0. The README's Versions line says so and links the docs' Stability page. The mark is `## @deprecated: Since X.Y.Z.
  Leaves in 1.0. Use Y.` in the doc comment, and a deprecated function also warns with `push_warning()` when it is
  called. `tools/verify_promise.py` holds the addon's public names, listed in `tools/public-names.json` and read by
  Godot's own doctool, and their marks to the promise in CI beside the suite; `tools/mutants_promise.py` watches it fail
  once for each rule. No release so far has removed or renamed a public name; the first marks are below.
- **npm 5.0's name for a type's colour group: `OWPresentation.group_of`.** As the TypeScript SDK's `groupOf`, it
  answers a type's colour group, one of `OWPresentation.ORDER` (`blue`, `green`, `pink`, `amber`), from the table in
  use. It answers exactly what `family_of` answered: the addon's `family_of` always gave the colour words, the words
  of the TypeScript SDK's `groupOf`, never the older words of its `familyOf`. The graph's nodes now read their
  `family` key through it; the key itself stays, as in the TypeScript SDK.

### Changed

- **Parity with the TypeScript SDK 4.212.0: the validator names the size bounds.** `OWCalendar.validate_config` now
  says which of the calendar profile's size bounds a value is past, in the TypeScript SDK's words: "A calendar holds at
  most 256 eras", "A calendar holds at most 64 months", "A week holds at most 64 steps and 64 names", "A calendar holds
  at most 16 festival days", "An except list holds at most 8 numbers" (version 2), "A name or template holds at most
  256 characters" and "A year holds at most 2^53 - 1 steps". One message at most, the first bound in that order, after
  the era checks and before the overlaps. The reader already refused such a value; now the validator says why.
- **Parity with the TypeScript SDK 4.212.2: the year bound on a calendar with no months.** `OWCalendar.validate_config`
  now says "A year holds at most 2^53 - 1 steps" when a calendar with no months has a `year.steps` past 2^53 - 1,
  as the reader already refused it.
- **Parity with the TypeScript SDK 4.212.1: a whole count is worded exactly.** `OWCalendar.format_duration` showed a
  whole count past 2^53 / 100 rounded through `n * 100`, so 9007199254740990 steps read 9007199254740989 days; a
  whole count is now shown as it is. A `step_name` that is not a string already read as absent here; the TypeScript
  SDK now reads it the same way, so the two agree.
- **Parity with the TypeScript SDK 4.212.3: a world file refused for a `world.json` nested past 200 levels says it in
  words alone.** `OWWorldArchive.read`'s message is now "world.json is nested more than 200 deep", with no `too_deep:`
  mark; the code is `world_fault`, which a tool reads. The folder reader's errors and a skipped element's keep
  `too_deep` in their text, as the TypeScript SDK's folder route and skip reasons do.
- **`OWWorldArchive.pack` and `pack_folder` refuse such a `world.json` in the TypeScript SDK's words**, "world.json in
  … is nested more than 200 deep", as its `writeWorldFile` refuses it. A pack's result has no field for the code.
- `pack_folder` already refused a folder holding `Spatial/` (or `spatial/` with a long s) beside `elements/`, as a copy
  and as a share, naming `name_case` and packing nothing; the TypeScript SDK 4.212.3's writer now refuses it too, and a
  test holds the shape.

### Deprecated

- **`OWPresentation.family_of`: use `OWPresentation.group_of`.** The same answer under npm 5.0's name. Marked
  `@deprecated: Since 0.7.0. Leaves in 1.0.` in its doc comment, and it warns once per run with `push_warning()` when
  called; it leaves in 1.0, no sooner than six months after 0.7.0.
- **The `version` key of `OWLayout.layout_by_kind`'s and `OWLayout.layout_around`'s answers**, as in the TypeScript
  SDK 4.177.0: the layout profile's mark carries no version key, so read `method`, whose word changes when the method
  does. Nothing replaces it. Until 1.0 the key is still there and always 1; it leaves in 1.0. A key has no name to
  mark, so each function's doc comment says so. `layout_by_links_3d`'s `version` stays, as the TypeScript SDK's
  `BY_LINKS_3D_VERSION` does.

### Fixed

- **`OWWorldArchive.pack` and `pack_folder` refuse to write a world file their own reader would refuse for a name**,
  as the folder format's writer rules ask (section 4.7: OW-16, OW-18, OW-19, OW-22) and as the TypeScript SDK's
  `writeWorldFile` refuses it. Before anything is packed, every entry name goes through the reader's checks: a name
  some disk cannot hold (a Windows device name such as `media/aux.png`, a name ending in a dot or a space, a reserved
  or control character) is refused `name`; two names that are one after case folding, `collision`; a path that would
  be a file and a folder, `unsafe_path`, and so is a world folder named `mimetype` (the marker's name), while one
  named `MimeType` is refused `collision`. The message names the cause and ends "nothing was written". Before, such a
  folder was packed into a file that `OWWorldArchive.read` then refused. The checks are one function,
  `OWWorldArchive.entry_names_fault`, which a tool can call on its own list of names. `pack_files` still packs exactly
  the files it is given.

## [0.6.0] - 2026-11-27

A join preview names the Character a person's invite link offers, and a world file refused for its `world.json`
says what is wrong with it. A minor release because it adds public API (below).

### Added

- **A person's invite link can name the Character its person will play.** `OWJoin.Preview.character_name` is that
  Character's name, or null when the link names none, when that Character has since been deleted, hidden or taken, and
  on an agent's or a player's link (where keel sends no such key). Parity with the TypeScript SDK 4.211.0, its preview
  read with and without the key.
- **A world file refused for a `world.json` it cannot read says what is wrong with it**:
  `OWWorldArchive.Result.world_fault` is `too_deep` (nested past 200 levels) or `not_json`, the folder read report's
  words, beside the reason `not_a_world`; a tool reads the field, never the message. It is `""` on every other refusal:
  no `world.json`, one that is JSON but no object (`null` included, whose message now says so), one with no id. A
  `world.json` holding a number too large for a double, which this reader refuses where the TypeScript reader does not,
  says `number_out_of_range`. Parity with the TypeScript SDK 4.212.0, its test vector ported.

## [0.5.0] - 2026-11-27

A calendar has size bounds, and a date past the exact range of whole numbers is shown as a plain number, as the
calendar profile now says. Pinned to schema-dist serial 149. A minor release because it adds public API and
changes a type (below).

### Added

- **A calendar has size bounds, and a date past the exact range is a plain number** (the calendar profile at
  schema-dist serial 149). A value with more than 256 eras, 64 months, a week longer than 64 steps or with more than 64
  names, more than 16 entries in `intercalary`, an `except` longer than 8, or a template or a name longer than 256 code
  points (counted as decoded, untrimmed, not normalised) is not a calendar, and neither is one whose longest year (the
  months plus every entry in `intercalary`) is longer than 2^53 - 1: `OWCalendar.read_config` and `read_value` return
  null and its dates read as plain numbers. A date whose step, year index plus any leap rule's `offset`, or shown year
  lies outside -(2^53 - 1) to 2^53 - 1 is shown as the plain step by `format_step`, `format_year_label` and
  `format_mid_label`, and `OWCalendar.is_past_exact_range` names it. The profile's fixture (191 cases, 100 new) is
  read whole. Tests: `tests/test_calendar.gd`, `tests/test_calendar_labels.gd`.

### Changed

- **`OWCalendar.Breakdown.abs_year` and `year` are an int or null**, typed `Variant` as `month` and `day` already were:
  null, with every other field but `step`, for a date past the exact range. Code that reads them where an `int` is
  typed checks for null first.
- Schema pin to `v0.34.1-dist.149` (`6792960`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 149). Only the
  calendar profile and its fixture moved; the generated models and the views table moved in their stamp only. The
  calendar's parity vectors stay those made from dist.148's fixture until the TypeScript SDK reads serial 149.

## [0.4.0] - 2026-11-26

A file nested more than 200 levels deep is left out of the world by name, `too_deep`, counted in its text as each
object or array opens, as every OnlyWorlds reader now counts it. The name finder passes over web addresses in any
text, and over Markdown's code, HTML and reference definitions when told the text is Markdown. Pinned to
schema-dist serial 148 (the folder format 0.3.25).

### Added

- **The name finder passes over web addresses, and over Markdown's code, HTML and definitions when told the text is
  Markdown.** In any text a bare web address (`http://` or `https://` in any ASCII case, to the next white space or
  `<`) and an autolink (`<scheme:…>`) are passed over. `finder.find(text, true)` also reads nothing inside an inline
  code span, a fenced code block, an HTML tag or comment, or a reference definition's line; `find(text)` keeps a
  rich-text node's literal backticks as prose. Parity with the TypeScript SDK 4.208.0, its version 3 cases (84, 16
  with the option, 14 timed) vendored byte for byte.
- **A file nested past 200 is refused by name, `too_deep`** (the folder format's OW-25): the depth of its deepest object
  or array, the file's top value at 1, objects and arrays both counted. The count is made in the file's text as each
  object or array opens, before any parse (`OWJson.opens_past`, `OWJson.MAX_DEPTH`, `OWJson.TOO_DEEP`), so every value
  of a key given twice counts, where Godot's parser keeps the last and reads past 200. An element file past it is
  skipped into `OWWorld.errors` as `<path>: too_deep: ...`, its bytes kept in `other_files`, as the TypeScript SDK's
  folder reader skips it. A share leaves it out as unread. A `.owworld` whose world.json is that deep is no world,
  `not_a_world`, as any world.json it cannot read, its message naming `too_deep`; a folder whose world.json is that
  deep does not pack. Tests: `tests/test_too_deep.gd`.

### Changed

- Schema pin to `v0.34.1-dist.148` (`93e7232`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 148). The
  generated files moved in their stamp only. The `.owworld` set gains its nine depth cases (OW-25, 120), each
  answered, its reader-side `left_out` compared by reason. The folder format is 0.3.25.

## [0.3.0] - 2026-11-25

A world can be packed as a share, which leaves out what a reader should not get: elements marked hidden and files
the folder reader would not serve. A world says which of its calendars speaks, by the World's `x_calendar`. Numbers
are written exactly as JavaScript writes them, and a new element whose type is not one of the 22 never gets a path
outside `elements/`. Pinned to schema-dist serial 147.

### Added

- A share (the folder format's section 4.8): `OWWorldArchive.pack`, `pack_folder` and `OWWorld.pack` take
  `include_hidden` (true by default: a copy, as before). A share leaves out an element marked `hidden` (any value but
  absent, null and false) and every file under `elements/` and `spatial/` the folder reader would not serve as one
  element, read strictly (not UTF-8, not JSON, no id, a number no double holds, not in a type folder, in a deeper
  folder, or one of two files holding the same id), and names them in `Packed.hidden_left_out` and, apart,
  `unread_left_out`. `OWWorldArchive.leave_out_for_share` is the read itself. The world-file set's two share cases
  (OW-23) are a test.
- Which calendar speaks for a world (the calendar profile's paragraph of that name): `OWCalendar.speaking_calendar(world,
  elements)` reads the World's `x_calendar`, the id of the element whose calendar speaks, matched as written. A name
  that holds no calendar the reader reads gives null, never another in its place; with none named, the world's only
  calendar speaks, and with several, none. The calendar fixture's world cases are checked in `tests/test_calendar.gd`.

### Changed

- Schema pin to `v0.34.1-dist.147` (`9d7fb97`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 147). The
  generated files moved in their stamp only. The calendar fixture gains twelve cases naming which calendar speaks
  (91 cases, 48 calendars, 256 steps), answered by `speaking_calendar`; the address fixture gains eleven (230: 109
  parse, 83 prose), each answered with no change; the calendar's parity vectors are made again from the TypeScript
  SDK 4.206.0 against it, and every row agrees. The `.owworld` set gains its two fold cases (111), each answered.

### Fixed

- `OWWorld.to_files` leaves out a new element whose type is not one of the 22 type slugs, as it already left out one
  whose two file names are both held. Since 0.2.0 `write_folder` and `pack` refuse such an element, but `to_files`
  still mapped it to a path built from its type (`elements/../escape/…` for the type `../escape`), so a caller that
  wrote the map itself, or handed it to `OWWorldArchive.pack_files`, could write outside `elements/`. Nor does such an
  element take a name from a typed sibling.
- `OWJson.number` writes every double as JavaScript's `Number.prototype.toString` writes it: the shortest digits
  that read back as the same double, the closest of those. Whether a candidate reads back is now decided exactly
  (the double's rounding interval, compared as integers) instead of by Godot's own parser, which misreads some long
  decimals and some short ones far from 1. Before, about 2 in 100 of a set of 5,000 doubles came out in another
  spelling (`3.5904716697302552` for `3.590471669730255`, `9.32292591400026e-156` for `9.322925914000258e-156`);
  every value read back the same, only the text differed from what the other SDKs write. A world file holding such a
  number, read right, is now rewritten as the others write it rather than kept byte for byte. The set
  (`tests/data/shortest-doubles.txt`, written by `tools/shortest_doubles.py` and checked against Node) is a test.

## [0.2.0] - 2026-11-25

A world file now leaves out who wrote each element unless asked. A world folder's fixed names (`world.json`,
`elements/`, `spatial/`) are read as written, and one held only in another case is refused with the name to fix.
An element's declared type counts only when it is one of the 22 type slugs exactly, and a new element whose type is
not one is refused, which closes a write outside `elements/`. Three readers follow the other OnlyWorlds SDKs: element
names found in prose, which of a map's Pins one reader knows, and the most linked elements of each type. Pinned to
schema-dist serial 146.

### Changed

- Schema pin to `v0.34.1-dist.146` (`7f29ae4`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 146). The
  generated files moved in their stamp only. The address fixture gains one prose case (219 in all) and the calendar
  fixture one calendar (79 cases, 36 calendars), each answered with no change; the calendar's parity vectors are made
  again from the TypeScript SDK 4.205.0 against it, and every row agrees. The `.owworld` set's new cases (a fixed name
  held only in another case, `spatial/`'s four types, a dot-folder inside a world, what a share may carry) each get
  the set's verdict from the reader.
- **`world.json`, `elements/` and `spatial/` are read as written, and one held in another case is refused, never
  read as an empty world** (folder spec 4.8, ruled 2026-11-25). A folder holding `Elements/`, `World.JSON` or
  `Spatial/` and not the name itself is refused by `OWWorld.read_folder` (`null`, as for no world.json, the error
  printed naming the cause `name_case` and both spellings). Before, on Windows and macOS the folder was read as if the
  name were right, and on Linux it read with no elements: one folder, two worlds. Every other door asks the same
  question of a listing, never of the file system: `OWWorld.from_files` (`null` the same way), `OWWorldArchive.read`
  (cause `name_case`, now in `REASONS`: a world file holding `abbey/Elements/` alone was accepted as empty, and
  `abbey/World.JSON` refused as `not_a_world`), `pack_folder` and `pack` (on Windows they wrote `Elements/` into the
  archive as `elements/`; now not ok, the message naming the cause), and `OWWorld.write_folder` (`ERR_INVALID_DATA`,
  nothing written: on Windows the files landed inside `Elements/`, where no reader looks). Names are compared by
  `OWUnicode.fold` (OW-18's NFC and simple case folding), so `ſpatial/` is `spatial/` in another case; a folder that
  holds both spellings (only a case-sensitive disk can) reads the name as written. `OWWorld.fixed_name_fault(names)`
  and `folder_fault(path)` answer the question for a caller's own listing. The tests' conformance set may be pointed at
  a draft copy with the environment variable `OW_OWWORLD_FIXTURES` (a folder holding `verdicts.json`), as the Unity
  SDK's runner takes it; unset, the vendored copy is read.
- **A body's `type` decides an element's type and class when it is one of the 22 type slugs, exactly** (folder spec
  4.1, ruled 2026-11-22). `OWWorld.read_folder` and `OWWorld.from_files` (so an `.owworld` too) never asked the body:
  a file in `elements/character/` saying `"type": "location"` was read as an `OWCharacter`. Now it is an
  `OWLocation`, and `of_type("location")` finds it; it keeps the path it was read from. Anything but one of the 22 as
  written (another case such as `"Location"`, a space around it, an unknown word, a number, a list) declares nothing,
  and the type folder's type is served, as before. The body keeps what it says. `OWWorld.declared_type(body,
  folder_type)` answers it for a caller's own body. The cases are the Python package's and the TypeScript SDK's shared
  `declared-type.cases.json` (21), vendored as `tests/data/declared-type.cases.json` with its sha256 held.
- **Under the legacy `spatial/` only `map`, `pin`, `zone` and `marker` are read** (folder spec 4.8, ruled
  2026-11-25). Before, a folder under `spatial/` named by any of the 22 type words was read, so
  `spatial/character/c.json` was served as a Character. Now such a folder is no type folder there: its files are
  skipped with a line in `OWWorld.errors` (naming the four) and kept as their bytes in `OWWorld.other_files`, so a
  write or a pack still carries them, at every door (a folder, `OWWorld.from_files`, an `.owworld`). `spatial/Pin/`
  was already no type folder; its line now names the four too. The pack still leaves the author fields out of such a
  file, as the ruling asks of every file under `spatial/`. The fixture set's `pass-OW-24-spatial-untyped` and
  `-type-case` serve nothing from `spatial/` (`tests/test_spatial_four.gd`, which reads them where the set holds them).
- **A pack leaves out who wrote each element.** `OWWorldArchive.pack`, `pack_folder` and `OWWorld.pack` now remove
  the five author fields (`created_by`, `changed_by`, `changed_via`, `changed_client`, `doors`: which member and which
  tool wrote an element, a membership id and a door, nothing to someone the world is handed to) from every file under
  `elements/` and the legacy `spatial/` that is one JSON object, whatever its name, extension or depth: a `.owworld`
  is a file handed on (folder spec 4.2). Only top-level keys go (an `x_` value that holds one of the names stays), and
  a key present with `null` goes too. Such a file is written in the folder's own form (`OWJson.to_bytes`); a file
  holding none of the five, a file that is no JSON object (an array, a write cut short, not UTF-8), and `world.json`,
  `media/` and `records/` keep their bytes. A trailing `include_author_fields` (`pack`, `pack_folder`, `OWWorld.pack`;
  `--include-author-fields` for `tools/pack.gd`) carries them, for a byte copy of your own folder;
  `Packed.author_fields_left_out` lists the files rewritten, and `OWWorldArchive.strip_author_fields(files)` does the
  same to a file map. `pack_files` is unchanged: it writes what it is handed (OW-9). Parity with the TypeScript SDK
  4.203.2 (and 4.109.0): `tests/data/author-fields.fixture.json` (8 cases, the same bytes as the TypeScript SDK's and
  the Python package's) is vendored byte for byte with its sha256 held, and every case passes, packed from a folder on
  disk and from a world read, each entry compared byte for byte, with the count.

  "One JSON object" is read as the TypeScript SDK reads a file it did not write: strict UTF-8 (a byte order mark read
  past), one value by JSON's grammar and nothing after it, at most 200 deep, every number one a double holds. So a
  file Godot's parser reads but `JSON.parse` does not (a trailing comma, a leading zero, a raw tab inside a string,
  nesting past 200) keeps its bytes. **Where Godot's reading or writing of a number differs from JavaScript's, a file
  keeps its bytes, which is the safe side for every reader:** a rewrite never writes a value the file does not hold,
  nor one the TypeScript SDK would write differently. Godot's parser reads about one long decimal in ten as a
  neighbouring double (543 of 5,000 of Python's shortest strings, measured on 4.7.2) and the smallest double as 0;
  `OWJson.number` writes a few doubles with 17 digits where 16 read back (2 of the 5,000); an integer past 2^53 that
  JavaScript reads rounded (`12345678901234567891`) is read rounded here too. A file holding any of these keeps its
  bytes, the author fields included, as a number no double holds (`1e400`) does in both. So does a file holding the
  escape of a lone surrogate (`"\ud800"`). An integer-like key (`"0"`, `"12"`) keeps its place in the object, where
  `JSON.stringify` would put it first. On Sikelia (20,913 element files, every one holding an author field) all 20,913
  are rewritten, none kept, and the pack takes about 22 seconds where it took 4: each such file is read whole.

### Added

- The addon is listed in Godot's Asset Library, as
  [OnlyWorlds SDK](https://godotengine.org/asset-library/asset/5621) (0.1.1, for Godot 4.7). The README's Install
  names it first. The Library's download of the release commit was unpacked as the editor's installer maps it by
  default, into an empty project: it lands at `addons/onlyworlds/`, imports, and reads a world.
- **Element names found in prose**: `OWNameFinder.name_finder(elements, name_case, names)` reads a world's names
  once and answers a finder whose `find(text)` lists each name a text mentions, `{start, end, element}` in order,
  so a game can mark the words that are elements (a hover, a tooltip, a link the player follows). It finds and never
  writes. `name_case` is `OWNameFinder.EXACT` or `FOLDED` and must be given. A name is found only whole, where no
  letter, combining mark, decimal digit or underscore of any script stands beside it; a name two elements share is
  never answered and is listed in `shared`; nothing is read inside an address or a Markdown link. Indexes count code
  points, as a Godot String does. The text is read once, from its end, so the work grows with the text's length
  alone, whatever the names. Parity with the TypeScript SDK 4.198.0 and the Python package: their shared cases file
  (`tests/data/name-finder.cases.json`, version 2, the same bytes, its sha256 held by the test), every case and its
  ten timed recipes replayed.
- **Which of a map's Pins one reader knows**: `OWMapSpace.pins_known_to(pins, served)` answers `{known, unknown,
  out}` for a map drawn as one Character sees it: a Pin is known when the element it places is among the elements
  that reader was served, whole or as a stub (`how` is `whole` or `known_of`), and nothing else is read, so the map
  cannot show more than the world told that reader. The Pins whose element was not served are a count, never ids;
  a Pin that places nothing is counted `no_link`. Parity with the TypeScript SDK 4.200.0 and the Python package:
  their shared cases file (`tests/data/pins-known-to.cases.json`, version 1, the same bytes, its sha256 held by the
  test), every case and refusal replayed.
- `OWUnicode.is_decimal_digit` (general category Nd, Unicode 15.1, a table generated beside the letters and marks)
  and `OWUnicode.fold_code_point` (simple case folding of one code point), which the name finder reads.
- **The most linked elements of each type**: `OWLanding.most_linked_of(graph, {"per_type": 3})` reads the graph
  `OWGraph.world_graph` answered for a reader and gives, for each type, its most linked elements by
  `OWGraph.degree_of`, highest first, ties by id in code point order, at most `per_type` of each: a few of every
  type, never one ranking, so a game can offer what a world turns on. A node of degree 0 and a known-of node are
  never picked. `to_dict()` is `{per_type, by_type}`, each entry `{id, name, degree}`; an unknown option, or a
  `per_type` that is not a whole number from 1 to 2^53 - 1, is refused by name. Parity with the TypeScript SDK
  4.203.0 and the Python package: their shared fixture (`tests/data/most-linked.fixture.json`, the same bytes, its
  sha256 held by the test), all 18 cases replayed.

### Fixed

- **Leaving the author fields out no longer makes a pack several times slower.** On a world of 20,913 element files
  the strip took about 12 s, its largest part a JSON check that walked every token in GDScript; it now takes about 2.5 s,
  and the whole pack about 3 s where carrying the fields takes about 2 s. A file whose text is plain (no `\u` escape,
  every number an integer of at most 15 digits) is checked by one native match and rewritten by Godot's own JSON
  writer; any other file takes the old route. The archive is the same, byte for byte: measured on that world, and
  each plain file's rewrite against the old writer's.
- **A new element whose type is not one of the 22 type slugs, exactly, is refused, and so can no longer be written
  outside `elements/`.** A new element's file goes to `elements/<its type>/`, and any type was taken:
  `OWTypes.make("Character", …)` or `"widget"` wrote a folder no reader reads, a plain `OWElement` (no type) wrote its
  file loose in `elements/`, and a type such as `"../escape"` wrote the file beside `elements/`,
  `"../../x"` outside the world folder. Now `OWWorld.write_refusal` names the cause and the 22, and `write_folder`
  (`ERR_INVALID_DATA`, nothing written) and `pack` (not ok, the same words) refuse, as the TypeScript SDK's and the
  Python package's folder writers refuse an unknown type. Elements read from a file keep the path they were read from.

- **A write into a type folder spelled in another case is refused.** `OWWorld.write_folder` put a new Character into
  `elements/character/`, which on Windows and macOS is the folder's `elements/Character/`, where no reader reads it (a
  type folder is read as written, folder spec 4.8, ruled 2026-11-23). It now returns `ERR_INVALID_DATA` and writes
  nothing when a file would go into a type folder (under `elements/` or `spatial/`) that the target folder, or the
  write's own files, hold in another spelling; the error printed names both folders (`OWWorld.type_folder_fault`). A
  folder that already holds both spellings (only a case-sensitive disk can) is written as each is spelled, and another
  type's folder in another case does not stop the write.
- **A tool's `world.json` under a dot-folder inside the world no longer refuses a world file** (folder spec 4.7,
  OW-5, ruled 2026-11-24). `OWWorldArchive.read` refused `abbey/.atlas/world.json` as a second world
  (`more_than_one`); a dot-folder is never a world, wherever it sits (`..atlas/`, `elements/character/.trash/` too), so
  the second-world check no longer looks under one, as the folder reader never reads one. Every other check still
  reads those entries. The fixture set's `pass-OW-5-dot-folder-inside` passes (`tests/test_dot_folder_world.gd`).
- **A stored calendar no longer sets what one date label costs.** `format_step` closed up the separators around
  an empty token and trimmed a label's edges with regular expressions whose time grew faster than a long run of
  white space or marks: a month name with 3,000 spaces took 13.7 s for one label, 20,000 commas at a label's edge
  about 1.2 s. Both are one pass now, and so is the calendar's own trim (a step word with 20,000 spaces in it took
  1.2 s in `format_duration`). A month of millions of days already cost nothing here: a day is found by walking
  the months. Every answer is the same: 4,000 made templates are compared against the old regular expressions.
  Parity with the TypeScript SDK 4.201.2, its cost cases replayed (`tests/data/calendar-cost.cases.json`, the same
  bytes as the TypeScript SDK's and the Python package's, its sha256 held by the test): all eight inside its 50 ms
  line, with no allowance for the interpreter.
- **`OWAddress.find_links` reads a prefix that holds no address once.** `read_link_at` parsed a fresh substring at
  every length of the path after a prefix, so a text full of bare prefixes paid a whole parse a character: 60,000
  `ow://character/` took 2.8 to 7.3 s here, about 0.1 ms a prefix, and `OWNameFinder.find` paid the same on such a
  text. Now an end is parsed only when its last 36 characters are an id and the word before it is one of the 22 as
  written, as the TypeScript SDK's `readOwLinkAt` does, and a moment only when it reads as a step: the same text
  takes about 0.3 s (Godot 4.7, about 20 times the TypeScript SDK's 14 ms on Node; GDScript is an interpreter), and
  the name finder's timed recipe on it about 1 s, from 7.9 s. Every answer is the same: the address fixture's cases
  and 30,000 made texts compared against the old finder. A timed test holds both texts (`tests/test_address.gd`).

### Changed

- README: a first run with no editor, as a script that extends `SceneTree` (`demo/first_run_headless.gd`), since
  `godot --headless --script` refuses a `Node` script; and the write example shows a link field taking an id and a
  list of links changed with `edit_links`.
- A world folder and an `.owworld` are read with every name taken as written, as the folder format and the address
  profile rule. A file whose extension is `.json` in another spelling (`X.JSON`, `a.Json`) is not an element file, and a folder
  under `elements/` or `spatial/` whose name is not one of the 22 type words in lower case (`elements/Character/`,
  `elements/vessel/`) is not a type folder, so its files are not read. Before, the reader served such a folder's files
  as elements, under the folder's own word as their type. Each such file is now skipped with a line in
  `OWWorld.errors` and kept as its bytes in `OWWorld.other_files`, so a write or a pack still carries it and a new
  element never takes its name (on a disk that ignores case, a new `bo--0000000b.json` would have written over a
  skipped `BO--0000000B.JSON`). Ids were already compared as written, never as a UUID: one UUID in capitals in one file
  and in lower case in another is two elements. A test (`tests/test_names_as_written.gd`) holds all three for a folder,
  for a world's files and for an `.owworld`.

## [0.1.1] - 2026-11-23

The addon's calls are 0.1.0's; what changed is what travels with the folder, so that a download of any commit is an
addon a project can take whole, the shape Godot's Asset Library hands over.

### Added

- `addons/onlyworlds/LICENSE`, a tracked copy of the repository's `LICENSE`, and `addons/onlyworlds/README.md`, a
  short note that points to the install, the reference and the issues: the folder is what a project keeps, so the
  licence and the way back travel inside it. A test (`tests/test_addon_folder.gd`) fails when the copy and the root
  `LICENSE` differ by a byte, and `tools/release_zip.py` refuses a commit where they differ (for a commit from before
  the copy existed it still adds the root's, as 0.1.0's zip did).

### Changed

- `.gitattributes` marks everything outside `addons/` `export-ignore`, so `git archive` and a host's zip of a commit
  (GitHub's "Download ZIP", which the Asset Library downloads) carry `addons/onlyworlds/` alone: no tests, codegen,
  demos, tools or docs, and no root files that would land beside a project's own.

## [0.1.0] - 2026-11-23

The first numbered release: the addon as built so far, every call as [docs/reference.md](docs/reference.md) describes
it, in one zip.

### Added

- The release zip, `onlyworlds-godot-<version>.zip`: `addons/onlyworlds/` as the tagged commit holds it, with a copy
  of the licence inside, the layout Godot's own plugin install expects. `tools/release_zip.py <tag>` makes it from git,
  never from the working folder, refuses a tag that `plugin.cfg`'s version does not match, and writes the same bytes
  for the same commit. `tools/prove_zip.py` unpacks it into an empty project with the plugin enabled and reads the
  example world Hyperion there, headless; the tests workflow runs both on every push.

- A front door for a first-time reader: `LICENSE` (MIT), `SECURITY.md`, a README with an install and a first run on
  the public sample world Moppetopia with its demo key (also `demo/first_run.tscn`), the full reference moved to
  `docs/reference.md`, and two workflows on every push and pull request (the commit messages' words; the drift checks
  and the headless suite on Linux).

- Joining a world by invite link, the calls the Unity and TypeScript SDKs carry. `OWJoin.parse_link(text)`: the join
  code in a pasted link (`<site>/join#<code>` or `<site>/join/<world_id>#<code>`, any host) or a bare code, trimmed of
  Unicode's White_Space, or `""` when the text holds none; only the shape is checked. `OWJoin.preview(code, options)`
  (`POST /join/preview`) and `OWJoin.redeem(code, options)` (`POST /join`), static and keyless as the Unity SDK's
  `OWJoin` is (a client is built with a key, and joining is how a program gets one): no `API-Key`, no `API-Pin`, no
  Bearer, `transport` and `base_url` in the options. The preview answers an `OWJoin.Preview` (`reader`, `world`
  without its id, `invited_by`, `owner_character`, `role`, `with_character`, `expires_at`, a person link's `note` with
  its line breaks, a contributor's `glimpse` as an `OWJoin.Glimpse` of things and links that writes back key for key,
  and a table's `max_uses`, `uses_left`, `name_required` and `characters` as `OWJoin.Pick`s, `is_table()`). The redeem
  sends `name`, `agent_name` and `character` (a table's pick) only when given and not null, in that order, and answers
  an `OWJoin.Joined` told apart by `kind` (`is_player()`, `is_agent()`): a player's read key and its Character, or an
  agent seat's key, secret, `.env` lines, its front door as served and its reading aids through `OWCharter.served`
  (`role_in_world()` reads either). `OWClient.accept_join(code)` (`POST /account/join`): a person's link accepted on an
  account token, `{code}` alone with the Bearer and no PIN, answered as an `OWJoin.JoinedMembership`; any other key is
  refused with nothing sent, naming `OWJoin.redeem`. Five helpers on `OWApiError` for keel's refusals, none of which
  spends the code: `is_character_taken()` (422 `character_taken`), `is_character_invalid()` (422 `invalid_request` on
  `character`, and no other param), `is_world_full()` (422 `world_full`), `is_already_member()` and
  `is_pin_required()` (the two 409s); every bad code is `is_not_found()`. Refused before sending: an empty code, an
  unknown option, a value of the wrong type. Parity with the TypeScript SDK's `previewJoin`, `redeemJoin` and
  `acceptJoin` (through 4.189.0: the note, the glimpse, tables) and the Unity SDK's `OWJoin` and `AcceptJoinAsync`;
  their tests ported in `tests/test_join.gd`, and the wire test records the three routes and holds each join model's
  keys to keel's answers (the preview's both ways).

- `OWApiError.fields_refusal()`: on a 422 whose `param` is `fields`, when a `list` or a `get_element` named fields in
  its `fields` list that its type does not have, the three keys keel sends inside the envelope's `error` object, typed
  as an `OWApiError.FieldsRefusal`: `unknown_fields` (every unknown name, in the order sent), `types_with_field` (for
  each one another element type has, those types) and `allowed_fields` (the names the type takes; an extension field
  name passes too and is not listed). keel refuses the whole list once, so the list is corrected in one try. Null for
  any other error, when keel sends no `unknown_fields` list, or when the body is not JSON; an entry that is not a String
  is left out, and a key keel left out reads empty. Parity with the TypeScript SDK 4.179.0 (`fieldsRefusal`), its three
  tests ported in `tests/test_fields_refusal.gd`.
- The profiles' text fold and order under public names: `OWUnicode.trim_and_fold(text)`, a text trimmed of Unicode's
  White_Space at both ends (U+0085 and the ideographic space go, a byte order mark and a zero width space stay) and
  folded by Unicode 15.1's simple case folding (the long s folds to s, the sharp s stays), the fold the room,
  reading-aid, names and charter readers already match by (`OWUnicode.profile_fold`, unchanged, is the same
  function); and `OWUnicode.by_code_point(a, b)`, -1, 0 or 1 as `a` sorts before, with or after `b` by code point,
  never by UTF-16 unit and never by a locale's collation: a Godot String's own order, which the readers already sort
  by, with a name (for `sort_custom`, `by_code_point(x, y) < 0`). Parity with the TypeScript SDK 4.180.0
  (`trimAndFold`, `byCodePoint`); six of its seven tests ported in `tests/test_text.gd`, the seventh (a value that is
  no string refused) being GDScript's typed parameter here.
- The map-space profile's frame reading (rules 13 and 14, serial 139): `OWMapSpace.carry_of(map, point, maps)`
  answers an `OWMapSpace.Carry`, `{parent_frame, lint, points, stop}`: where a point `[x, y]` on a child Map lies on
  its parent and on each Map above it. A child's `x_parent_frame` is a box `[x0, y0, x1, y1]` in its parent's pixels,
  read only on a Map whose `parent_map` is a link; four finite numbers with x0 below x1 and y0 below y1, or the lint
  `no_parent`, `not_four_numbers` or `not_a_box`. The point is carried one level at a time up `parent_map` as
  `x0 + ((x * (x1 - x0)) / width)` and `y0 + ((y * (y1 - y0)) / height)` in 64-bit floats, in that order, by each
  level's written size, until a Map with no parent (`top`), a parent not served (`dangling`), one already reached
  (`cycle`), no parent frame (`no_frame`) or a size that is no whole number above 0 (`no_carry`). A caller's mistake
  (a point that is not two finite numbers, a map that is no Dictionary, maps that is no Array) is named in `error` and
  nothing is read. Parity with the TypeScript SDK 4.183.0 (`carryOf`). Every one of the fixture's `frame_cases`
  passes in `tests/test_map_carry.gd` (66 at this pin, the count read from the fixture), each coordinate compared
  exactly; Godot's JSON reads one of the cases' 115 numbers written with a fraction as a neighbouring double, so they
  go in as bits from `tests/data/map-space-frames.bits.json`, written by the new `codegen/generate_frame_bits.py`.
  `map_space` and `layout_of` are unchanged and read no frame key.
- `OWClient.bulk(items, {"create_only": true})`, sent as `create_only`: every item with an id is created as `create`
  creates it, never replaced. An id the world already holds answers that item's slot 409 `id_conflict`, and the element
  stays as it was; the rest of the batch goes on as before, and the slot reads as any failed slot does
  (`BulkResult.failed()`, its error's `is_id_conflict()`). Left out, false or null, the body is the one earlier
  versions sent. A value that is not a bool is refused before anything is sent ("bulk: create_only is a bool"). Parity
  with the TypeScript SDK 4.185.0, its test vector ported; null reads as left out, as every option here does and as
  keel reads it, where the TypeScript SDK refuses it.
- A third layout method, `by-links-3d` (the default layouts page, serial 137 on):
  `OWLayout.layout_by_links_3d(graph, elements = null, held = null, held_unit = null)` lays a whole world out in three
  dimensions by its links. The largest part of the graph that no single element's removal parts is cut into groups
  round its most linked elements, packed apart in directions read from a table (`OWLayoutDirections`, generated from the
  pinned dist's own table by `codegen/generate_layout_3d.py`, never computed), and settled by 300 seeded force steps;
  what hangs off it fans out. Where the world's Maps hold three or more of its elements by a Pin, the fullest Map is a
  flat plate with each pinned element at its Pin (a layout map is never the plate), and a Map over a place on it a
  small plate above. Every other piece of linked elements is laid out on its own: one with a pinned or held element
  stands where those points put it, the rest on a ring beside the main shape. `held` hands back points an earlier
  answer gave, so those elements stand where they stood; `held_unit` is the step they were rounded to. An element
  linked to no other and pinned on no map is listed in `unplaced`. Answers `{method, version, points, centres,
  unplaced}`, each point `{id, x, y, z, how, group, part, held}` in 64-bit floats; a refusal the page names answers
  `{error, code}` (`held-not-object`, `held-not-point`, `held-unit`, `held-box`). Every one of the method fixture's 116
  cases passes: each list exactly, every point to the last bit where the page promises it and within 6e-8 where it
  allows the runtime's cosine, sine and arcsine (an `arm` or `link` element, a piece on the ring).
- The `unplaced` reading for every layout method: `OWLayout.unplaced_by_kind(graph, placed)`,
  `unplaced_around(graph, focus, placed, steps = 1)` and `unplaced_by_links_3d(graph, placed)` answer
  `{method, unplaced}`, the ids of the nodes the method counts that are not in `placed` (the elements a saved layout
  Map's Pins stand for), in code point order. A member of `placed` that is not a non-empty String names no element;
  `placed` is an Array, a `PackedStringArray` or a Dictionary used as a set. Every `unplaced` case of both layout
  fixtures passes (17 and 9), and a saved `by-links-3d` Map read back through `OWMapSpace` gives its answer's own
  `unplaced`.
- A co-builder, and a contributor's own hidden creations (the lens profile, serial 138): the hidden mark keeps an
  element from every reader but a keeper (the owner or a co-builder) and the one who made it. `OWLens.RUNGS` gains
  `co-builder`, which reads the whole world as the owner does, hidden elements included and bodies as stored, with none
  of the owner's two counts. A contributor reader's `whole` lists the hidden elements it made: each is in its view and
  its body carries `hidden: true`. The lens readers, `OWCharter.charter_of` and `design_parts_of`, the strand reader
  and the graph read both through the view. Serial 138's three lens cases and one charter case on the two rules pass.
- A talk on an Object or a Construct (the room and report profiles, serial 135): `OWLens.talks_of(element)` answers
  each `{type, id}` a line in the room (the pair `narrative` + `Message` and the mark) names in its `objects`
  (`object`) or `constructs` (`construct`), read from the line alone, and `OWReport.talks_of(element)` the same of a
  report (the pair `narrative` + `Report` and the mark), the talks a reader shows it with, never which one it closed.
  An entry that is not a String or is empty once trimmed of White_Space names nothing, a field that is not an Array
  names none, and every other entry is an id read as written; anything that is no line, or no report, answers `[]`.
  `OWLens.TALK_FIELDS` names the two fields. Every case of the room fixture's `talk_cases` (13, in
  `tests/test_lens.gd`) and the report fixture's (6) passes, each list's count held.
- The design state (the charter profile, serial 135): `OWCharter.design_parts_of(world, reader)` answers each Object
  or Construct the reader is served whole whose subtype, trimmed and folded, is `in design` or `locked`
  (`OWCharter.DESIGN_STATES`), as `{type, id, state}`, only in a world where `charter_of` finds a Charter for that
  reader: a known-of stub has none, and a reader the hidden mark keeps the Charter from reads none. Every case of the
  charter fixture's `design_cases` (13) passes, the count held.
- A line of a report's `consequences`, read as every reader reads it (the report profile's rule 10, schema-dist serial
  129): `OWReport.read_line(line, world = null)` and `OWReport.read_lines(text, world = null)`, the npm package's
  `readReportLine` and `readReportLines` (4.169.0) and the Python package's twins. `read_lines` splits a text at every
  carriage return and line feed, trims each piece of White_Space and drops the empty ones. `read_line` answers an
  `OWReport.Line`: `line`, `address` (the element it names, `ow://<type>/<id>` with the id in lowercase, or null),
  `reading`, `start` and `end` (the address as written, code points) and `words` (what a reader shows). The line's
  address is the last one `OWAddress.find_links` finds that names an element of this world; an address of another
  world, a slug, a world alone or a lens with no element stays prose. The address leaves the words only when it is
  canonical, has no moment and no lens, and stands apart, alone or in a matched pair, and a colon before it goes too;
  otherwise the whole line is shown, still naming its element. The page's lines fixture (101 cases and 16 texts) runs
  whole in `tests/test_report_lines.gd`, read from the vendored folder.
- The default layout method: `OWLayout.layout_by_kind(graph)` and `OWLayout.layout_around(graph, focus, steps = 1)`,
  a world's default picture and one element's, the npm package's `layoutByKind` and `layoutAround` (4.167.0) and the
  Python package's `layout_by_kind` and `layout_around` (0.127.0). By kind: each kind of element gets a point on a
  circle, links act as springs and neighbours push apart for a fixed number of seeded steps, and the answer is fitted
  into a frame of -1 to 1. Around: the focus at 0, 0, its neighbours on rings round it, and with `steps` 2 their
  neighbours fanned out beyond. Each takes an `OWGraph.Graph` or a `{nodes, edges}` Dictionary, puts it in one order
  first, and answers `{method, version: 1, points}` (points in the order the nodes were handed in, 64-bit floats, never
  a `Vector2`) or `{error}` naming what it cannot read. By kind gives the npm package's points to the last bit, around
  within 1e-12. The kinds' anchors are a table of bit patterns (`ow_layout_anchors.gd`, written by the new
  `codegen/generate_layout.py` from the shared fixture), never a decimal: Godot 4.7.2's JSON reads 56 of the fixture's
  506 anchors and 871 of its 6,464 wanted coordinates as a neighbouring double, so the same script writes the wants as
  bits too (`tests/data/by-kind.bits.json`, naming the fixture's sha256). The fixture (`tests/data/by-kind.json`, the
  npm package's bytes) runs whole in `tests/test_layout.gd`: 12 by-kind cases bit for bit, 7 around cases.
  `tools/twin_run.gd` answers the layout twin's two kinds as well, and takes a `from to` range of cases: on 1,500
  random graphs against npm, 159,081 by-kind points equal to the bit and 705 around runs within 1e-12.

- An address found in prose (the address page's "An address in prose", schema-dist serial 123):
  `OWAddress.read_link_at(text, index = 0)` answers a `Found` (`reading`, `end`): the address that starts exactly at
  `index` in a text and the index just past it, or null when the text there is not an address. The npm package's
  `readOwLinkAt` and the Python package's `read_ow_link_at`. Both forms, the prefix as written. Where the address ends
  is the grammar's, never the next space's: after the path it continues only with `@` and a moment and then `?lens=`
  and a lens; any other query key, a fragment and a full stop are prose. In the site's form the run after `/w/` is read
  whole: exactly an id's form is the id, any other legal slug the slug, else no address, and a run followed by a
  letter of any script, a combining mark or an underscore is cut inside a word and is no address. `index` and `end`
  count code points, as a Godot String does (npm counts UTF-16 units, Python code points). An index below 0 or past
  the end reads nothing. `parse_link` is unchanged. The address fixture's 61 prose cases, skipped by kind until now,
  run against it and pass. `OWUnicode.is_letter_or_mark(c)` reads general category L or M from a table `generate.py`
  now emits into `ow_unicode_data.gd` (`LETTER_OR_MARK`, 725 ranges of UnicodeData 15.1.0 as schema-dist vendors it,
  checked equal to Python's `unicodedata`).
- `OWAddress.read_link_at` answers null when the address would begin inside a word (schema-dist serial 127): after a
  letter of any script, a combining mark or an underscore (`elbow://object/<id>` and `_ow://…` are prose), the same
  set that cuts a run after it; a hyphen, a digit, white space, punctuation or the start of the text before the prefix
  does not glue. One index back is a whole code point here, so a letter above U+FFFF glues as any letter does. Two
  addresses written back to back read as two after an id that ends in a digit and as one after an id that ends in a
  hex letter. The address fixture's fifteen new prose cases run and pass.
- Every address in a text (the address page's find-all, schema-dist serial 128): `OWAddress.find_links(text)` answers
  an `Array[Found]`, each what `read_link_at` reads at a place where either prefix starts, in order. The npm package's
  `findOwLinks` and the Python package's `find_ow_links`. The search goes on from the end of each address found, so no
  two overlap and a prefix inside an address is no start, and two addresses written back to back are found as two
  where `read_link_at` ends the first. `Found` gains `start`, the index the address begins at (what `read_link_at`
  was given). Indexes count code points, as a Godot String does. The address fixture's two `prose-all` cases run and
  pass.
- `OWTools` repinned at the tools list's `aa00969` (tools.json sha256 `2140d2b9…`): the OnlyWorlds mapper is listed,
  a world's maps and layouts in the browser, read only. Its `element_types` is null, so its element door is offered
  on every type's menu; it skips map space (a Map, Pin or Marker as served), needs an account and opens a public
  world with none. Seven rows (from six); no other row's reading changed.
- `OWTools` repinned at the tools list's `53a05e4` (tools.json sha256 `198f62a2…`), the list the TypeScript SDK
  4.160.0 bakes: Windrose is listed, a map of one world in the browser that only reads, with no `open`, so the Open
  with menu offers it nowhere. Six rows (from five); no other row's reading changed.
- `OWTools` repinned at the tools list's `0a7539c` (tools.json sha256 `f1fac743…`), the list the TypeScript SDK
  4.159.0 and the Python package 0.120.0 bake: Subs is listed, a game that opens a Character (`needs` account, no
  world link).
- Report threads (the report profile's rule 9, schema-dist serial 120): `OWReport.threads_of(narratives)` answers a
  `Threads` (`to_dict()` is the fixture's shape): `parents`, each report's parent as `none`, `report`, `board`,
  `missing`, `other` or `self`; `groups`, one `{parent, kind, reports}` per report or board entry some report names,
  the reports in `created_at` order as `OWMessage` orders messages (through `OWLens.time_key`; equal times keep the
  order given, an unreadable time last); `lints`, `chain` and `self`. Only reports are grouped; a parent is read as
  written (absent, null, no String or White_Space only is none; content is never trimmed); a report that names itself
  names no parent and still heads its thread; nothing is walked further up. Of two elements with one id the first is
  read and the later one ignored. `OWReport.is_report` and `is_board_entry` are the room profile's pairs with the mark,
  read by `OWLens`'s room reader. Every case of `profiles/report.fixture.json` (20), with tests of its own for a time
  with no offset, one id given twice, a parent that is no String or an object, and a parent with padding. Parity with
  the TypeScript SDK 4.159.0 (`reportThreadsOf`) and the Python package 0.120.0 (`report_threads_of`).
- How an element is shown by its kind: `OWViews.view_of(element)` reads the distribution's `views.json` (version 3,
  serial 115; presentation, not the standard) and answers a `View`: `row`, the matching row (the table's own,
  read-only) or null when the element draws as its type; `sentence`, the first field the row names whose value is a
  String with something left after trimming White_Space, cut at its first U+000A or U+000D and trimmed again, else
  null; `banners`, the marks at its page's head in the file's order (`known_of` and `hidden` only when true, the two
  review marks only as an object with at least one key, `x_served_trimmed` only when its list holds a String with
  something after trimming), then the row's own marks by presence; `order`, the fields its page draws (lead, then the
  type's section fields in the schema's order, then fold, each once, only a field that holds something; a field in
  both lead and fold is drawn in the lead). `to_dict()` is the fixture's shape. A row's kind is a type, a type with a
  supertype, or a profile's pair, which matches only with that profile's mark by `OWLens`'s room and charter readers;
  types and supertypes are trimmed and folded as the room profile folds them; the most specific row wins, and on a
  tie the first. A generic link, a Pin's `element`, is one field of the order at its place, holding something only
  when both its keys (`element_type`, `element_id`) are Strings with something left after trimming.
  `codegen/generate.py` bakes the table into the generated `ow_views_table.gd` (`OWViews.ROWS`, `BANNERS`, `LAYOUTS`,
  `SECTION_FIELDS`, `GENERIC_LINKS`, `VERSION`, `SHA256`) and refuses a file of another version,
  a column the reader does not read, a pair its profile's reader does not match, two rows of one kind, a field its type
  lacks, an undefined layout, or a cite whose quote is not at its line (`codegen/test_generate_views.py`). Every one of
  the fixture's 46 cases, two of them against tables of the fixture's own, and its 10 cites; the TypeScript SDK's and
  the Unity SDK's vectors beside them. Parity with the TypeScript SDK 4.152.0's `viewOf` and the Unity SDK's
  `OWViews.ViewOf` for version 2; version 3's generic link built to the file's words and its fixture.
- The map space profile's layout reading (rules 8 to 10, serial 110): `OWMapSpace.layout_of(map, maps, pins)` answers
  a `MapLayout` whose `to_dict()` is `{layout, ground, hand}`. `layout` is the Map's `x_layout.method` when
  `x_layout` is a Dictionary whose `method` is a non-empty String (`"hand"` a board; a method no page names answers
  itself), else null. `ground`, only on a layout map, is the id in `x_layout.settings.ground.map` when it names a Map
  in `maps` other than this one, else null; its size is not returned. `hand` is the ids, by code point, of this Map's
  Pins a new lay-out keeps: every Pin on a board, the Pins whose `x_hand` is the bool `true` on any other layout map
  (`1`, `1.0` and `"true"` are not), none on a plain Map. `pins` may hold every Pin the caller has: the reader keeps
  those whose `map` names this Map, reads rows as `map_space` does (a row without a non-empty String id is no element,
  a Map row without one no layout map; the last row served for an id) and counts a Pin whose element it cannot see.
  A caller's mistake (a `map` that is not a Dictionary, `maps` or `pins` not an Array) is named in `error` and reads
  nothing. Every one of the fixture's 21 `layout_cases`, whole answers in key order, and the TypeScript SDK 4.142.0's
  and the Python package 0.110.0's vectors beyond the fixture. `map_space` is unchanged.
- The calendar's labels, durations and typed dates: the last of the TypeScript SDK's calendar functions, on
  `OWCalendar`. `format_year_label(calendar, step)` is the compact axis label (the era's year and abbrev, or its
  name; a falsy word, `""` or 0, prints the year alone) and `format_mid_label` the dense one (day, month and year, no
  era word; an intercalary day's name and year; with no months the year label). `format_duration(calendar, steps)`
  speaks a span: years from the base year length (one decimal under 10, whole from 10, half up as JavaScript's
  `Math.round`), else the step word (`step_name`, else the grain, trimmed as JavaScript trims; `""` reads `step`),
  to two decimals, a fraction of a step included. `approx_year_length` and `month_start_steps(calendar, year)`
  (`{month, name, step}` each, by arithmetic). `parse_date(calendar, text, {"now": step})` reads a typed date to
  `{"step"}` or `{"error"}` in the TypeScript SDK's words, and `is_parse_error` tells them apart: a bare number is
  the raw step; era, intercalary and month words match without regard to case (U+0130 lowered as JavaScript does),
  the longest first by UTF-16 length; a missing year reads in the now's year and is an error with no now; the default
  era is the one holding the now, else the latest-started open era, a tie to the first listed. An unknown option, a
  `now` that is not a whole number or options that are not a Dictionary answer `{"error", "refused"}` and push the
  error. `abs_year_for_era_year` is its inverse of an era's year. `validate_config(value)` is the builder's
  check, `validateCalendarConfig`'s messages in its order on any JSON value, read as JavaScript reads it (an absent
  key prints `undefined`, a string's `length` is read, mixed values compare as `<` does, eras ordered by V8's sort);
  where the TypeScript SDK throws (eras or intercalary days that are an object, a number or true; a null value or
  entry) it answers `eras must be a list`, `intercalary must be a list`, or reads the null as an object with no keys.
  `resolve_calendar(elements, id, {"fallback_to_only": true})` is `resolveCalendar`: the id left out
  (`OWCalendar.NOT_CHOSEN`, the default) falls back to a world's only calendar, null stays none, ids compare as
  `===`, an unknown option is refused (pushed, null). Where Godot answers differently: a number past a 64-bit int is
  unrecognized (JavaScript reads a rounded double) and one past 2^53 is exact; an era abbrev or `step_name` that is
  not a string is passed over (the TypeScript SDK throws); a final capital sigma lowers to σ, not ς. Held to
  parity vectors generated from the TypeScript SDK 4.133.2's built code (`codegen/generate_calendar_parity.mjs`,
  `tests/data/calendar_parity.json`, `--check` to see they still hold): the fixture's 34 calendars and 16 written for
  the traps, about 15,000 parses, 148 validations and 784 resolutions.
- `OWTools` repinned at the tools list's `9452529` (tools.json sha256 `8905defb…`), the list the TypeScript SDK
  4.133.1 bakes: Atlas's row carries `opens_public: true` (its `needs` stays `account`), so a world's public page
  offers Atlas live.
- A tools-list row can say it opens a public world with no account. `OWOpeners.openers_for` reads the row's
  `open.opens_public`: on a world's public page a row with `needs: account` and `opens_public: true` is live instead
  of "Needs an account"; anywhere else it reads as its `needs` says. Absent reads as false. A value that is not true or
  false, or true beside a `needs` other than `account`, is refused by name, as a row that is not one. The same rule as
  the TypeScript SDK 4.133.0; the shared openers fixture at 110 cases.
- A tool that opens one kind of element is offered only on that kind. `OWOpeners.openers_for` reads the tools
  list's `open.element_types`, the element types a tool's element door opens (type words such as `character`), or
  null (or the key absent, as in a list older than it) for every type. On an element's menu a row whose
  `element_types` does not hold the address's type word is not there, whether or not the row has a world door: the
  tool opens other kinds, so its world is not offered from this element either. The type is read from the address,
  so no element body is needed; a world's menu reads no element types. Refused by name, as a row that is not one: a
  word outside the 22 (in another case included), an empty list, a repeat, and `element_types` on a row with no
  element door. Parity with the TypeScript SDK 4.132.0 and the Python package 0.106.0; the shared openers fixture
  re-vendored at 100 cases (from 92), the same bytes as theirs, every case by name green.
- `OWMapSpace.map_space(elements)`: the map space profile's reader (schema-dist `profiles/map-space.md`, serial 105),
  how a world's Maps, Zones, Markers and Pins, as the reader is served them, are read as geometry. The answer,
  `OWMapSpace.MapSpace`, always holds its four parts (`to_dict()` in the profile's order): `maps` (each Map's
  `{id, width, height, depth, z_max, scale, location, parent_map}`, a missing or non-whole `width` or `height`
  measured from the Map's own outline and Pin points with `extent: "points"`, `scale` the Map's
  `x_metres_per_pixel` when a positive number), `zones` (one `{zone, map, shape, points}` per Zone and Map, the
  Markers by `order`, a Marker without a whole order after every ordered one, then by id; `shape` `polygon` or
  `line`, anything else `polygon`), `pins` (`{pin, map, element_type, element_id, x, y, z}`, the element both keys or
  neither) and `out` (what was left out, counted `no_point`, `no_markers`, `dangling`, `no_map`; a Marker both
  dangling and without a point is dangling). `z` is an elevation, 0 when absent or not whole, kept past `depth`. A
  whole number is read by value (`2.0` is 2), a boolean is no number; a row without a non-empty String id is no
  element. Ids compare by code point. Parity with the TypeScript SDK 4.129.1's `mapSpace` and the Python package
  0.104.1's `map_space`; the profile's 34 cases pass by name (serial 106's readings below, under Changed).
- `OWGraph.world_graph` takes `reading_aids` (the lens profile's fifth graph flag, schema-dist serial 104), a boolean,
  false by default: the reading aids (the charter, its guide and its domains, by the pair and the mark
  `x_charter_of`) come back into an unlensed graph, each node marked `reading_aid`. Any signed reader may ask it; a
  public reader is refused by name, last in the refusal order (`hidden`, `proposed`, `rooms`, `map_space`,
  `reading_aids`). A flag never widens a lens. A reading aid a lens keeps now carries the `reading_aid` mark too, as
  a room element a lens keeps carries `room`; marks come in the order `room`, `hidden`, `proposed`, `reading_aid`.
  Parity with the TypeScript SDK's `readingAids` and the Python package's `reading_aids`; the fixture's five new
  graph cases pass by name.
- `OWLanding.landing_of(graph, options)`: the landing profile's reader (schema-dist `profiles/landing.md`, serial
  103), a world's first picture at a door, read from the graph `OWGraph.world_graph` answers (a `Graph`, or its
  `to_dict()` shape), so it sees only what that reader sees. The answer, `OWLanding.Landing`, always holds its five
  parts (`to_dict()` in the profile's order): `mode` (`gaps` under `size` nodes, `graph` at it and above), `size`,
  `clusters` (the most-linked Characters as heads, never a known-of node, each with the nodes within `hops` steps that
  are nearest to it, a tie to the higher-ranked head, as `{id, hops, degree}`), `unclustered` (the rest, by degree)
  and `gaps` (orphans, near-orphans, a Character whose `location` reaches no Location, a Location no Character's
  `location` names). Degree is `OWGraph.degree_of`'s. Options `heads` (5), `hops` (1) and `size` (24) are whole
  numbers of 1 or more, null their default; an unknown key or any other value is refused by name, nothing read. A
  whole number too large for a 64-bit int (`1e30`) reads as the largest, since a count past the nodes means all.
  Counts are ints, ids compare by code point. Parity with the TypeScript SDK's `landingOf` and the Python package's
  `landing_of`; the profile's 30 cases pass by name.
- `OWOpeners.openers_for(tools, kind, address, surface, {"element": body})`: no row for a tool that cannot open the
  element. The tools list's `open.element_skips` says what a tool's element door does not open, in the lens profile's
  graph section's words (`OWOpeners.ELEMENT_MARKS`: `room`, `hidden`, `proposed`, `map_space`, a Map, Pin or Marker,
  a Zone being content, and `reading_aid`). Given the element as served, a row whose door skips a mark it carries is
  left out, each mark read by the reader `OWGraph.world_graph` uses (`OWLens._is_room_element`, `OWLens.is_hidden`,
  new and now the lens view's own reader, `OWLens.is_proposed`, the type folded among `OWGraph.MAP_SPACE`,
  `OWLens.is_charter_element`; `OWOpeners.marks_of`); a test holds the menu and the graph equal on every element of
  the lens fixture's worlds. Without the element every row is there, as before. Refused by name: an unknown options
  key, an element for a world's menu or naming another id than the address, a skip word outside the list's, and skips
  on a row with no element door. Parity with the TypeScript SDK 4.126.0 and the Python package 0.101.0, their test
  vector ported: the shared openers fixture at 90 cases, the same bytes. `OWTools` repinned at the tools list's
  `6da4d55` (Little Lens skips room, hidden, proposed and map space; Atlas and Lantern none); `generate_tools.py`
  bakes a list of words.

- `OWRecord`: the record profile's reader (schema-dist `profiles/record.md`, serial 102), parity with the TypeScript
  SDK 4.124.0 and the Python package 0.100.0. `record_mark_of(element)` reads an Event's `x_record` mark
  (`{tool, played_at, version, seed, outcome, seats}`, unset members null, or null for any other shape and on any
  element but an Event); `records_of(character_id, elements)` reads a Character's records, newest first by
  `played_at` as an instant to the millisecond, a tie by the Event's id in code point order, each with the stories
  that name the Character as `protagonist`, `narrator` or `both`. Who took part is the Event's `characters` alone;
  a run or a story still proposed is not read. `played_at` is checked by its parts (ASCII digits, the calendar's
  month lengths and Gregorian leap years, hour, minute and second), never by a date parser. `OWRecord.MARK` is the
  field's name. Every case of the profile's fixture (32), held by its sha256.
- `OWClient`'s element writes: `create` (`POST /{type}/`), `upsert` (`PUT`), `patch` (`PATCH`, with `if_match`),
  `delete` (with `if_match`), `edit_links` (`POST /{type}/{id}/links/{field}` with `{add, remove}`, keel's merge of
  one link array) and `bulk` (`POST /bulk/`, `atomic`, a typed
  `OWClient.BulkResult` whose slots carry their own status, error and proposal, and `was_replay` from keel's replay
  header). The body is cleaned as the Unity SDK cleans it (the read-only keys left out, a null string field sent as
  `""`, extension keys untouched) and written compact with JavaScript's number form. Every write sends the PIN and
  `X-OW-Client` (the new `client` config key, `godot-sdk` by default), and `X-OW-Agent` on a client the new `agent`
  config key declares an AI agent. A 202 is an `OWApiError` of kind `api` and status 202, its row in `proposal`; new
  helpers `is_proposed`, `is_precondition_failed` with `current()` (the element as it is now on a 412),
  `is_id_conflict`, `is_idempotency_conflict`, `is_known_of_not_writable`. The wire checks cover the writes: every
  body key one keel declares on that operation (a bulk item's element as its type's create declares it).
- `OWId`: element ids as the standard mints them, a UUIDv7 (`new_id`), and under an `Idempotency-Key` the UUIDv5 of
  the key and the position in the shared keyed namespace (`keyed`), the id the Unity, TypeScript and Python clients
  derive, so a keyed retry sends the same body and keel replays it.
- `OWClient`, the first API client: an onlyworlds.com world read over keel's v2 API into the SDK's own element
  models. The read calls: `health`, `get_world`, `me` (its `reading_aids` read by `OWCharter.served`), `members`,
  `list` (with its typed options and single-link filters), `list_all` (the cursor walk, by `has_more`),
  `get_element`, `changes` and `changes_head` (the tip, conditional on its ETag, a 304 handing back the last tip).
  The credential rules are the Unity SDK's `OWClient`: which header carries which credential, the PIN only on
  `GET /me` among the reads (and on every request of a legacy key), `world=` for an account token or no key, and
  what such a client may not send refused before sending. Every call answers an `OWClient.Reply` through `await`.
- `OWApiError`: keel's error envelope typed (status, code, message, param, doc URL, `Retry-After`), and the client's
  own word when no answer came, a call was refused before sending, or a 2xx was not the answer.
- `OWTransport`, the seam the client sends through, and `OWHttpTransport`, its default on Godot's `HTTPClient`
  (polled between frames, or blocking): no scene tree needed, unlike `HTTPRequest`.
- The wire checks: every request the read calls make is held to keel's OpenAPI document (`tests/data/keel-wire.json`,
  vendored from the Unity SDK), every key the models read to what keel serves. The vendored document follows keel's
  (at `a42c3fa5ed09`: the Pin list takes `element`, the Pins that place that element of any type, `""` for the Pins
  placing nothing; a read-only sign-in's token answers carry `scope`; the AI lens answer carries `charged`; the member
  rows carry `follows_sponsor` and `may_change_character_note`, and two 422 codes, `seat_above_sponsor` and
  `seat_follows_sponsor`, are listed; the agent seat rows carry `may_change_character`, its note and `follows_sponsor`; the front door on `GET /me`, `POST /join` and two `PUT /me/...` answers serves
  `front_door.charter_element` and `front_door.charter_skill_elements`; a member's PATCH body and answer carry
  `may_change_character`; the draught's answer carries `work[].by_role`; the request body of `POST /account/worlds/{world_id}/messages` takes
  `constructs`, `objects` and `relations` beside `characters`; `POST /bulk` takes `create_only`, and every proposal
  answer declares `house`; both invite link bodies take `note`, and `POST /join/preview` answers it and its `glimpse`);
  `list` already sends any field-named filter as given, so `{"filter": {"element": id}}` needs no change here, and no
  path, method, parameter or request key moved: the document's words, not the client's, are what moved.

- `OWCharter.served(answer)`: the front door's packet as the server serves it, `reading_aids` in a `GET /me` answer
  or an agent's join answer, read as served for that key and never recomputed: the Charter, the Guide and the Domains
  as served, then the world's strand (serial 100) as `strand`, an `OWStrand.Strand` read by `OWStrand.served` (each
  slot `{id, name}` or null, `same` as served). Six null slots read as an empty strand, the world having none or its
  story being out of the key's view; a packet with no `strand` (a server from before serial 100) reads `strand`
  null; an answer with no packet (a player's join answer) reads null. `to_dict` writes the packet in the charter
  profile's order, the strand fourth, and only when it was served. `charter_of` still reads the three aids alone.
- `OWStrand.strand_of(world, reader)`: the strand profile's reader (schema-dist `profiles/strand.md`, serial 98), a
  world's strand as one reader sees it through the lens reader's own view (`OWLens.View`): the story the World's
  `x_strand` names, one of its events, that event's place, the story's `protagonist`, where the hero is now, and
  whether then and now are one place by id (`{narrative, event, location, character, now, same}`, each slot
  `{id, name}` or null). A slot holds only its own kind, no slot is filled from another, a list's order is never read,
  and a story the reader knows only as a stub fills its own slot alone. Only the story's id is required (serial 99):
  the event and the place null or absent read as unset, a place with no event is an empty place, and any other value
  there (an empty string, a number, a Dictionary) is no mark, as is a story that is not a String. A multi-link that is
  not a list lists nothing; a nameless slot reads an empty string; the public rung reads only a world open to anyone.
  Every case of the profile's fixture, held by its sha256.
- `OWNames.type_word(world, type, supertype, many)`: a world's own word for a type, the names profile's `x_names` on
  the World (schema-dist `profiles/names.md`), a port of the npm SDK's `typeWord` and the Python package's
  `type_word`. The supertype's entry first, its key trimmed and folded as the room profile reads, then the type's,
  else null for the standard's name; a value that is not a names map is null everywhere. Godot's JSON reads
  `version` 1 as 1.0, which is the number 1; `true` and `"1"` are not. Tested by the profile's fixture (23 cases,
  held by its sha256).
- `OWOpeners.openers_for(tools, kind, address, surface)`: the rows of an "Open with" menu for a world (`"world"`) or
  one of its elements (`"element"`), a port of the npm SDK's `openersFor` and the Python package's `openers_for`. The
  site's page comes first, then each listed tool with a link for that kind, in the list's order, each a Dictionary
  `{id, name, href, state}` (the row's word in sentence case, or null). The address is a Dictionary of the parts or an
  `OWAddress.Reading`; the surface a Dictionary (`audience` required, `signed_in`, `browser`, `phone`, `online`,
  `tool`). The answer is an `OWOpeners.Result`: `rows` when `ok`; else `reason`, the address profile's refusal, or
  `reason` "" and a `message` naming the key. The whole address is checked by the writer, so a malformed form, lens
  or moment refuses (`bad_form`, `bad_lens`, `bad_moment`), as the npm SDK 4.110.0 and the Python package 0.91.0 do.
  Tested by the packages' shared fixture (54 cases, held by its sha256).
- `online` on the `openers_for` surface (default true; anything but a bool is a mistake naming it), as the npm SDK
  4.118.0 and the Python package 0.96.0 take it. With `online` false, every row whose href is a web address (`http:`
  or `https:`, in any case, read from the row's own filled href) says `OWOpeners.NEEDS_A_CONNECTION`, "Needs a
  connection", the site's own row included. The words in order, the first that holds: "You are here", then "Needs a
  connection", then the account, browser and phone words, then "Opens the world". A row whose link opens an app on
  the device keeps its own word, and every row keeps its href. The shared fixture moves from 45 to 54 cases (sha256
  `5a9ebbc8…`, the same bytes as both packages').
- `OWTools.ALL`: the OnlyWorlds tools list (github.com/OnlyWorlds/tools, `tools.json` format 1) baked in at commit
  `86208c8`, the keys `openers_for` reads. The list is vendored at `codegen/tools/tools.json` and pinned in
  `codegen/tools-pin.json`; `codegen/generate_tools.py` writes `addons/onlyworlds/ow_tools.gd` and `--check` fails
  when the two disagree. A tool listed after a release is offered from the next one.

### Fixed

- A number no double can hold (4,301 digits, `1e400`, `-1e400`) is no longer read as an infinity and written back as
  `null`. Godot's JSON parser turns such a number into `inf` (printing at most `Exponent too high`), and the folder
  format's writer has no form for an infinity, so an edited element holding one lost the value without a word. Now a
  file holding one is refused where it is read, with the word the TypeScript and Python packages use,
  `number_out_of_range` (`OWJson.holds_out_of_range`, `OWJson.NUMBER_OUT_OF_RANGE`): an element file in a folder or an
  `.owworld` is skipped into `OWWorld.errors` by its path and kept as its bytes in `other_files`, so every write and
  pack carries it whole and the other elements load; a `world.json` holding one is no world (`errors` in the folder
  reader, `not_a_world` from `OWWorldArchive.read`, a refusal from `pack_folder`, which before rewrote it with `null`
  when stripping an `api` block); an API answer holding one, the client's and a join's, is `OWApiError.ANSWER` with
  the word in its message. The line is the double's: a 308-digit integer still reads, as the nearest double.
  `tests/test_number_out_of_range.gd`.
- A file that is not UTF-8 is never rewritten with a replacement character over its bytes. The reader decodes such a
  file leniently (U+FFFD where a byte could not be read), and an edited element was written in the folder format's
  form with U+FFFD in place of the person's byte. Now `OWWorld.write_refusal` names an edited element, or an edited
  `world.json`, whose file is not UTF-8, so `write_folder` and `pack` refuse before anything is written (a refused
  batch writes nothing); unedited, such a file is written as its bytes at every door, as before. `pack_folder` refuses
  a `world.json` that is not UTF-8 when it would rewrite it to strip an `api` block (`keep_api` packs it as its bytes).
  `tests/test_lenient_save.gd`.
- A new element is never written over a file the world holds. Its name was always
  `elements/<type>/<name>--<id tail>.json`, so it could land on a file the reader could not read (cut short, not an
  object, a number too large), on a read element's own file, or on another new element's name, and the write replaced
  that file. Now a new element whose short name is held takes its full id in place of the tail (the folder format's
  writer collision rule, §3.2), new elements id-ascending by code point so the lower id keeps the short form; paths
  compare case-blind. An element whose two names are both held is a refusal from `write_refusal`, naming both. A world
  made in memory and written into a folder it never read still cannot see that folder's files. A file holding one JSON
  value and then anything but whitespace (`{"id": "c-9"} {"hidden": true}`) was already unread at every door, Godot's
  parser asking for the end of the text; `tests/test_one_value.gd` holds that. `tests/test_unread_name.gd`.
- A new element's file name is the folder format's (§3.2, the RECOMMENDED profile), the name the TypeScript and Python
  packages give the same element. The slug had no compatibility decomposition, no length cap and a placeholder for a
  name with nothing to keep: "Brother Tomás" was `brother-tom-s--<tail>.json`, "ﬁre" `re--…`, "Ⅻ Legion"
  `legion--…`, a 43-letter name was written whole, and a name in another script only, of punctuation or empty was
  `element--<tail>.json`. Now the slug is `OWUnicode.file_slug(name)`: the name's NFKD with U+0300 to U+036F dropped,
  lowercase ASCII letters and digits, every other run one hyphen and none at either end, cut to 40 with a hyphen the
  cut leaves stripped (`brother-tomas`, `fire`, `xii-legion`); a name with no slug is `<full id>.json`; and the tail is
  the id's last eight characters, or the last eight of the id without its hyphens when those would hold `--` or start
  with `-` (an id made by hand; a uuid never does). The decomposition is a table `codegen/generate.py` builds from the
  vendored UnicodeData 15.1 and checks against Python's `unicodedata` (`ow_unicode_data.gd`'s `SLUG`, 1,900 code
  points). Run over every code point between `a` and `b`, the slug is the Python package's on all 1,112,064 and the
  TypeScript package's on all but 37, characters Unicode added after 15.1 (that run was on Node 22, whose Unicode is
  17). The collision rule above works on the new name. An element the world read keeps the file it was read from,
  whatever this rule would give it now. `tests/test_element_file_name.gd`.
- The Moppetopia demo never draws a layout map as its root Map: among the Maps with no `parent_map` it skips any whose
  `x_layout` is a Dictionary with a non-empty String `method` (the map space profile's rule 8, read through
  `OWMapSpace.layout_of`), so a layout map with the world's image or a name that sorts first is no longer drawn as the
  ground. The choice is `root_map_of(world)`, a static function `tests/test_demo_root_map.gd` holds.
- `OWLens.whole` (every profile reader's whole number) reads a float as whole only within 2^53 - 1, the range a double
  holds exactly, as the TypeScript SDK's `Number.isSafeInteger`: Godot's JSON reads every number as a float, so past
  2^53 a parse may have rounded it (`-9223372036854775809` arrived as exactly -2^63 and read as whole). An int is whole
  at any 64-bit value. Outside every fixture's range, which stays within 2^53. The TypeScript SDK 4.129.2's map space
  vector, read from JSON text, holds it in `OWMapSpace.map_space`: 2^53 - 1 is whole, -9223372036854775809 and
  2^53 + 1 (rounded by the parse) and 2^53 are not.
- The Open with menu's own site row says "You are here" when the surface's `tool` is `onlyworlds` (the site itself),
  where before it said "Needs a connection" offline or nothing. Parity with the TypeScript SDK 4.123.0, the shared
  openers fixture re-vendored at 57 cases.
- Parity with the TypeScript SDK 4.122.1: every value a call puts in a request path is sent as one escaped segment, the element type and the link field included (`list`, `get_element`, `create`, `upsert`, `patch`, `delete`, `edit_links`). The id and the link field were escaped already; the type went in as given, so a type carrying a slash asked a different route. On a real type name nothing changes on the wire. A test reads the client's source and fails on any request path built from an unescaped value or in a way it cannot read.

### Changed

- The map demo is `demo/world_map.tscn` (was `demo/moppetopia_map.tscn`) and opens the example world vendored with the
  schema when no world is given (`-- --world=<folder | file.owworld>`, or the folder `OW_WORLD` names), so a fresh
  clone's Play shows a map. The tests read their two optional real worlds only from `OW_SIKELIA` and
  `OW_MOPPETOPIA`, and `tools/check_writer.py` takes its checker from `--run-py` or `OW_RUN_PY`, with no default
  folder.
- `OWClient.me()`'s comment, and the README's Credentials bullet, say that onlyworlds.com never reads a PIN
  beside a key that cannot write (a read key, a player's), so the call tests a PIN only for a key that can write.
  Parity with the TypeScript SDK 4.185.0's comment; no behaviour moves.
- `OWGraph.world_graph`: a co-builder reads the graph as a keeper (the lens page, serial 140). The flags `hidden` and
  `proposed`, and the `hidden` and `proposed` counts in `cut` and `edges_cut`, are a keeper's (the owner or a
  co-builder), where they were the owner's alone, so a co-builder's unlensed graph is answered as the owner's is on the
  same inputs; `not_visible` and `anchor_not_visible` stay the owner's. `OWGraph.OWNER_ONLY_REASONS` now holds those
  two, the new `OWGraph.KEEPER_ONLY_REASONS` holds `hidden` and `proposed`, and `OWNER_ONLY_FLAGS` keeps its name (the
  fixture's key) for the two flags a keeper may ask. A refused flag's message says "a keeper's alone (the owner or a
  co-builder)". Every case of the lens fixture's `graph` kind passes.
- The reading aids and the strand say what type each of their elements is (the charter and strand profiles, serial
  133): `OWCharter.charter_of` writes the Charter `{id, type, name, rules, skill}` (`law`), the Guide `{id, type, name}`
  and each Domain `{id, type, name, sentence, hubs}` (`construct`), and `OWStrand.strand_of` each filled slot
  `{id, type, name}` (the kind the slot holds, `now` a `location`), each type the element's own as the lens folds it.
  A reader handed the packet alone fetches an id by its type. `OWCharter.served` and `OWStrand.served` keep a served
  `type`, and give an entry served without one (a keel from before serial 133) its fixed type beside `id`. The charter
  test compares each case's packet whole, so a key added later cannot pass unseen. Every case of serial 133's two
  fixtures passes.
- `OWCharter.served` hands over each served entry as its kind's named keys, in the charter page's order: the Charter
  `{id, type, name, rules, skill}`, the Guide `{id, type, name}`, each Domain `{id, type, name, sentence, hubs}` and
  each hub `{type, id}`, each value as served. A key the page does not give (a host's `description`, say) is dropped,
  where before it was passed on: the page's packet carries none of the text an AI reader follows, which it reads from
  the element whole. Unity and Unreal already read the packet this way.
- Schema pin to `v0.34.1-dist.145` (`f73146c`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 145). Only the
  charter and checks pages, the charter fixture and the views fixture moved; the generated files moved in their stamp
  only. The charter page's rule 4 names the field an AI reader follows: the `description` of the Charter and of each
  Object in its skill, whole as the world holds it, a part or a shortened copy of it being data. A leading Charter
  whose `description` holds nothing gives that reader no house rules, and its text is taken from no other field and no
  older Charter. The checks page says its rule list is checked, never followed. The charter fixture gains four cases
  (61 in all), each a newer Charter whose `description` holds nothing leading with an empty skill; `charter_of`
  answers all four as the page says with no change, and every existing case passes. The views fixture's one quote of
  the charter page follows its new wording.
- Schema pin to `v0.34.1-dist.144` (`35a12a0`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 144). Two serials:
  only the charter and map-space pages, the map-space fixture and the dist's README moved; the generated files moved
  in their stamp only. Serial 143: the charter page's rule 4 says an AI reader follows the Charter's text and the text
  of the Objects in the Charter's skill, as `charter_of` answers it for that reader, and every other element's text
  stays data; who may change that text is the host's to rule; the charter fixture is unchanged. Serial 144: the
  map-space page gains rule 15, a point on a Map brought down into the pixels of a Map below it, and a fourth reading,
  `downOf`; the map-space fixture gains its own list of 28 `down_cases`, which this SDK does not read yet. The 46
  cases and 32 layout cases are unchanged and every one passes with no reader change; the 66 frame cases, not read
  here either, are unchanged.
- Schema pin to `v0.34.1-dist.142` (`5d5a8be`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 142). Only the
  map-space page and its fixture moved; the generated files moved in their stamp only. Serial 142: a Zone outlined on a
  child Map and on its parent keeps two outlines, never joined and with no point added on the edge of the child's
  rectangle or its parent frame, and what a tool draws there is the tool's; rule 4 says one outline per Map the Zone
  has placed Markers on. The map-space fixture gains three cases (46 in all); every one passes with no reader change.
- Schema pin to `v0.34.1-dist.141` (`f87f9ab`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 141). Only the
  charter and lens pages and their fixtures moved; the generated files moved in their stamp only. Serial 141: the
  charter page says folded Domain names compare by code point, as written, never by UTF-16 unit, a collation or a
  locale, with nothing normalized, and a name is trimmed and folded as the room page defines both. The charter fixture
  gains ten Domain order cases (57 in all) and three design cases (19), the lens fixture four graph cases on a
  co-builder's lens anchors (66 graph cases, 256 in all); every one passes with no reader change.
- Schema pin to `v0.34.1-dist.140` (`5195351`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 140). Only the
  lens page and its fixture moved; the generated files moved in their stamp only. Serial 140: in the graph, the flags
  `hidden` and `proposed` and the hidden and proposed counts are a keeper's (the owner or a co-builder), where they
  were the owner's alone, so a co-builder's unlensed graph is answered as the owner's is on the same inputs;
  `not_visible` and `anchor_not_visible` stay the owner's. The lens fixture gains six graph cases (252 in all); no
  answer on an existing case moved.
- Schema pin to `v0.34.1-dist.139` (`fc46657`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 139). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only, and the layout anchor
  table and its bits file in the fixture sha256 they name (no anchor moved). Serial 137: a third default layout,
  `by-links-3d`, with its own fixture, which this SDK does not lay out yet; a member of a layout map's `placed` that is
  no non-empty string names no element (two `unplaced` cases, not read here); map-space reads a whole-number width,
  height or depth as written (four new `cases`, three new `layout_cases`, each passing with no change to a reader).
  Serial 138: the hidden mark keeps an element from every reader but a keeper (the owner or a co-builder) and the one
  who made it; the lens fixture gains four cases, the report fixture three talk cases and the charter fixture three
  design cases. Serial 139: where a child Map lies on its parent, `x_parent_frame`, with the map-space fixture's
  `frame_cases`, which this SDK does not read yet. No answer on an existing case moved.
- Schema pin to `v0.34.1-dist.136` (`56f5c02`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 136). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. Serial 135: the room page
  names a talk on an Object or a Construct (a line in the room that names one in its `objects` or `constructs`), the
  report page shows a report with the talk on each Object or Construct it links, and the charter page gives an Object
  or a Construct a design state, `in design` or `locked`, in a world where `charter_of` finds a Charter for the
  reader; a Charter the hidden mark keeps from a reader is not that reader's. The room fixture gains `talk_cases`
  (13), the report fixture `talk_cases` (6) and the charter fixture `design_cases` (13); no existing case or answer
  moved, and every existing case passes with no change to a reader. Serial 136: the packet page's fourth work-item
  state, `standing`, its optional `x_packet_from` (who asked) and its first fixture, `packet.fixture.json`; this SDK
  reads no work item's state, so nothing here moves with it.
- Schema pin to `v0.34.1-dist.134` (`700f04b`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 134). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. The strand page says no
  reader trims a member: one of white space alone is a string that names no element, so its slot is empty, and the
  empty string in any of the three members, `narrative` too, is no mark. The strand fixture holds 42 cases on 39
  worlds (thirteen more); `tests/test_strand.gd` reads it from the vendored folder, checked against the manifest, and
  every case passes with no change to `OWStrand`. The checks page's specimen is one world's own house rules, a
  specimen of the form and not a set to adopt (no rule or case moved), and the lens page says a lens is read for its
  reader, never for the Character whose draught it is read beside.
- Schema pin to `v0.34.1-dist.133` (`6c28fc1`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 133). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. The charter and strand
  pages say what type each element of their packets is, a hub is an element of the kind its link field links to (an id
  of another kind, or of no element, names no hub), and every type compared to a kind is trimmed and folded as the
  room profile defines it. The charter fixture holds 47 cases (six more), the strand fixture 29 on 26 worlds (two
  more). `tests/test_charter.gd` and `tests/test_strand.gd` read them from the vendored folder, each checked against
  the manifest; every case passes.
- Schema pin to `v0.34.1-dist.132` (`c2a4652`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 132). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. The distribution now
  carries the default layouts page, `profiles/layout.md`, and its fixture, `layout.fixture.json`: the `by-kind` and
  `around` methods `OWLayout` implements, written out step by step, with 17 `by-kind` cases and 10 `around` (five and
  three more than before), and `unplaced`, the reading of which elements a saved layout map does not place (15 cases;
  not implemented here). `tests/test_layout.gd` now reads the distribution's fixture from the vendored folder in place
  of the npm SDK's `by-kind.json`, and its wants from `tests/data/layout.bits.json`, which `codegen/generate_layout.py`
  makes from it; every case passes and no method changes. The map-space page's rule 8 names the layouts page as the
  page of the method words, reads a method word whole, and says reading or drawing a layout map writes nothing.
- Schema pin to `v0.34.1-dist.131` (`0dc4ab7`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 131). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. The room page defines its
  fold exactly (simple case folding by the C and S rows of CaseFolding.txt 15.1, never lower-casing or full folding),
  which `OWUnicode.profile_fold` already does, and the room and message pages say a value that is not an object is no
  element: every reader answers for it as for a body that is not a message, and none fails. The fixtures gain cases:
  room 10 (48), message 17 (120), lens 7 (242), calendar 1 (78, 35 calendars, 229 steps). The calendar parity vectors
  were regenerated from the TypeScript SDK 4.133.2 at the same commit, for the fixture's new calendar (35 named, 149
  validate rows). The import-map page reads the room page's fold instead of copying it.
- Schema pin to `v0.34.1-dist.130` (`f8c5ce8`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 130). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. The message page says the
  order a reader asks in: whether a body is a message first, then whether it was served without a credential, so a
  body that is not a message answers false from `OWMessage.has_unseen_recipients` whatever the key. Its fixture gains
  that case, `keyless-non-message-is-not-unseen` (103 in all), which `OWMessage` already answered; no reader changes.
  The report page names its readers of lines.
- Schema pin to `v0.34.1-dist.129` (`8796c07`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 129). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. The report page gains rule
  10, a line of a report's `consequences` read the same in every reader, and its second fixture,
  `profiles/report-lines.fixture.json` (101 cases and 16 texts), read from the vendored folder (the `### Added` entry
  for `read_line` builds it here).
- Schema pin to `v0.34.1-dist.128` (`7ffb61c`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 128). No schema
  file, `schema.json` or `views.json` moved; the generated files moved in their stamp only. A multi-link names each
  element once: a reader served a list that names one element twice reads it once, in its first place, on the lens,
  landing and message pages (the entries below build it here). The address page adds a find-all with a new kind of
  case, `prose-all`. The folder spec is at 0.3.24 (the vendored folder check's `FORMAT_VERSION`); this SDK stamps no
  `format_version`. The spine fixture's new case has no reader here. The fixtures' counts follow: address 218 (two
  `prose-all`), lens 235 (resolve 134, graph 56), message 102 (two `recipients`); landing's doubled-target case now
  wants one edge.
- `OWGraph.world_graph` reads each element of a list once (serial 128): a schema multi-link, `x_lens_leads_to` or
  `x_spine_depends_on` that names one target twice is one edge, in its first place, and a repeat to a target that is
  not a node is counted once in `edges_cut`. An edge's `index` is still its place in the list as served. Ids are
  compared as written. `OWLanding.landing_of` reads the graph it is given, so a doubled target is one edge there too.
  The lens fixture's case 143 and the new graph case pass.
- `OWMessage.recipients_of` answers each recipient once, and only for a message (serial 128): a `characters` list
  that names one Character twice gives that Character once, in its first place, ids compared as written; a body that
  is not a message (`OWMessage.is_message`: a Story, a Narrative with no supertype, a body with no pair) now has none,
  where before any body but a Note gave its list. The message fixture's two `recipients` cases run and pass.
- `OWMessage.is_addressed_to`, `is_to_everyone` and `has_unseen_recipients` answer only for a message (serial 128,
  the message page's own reader gating all four on the pair): a body that is not a message is addressed to nobody, is
  never to everyone, and has no unseen recipients, `false` keyless or not; before, any body but a Note was read as a
  message, so `unread_for` never counts one unread now either. A Note reads as before.
- Schema pin to `v0.34.1-dist.127` (`f50c526`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 127). No schema
  file or `schema.json` moved; the generated files moved in their stamp only, and `OWViewsTable` in its `views.json`
  sha256: the file's `banners` sentence now defers to the room page's presence rule with no paraphrase of its own, the
  reading this SDK already followed, and the views fixture's ten new cases of a row's own banner, on a table of the
  fixture's own, pass unchanged. The address page adds a start rule for an address found in prose (the entry below
  builds it here); its two cases with a letter above U+FFFF before the address carry `index_utf16` beside `index`,
  and this SDK reads `index`, since a Godot String counts code points. The map space page says what the layout mark
  means (a Map that is a drawing of its elements) and who writes it (rule 12): this SDK writes no `x_layout`, and the
  three new layout cases pass unchanged. The checks fixture's three presence cases and the spine fixture's one have no
  reader here. The fixtures' counts follow: address 216 (76 prose), views 56 (12 on a table of the fixture's own),
  map space 29 layout cases.
- Schema pin to `v0.34.1-dist.126` (`86e2ff4`); canonical 00.34.01 unchanged (`OWSchemaPin.SERIAL` 126). No schema
  file, `schema.json` or `views.json` moved, and the generated files moved in their stamp only. The room, charter,
  review and checks pages read a mark by one presence: null, a blank string, an empty list and an empty object are
  absent (the entry below builds it here). The map space page reads a link whose value is an empty string as no
  link, as an empty id is no id: this SDK already read every link and id so, and the fixture's seven new cases pass
  unchanged. The address page gains four prose cases, skipped here by kind as serial 123's are (no finder of an
  address in prose). The fixtures' counts follow: address 201 (61 prose), charter 41, map space 39 cases and 26
  layout cases (a second case names its Map by `map_index`), room 38.
- A room or charter mark that is an empty Array or an empty Dictionary is no mark (serial 126). `OWLens._has_mark`
  reads `x_room_of` and `x_charter_of` as the review mark was already read: null, a blank String, `[]` and `{}` are
  absent, since a compact reader leaves an empty list or object out and the same element must read the same in either
  served form. Everything that reads the two marks follows: `OWLens._is_room_element`, `OWLens.is_charter_element` and
  `OWCharter`, the lens and the graph, the openers' marks, `OWReport`, the views' row match and a row's own banner
  (`{}` is no banner, as the TypeScript SDK's `carries` reads it through `hasMark`). `OWLens.is_proposed` reads the
  review mark through the same `_has_mark`, its own empty check folded into it (no reading moves there). A list or object with something in it,
  a number and `false` are still marks. The room fixture's `mark-empty-list` and `mark-empty-object` and the charter
  fixture's two empty-mark cases pass.
- Schema pin to `v0.34.1-dist.124` (`094107b`); the standard moves to canonical 00.34.01 (`OWSchemaPin.CANONICAL`
  is now `"00.34.01"`, `SERIAL` 124), the first canonical move since serial 103. One description moved and no field:
  Map's `hierarchy` orders the maps that stand side by side (floors, decks, layers), the maps with the same
  `parent_map`, without one the maps of the same `location`, without either the maps of the world itself; lower is
  deeper or earlier, and nesting is said by `parent_map` and `location`, not by the number (`OWMap.hierarchy`'s doc
  comment follows). No fixture, `views.json` or walk reader moved, and the other generated files moved in their stamp
  only. No reader in this SDK changes.
- An element held in upper case answers no rows, not a refusal. `OWOpeners.openers_for` with an options `element`
  whose own `id` is the address's id in upper case (the address's id is read in either case and taken in lowercase,
  the element's is read as written) now answers ok with no rows, the site's own row included: no address can name
  such an element, so no door opens it, and it is no caller's mistake. The empty answer comes only after every other
  check has run, so a tools row that is not one is still refused beside it. An id that differs by more than case is
  still refused ("its id differs"). The shared openers fixture is re-vendored at 111 cases (sha256 `8af6f6da…`, the
  TypeScript SDK 4.161.0 and the Python package 0.122.0): its case `skips-id-case-held-upper` wants no rows.
- One time grammar: a record's `played_at` is now read by the message page's grammar, `OWLens.time_key`, the one the
  message and lens readers already call, where `OWRecord` had a grammar of its own. `OWRecord.record_mark_of` and
  `records_of` therefore now read a lowercase `t` and `z` (`2026-11-01t00:30:00z`) and an offset
  (`2026-11-01T00:30:00+01:00`, ordered as its instant) as a mark, and no longer read a time without seconds
  (`2026-11-01T00:30Z`) as one. The message grammar's other two readings come with it: a time with no zone is read as
  UTC, and the year 0000 is a year. `played_at` is still kept as written, and the order is still to the millisecond
  (a fraction truncated past three digits, before 1970 as after it), a tie by the Event's id. A writer that stamped
  `played_at` without seconds writes them now, or its records stop showing. This is the record page's reading at
  schema-dist serial 123.
- The lens clock is the newest of an element's three readable stamps: `updated_at`, `server_updated_at` and
  `local_updated_at`, whichever read as a time, decided element by element. `changed_within` and the order past the
  anchors (the entry below) both read it. Before, a folder element was read by the newer of its two folder stamps
  alone, and `updated_at` only when neither read. So a wire `updated_at` newer than both folder stamps now wins: such
  an element is no longer cut `stale` by `changed_within`, and is no longer sorted as old. An element with no readable
  clock is still never cut, and still sorts last of its type. This is the lens page's reading at schema-dist serial
  123.
- One clock per lens: `OWLens.resolve`'s order past the anchors (the lens page's rule 5, which the budget keeps the
  first of) now reads the same clock as `changed_within`, the element's clock (the entry above), where it read
  `updated_at` only. On the wire that is still `updated_at`. So an element edited locally yesterday sorts before one
  the server stamped last week, and an element `changed_within` keeps as fresh is never sorted as old in the same
  lens. An element with no readable clock still sorts last of its type, and a tie is still broken by id by code
  point. This is the lens page's reading at schema-dist serial 123.
- The message read mark's ties go to the higher id. `OWMessage.read_mark_of` now reads the message page's sentence:
  a lone mark is the mark; among several, the newest readable `updated_at` wins; one that cannot be read never beats
  one that can; among equal instants, or when none can be read, the higher id (code point, as written) is the mark.
  Two marks at the same instant (an instant written two ways, as `10:00:00Z` and `11:00:00+01:00`, included), and
  marks none of whose `updated_at` can be read (garbage, absent, null, a date alone), were decided by the first in
  list order. So the mark no longer depends on the order the Relations are listed in, and `OWLens`'s mail reader,
  which reads it, follows. This is the message page's reading at schema-dist serial 123, and the order `OWCharter`'s
  newest Charter already breaks its ties in.
- Schema pin to `v0.34.0-dist.123` (`6092c39`); the standard stays at 00.34.00, no schema file, `schema.json`,
  `views.json` or walk reader moved, and the generated files moved in their stamp only. The serial's readings are the
  four entries above. Cases gained: `record.fixture.json` five (46: lowercase `t` and `z` with seconds, an offset of
  one hour, half past without seconds, no zone, the leap day of the year 0000), and four of its cases rewritten to the
  one grammar (an offset written without its colon, `+0100`, is no mark; the leap day of 2028 and the half past of the
  instant-order case written with seconds; `fluffington-two-games` unchanged in its want, its offset Event now
  `+0100`): the four cases the record grammar entry above turned red against dist.122 read green here;
  `message.fixture.json` seven read-mark cases (100); `lens.fixture.json` twelve (233: the clock of three stamps, a
  clock that cannot be read, the mail window, a note keyed in upper case); `strand.fixture.json` one (27: a mark naming
  its story in upper case is no strand); `address.fixture.json` fifty-seven of a new kind, `prose`, an address found
  inside other text at an index (197); `checks.fixture.json` two rules and two cases, a `one_of` over a list (no
  reader here). Against this branch's readers every case of the five fixtures but the address page's `prose` kind
  reads as it stands; the `prose` kind asks for a finder this SDK does not have (the whole-string `OWAddress.parse_link`
  is unchanged, and still refuses `ow://<type>/<id>.` as a bad id). Each `prose` case that finds an address checks
  that the text holds it at the index and that `parse_link` reads it whole as the case's reading, then is skipped by
  name, counted in the suite's skips; the finder is not ported yet.
- A Charter's skill ids match an Object's own id as written. `OWCharter.charter_of` still finds an id in the Charter's
  text in either case and takes it in lowercase, but now matches it against the ids of the Objects the reader sees as
  they are written, where it lowercased those too. So an Object whose own id is held in upper case is not the Object a
  lowercase id in the text names, and is no longer kept; an id named in upper case in the text still names the Object
  held in lowercase, and a kept skill is always the Object's own id. This follows the address profile's rule for the
  same id: an id is read in either case only at an address and in a text, and what it is then matched against is read
  as written, as every other reader of this SDK already reads ids.
- The openers' check reads the given element's own id as written. `OWOpeners.openers_for` with an options `element`
  still reads the address's id in either case and takes it in lowercase, but now compares the element's own `id` to it
  as written, where it lowercased that too. An element held in upper case is not the element the address names,
  whatever the address's case, and is refused ("its id differs"); an element held in lowercase is the element of an
  address in either case. The same rule for the same id as the Charter's skill ids above. The shared openers fixture
  is re-vendored at 111 cases (sha256 `ac14435b…`): its old id-case case is now two, an element held in upper case
  under a lowercase address (refused) and a lowercase element under an upper-case address (the rows).
- `OWClient`'s writes follow the Unity and TypeScript SDKs on two rules. A write that became a proposal (a 202 with
  `{proposal}` to an upsert, a patch or a link edit) is now an `OWApiError` of kind `api`, `status` 202, its row in
  `proposal`, `is_proposed()` true, as the Unity SDK's `OWProposedError` is; the kind `proposed` and
  `OWApiError.PROPOSED` are gone, so the kinds are four. A caller that matched `OWApiError.PROPOSED` (or
  `"proposed"`) calls `error.is_proposed()` instead, before any branch on kind `api`, since a proposal is not a failure
  to retry; `error.proposal` is the same row. A 202 without a proposal row is still kind `answer`. And `patch` now
  sends a link array as given, where it refused one with nothing sent: the PATCH replaces the whole array, so a
  writer adding one id still uses `edit_links`, keel's merge. A caller that relied on the refusal to catch a link
  array in a partial now sees it written.
- `OWOpeners.openers_for` with `audience: "public"` (the signed-out reader) now gives a row for a tool whose
  `open.needs` is `account` (Atlas and Lantern today), its word the new `OWOpeners.NEEDS_AN_ACCOUNT`, "Needs an
  account", whatever `signed_in` says; the href stays in the row, and a menu draws it as one that opens nothing
  (disabled, still reachable). Before, the public saw no such row. A tool that needs the device is still not there for
  the public. The word comes after "You are here" and "Needs a connection", and before the sign-in, browser and phone
  words. Parity with the TypeScript SDK 4.130.0 and the Python package 0.105.0; the shared openers fixture
  re-vendored at 92 cases (from 90), every case by name green.
- Tests only: the shared openers fixture's 24 type refusals each name their kind beside the key: `unknown_key` (a key
  the object does not take, refused by name) or `bad_value` (a key it takes whose value it refuses, a missing one
  included). `test_openers.gd` tells the two apart by this package's own words ("unknown key 'k'"), so a reader that
  refuses a known key as unknown, or the other way round, now fails the case where before the name alone passed it.
  Still 92 cases, the same bytes as the TypeScript SDK's (`85ef7dd`) and the Python package's (`b1a4a45`); nothing
  shipped changes.
- `OWTools` repinned at the tools list's `60a590e` (tools.json sha256 `e9e8ad9d…`), the list the TypeScript SDK 4.132.1
  and the Python package 0.106.1 bake: Tactical Tangle opens a world or a Character. Its row gains a world door and an
  element door (`needs: "account"`, `element_types: ["character"]`, skipping room, hidden and proposed elements), so
  the Open with menu offers it on a world and on a Character, and on no other type. Atlas, Lantern and Little Lens
  each gain `element_types: null`, so nothing they offer changes.
- `OWTools` repinned at the tools list's `f10afdc` (tools.json sha256 `ff5e7c67…`), the list the TypeScript SDK 4.131.0
  bakes and the Python package pins: one new row, Tactical Tangle (`tangle`, listed, the API door only), with no
  `open`, so the Open with menu offers it nowhere. No other row changed.
- `OWMapSpace.map_space` reads serial 106's map space page: two rows of one type with one id read as the last one
  served, Markers and Pins as Maps and Zones already were, even when the last row reads less (an unplaced Marker, a
  Pin on a Map not served); a whole value past the 64-bit int reads as not whole, as the page's platform sentence
  says (before, a whole float past it was kept as written). The other new readings (a frame measured from placed
  points only, a non-whole `z` as 0, `no_markers` for a Zone with no placed Marker, a dangling Marker or a Pin with no
  served map counted once, `type` and `shape` read as written) were read so already. Parity with the TypeScript SDK
  4.129.1 and the Python package 0.104.1, which read serial 106 the same way.
- Folder format 0.3.22 (a draft world, one no host holds yet, conforms as any other folder; a writer adds no `world`
  to an element file and a reader gives one no meaning). **`OWWorld.write_folder` and `OWWorld.pack` now refuse a
  world they would write with no id**: a `world.json` whose `id` is not a non-empty String, or a new or edited
  element with no id. `write_folder` answers `ERR_INVALID_DATA` and writes nothing, `pack` answers a `Packed` that is
  not ok, and the new `OWWorld.write_refusal()` says why. Before, both wrote such a world (a 0-byte `world.json`, an
  element file named `…--.json`). A writer mints no id: the caller sets `info.id` (a draft world's id is the tool's
  own until a host gives one) and each element's. A file read with no id and not edited is carried back as read.
  **`OWElement.world` is read only**: setting it is refused with an error and changes nothing, so no model adds a
  `world` key to an element file (`codegen/generate.py`'s `READ_ONLY`). This SDK's writers stamp no
  `format_version`, so there is no version to move.
- **`OWClient.BulkSlot.id` is `Variant`: a String, or null when the slot answers none** (a failure before the item was
  identified), as the API document types it and the TypeScript and Unity SDKs read it; it read `""` before. A caller
  that typed it `String` reads it as a `Variant` now.
- Schema pin to `v0.34.0-dist.122` (`2888214`); the standard stays at 00.34.00, no schema file, `schema.json` or
  walk reader moved. The address page's new section, the same id: inside a world two ids are the same id when they
  are written the same, and an order by id is of the ids as written; an id is read in either case, and taken in
  lowercase, only at an address and in a text a page says is searched for ids (a Charter's `description`), and what
  it is then matched against is read as written. The Charter's skills and the openers' check now read a held id so
  (the two Changed entries above); the lens page's notes, the record page's seats and the report page's parents
  name it too, and this SDK's readers read those as written already. Cases gained: `address.fixture.json` three (140:
  an upper-case lens id is read, the key `Lens` is refused, a key with a space before it is another key),
  `charter.fixture.json` seven (38), `lens.fixture.json` one (221: an `updated_at` read as the message profile reads a
  `created_at`, an unreadable one last), `record.fixture.json` one (41), `report.fixture.json` two (29),
  `checks.fixture.json` two (no reader here). Against the code before the two Changed entries, one case's answer
  moves, `a-skill-object-whose-own-id-is-in-upper-case-is-not-kept`; every other case read as it stood. The baked
  views table moved in the conversation layout's sentence ("read and ordered as profiles/message.md orders
  messages") and the report row's `from`; the generated headers moved in their stamp only.
- Schema pin to `v0.34.0-dist.121` (`f890974`); the standard stays at 00.34.00, no schema file, `schema.json` or
  walk reader moved, and no answer of a reader moves. The message page gives the one form a `created_at` is read in
  (a time with no offset is UTC, every part in its range, a year any four digits, a fraction counted to its sixth
  digit) and `message.fixture.json` gains five `unread` cases (93). The report page's rule 9 says a parent that is no
  string is no parent, a padded one is read as written, one id given twice keeps the first, and reports that name each
  other in a ring are each grouped and linted; `report.fixture.json` gains seven thread cases (27). `OWMessage` and
  `OWReport.threads_of` answer every new case as they stood; the generated headers moved in their stamp only.
- Schema pin to `v0.34.0-dist.120` (`39d5163`); the standard stays at 00.34.00, no schema file, `schema.json` or
  walk reader moved, and no answer of a reader moves. The report page gains a `parent_narrative` row (the first
  report of the work a report continues, or the board entry a closed talk hangs on), a section on a report that
  continues earlier work, rule 9 (threads: a reader that groups reports groups them by `parent_narrative` as written,
  ordered by `created_at` as the message profile orders messages) and its first fixture, `report.fixture.json`. The
  views fixture's two cites of the report page move down one line with the new row (`description` 22, `consequences`
  24), as `test_views.gd` checks each quote at its line. The generated headers moved in their stamp only.
- Schema pin to `v0.34.0-dist.119` (`00369ea`); the standard stays at 00.34.00, no schema file, `schema.json` or
  walk reader moved, and no answer of a reader moves. The map-space page gains rule 11 (a layout map is no candidate
  when a tool picks the Map that stands for the world's space, and a Pin or a Marker on one is a place in that
  drawing, never in the world) and its reading H says a row's id is a non-empty string, as `OWMapSpace` already read
  it. The fixture gains one map-space case (a layout map read as any Map, 35 in all) and two layout cases (a layout
  Map and its ground, neither with a `parent_map`, 23 in all), each answered by `map_space` and `layout_of` as before;
  the test asserts both counts and names the new cases, and a new test holds a Map row whose `id` is `""` as no layout
  map. The distribution's folder lint knows folder format 0.3.22 and gains no check. The generated headers moved in
  their stamp only.
- Schema pin to `v0.34.0-dist.118` (`cf708c8`); the standard stays at 00.34.00, no schema file or walk moved,
  `views.json` is still version 3, and no answer of a reader moves. The views table's sentence rule ends by saying a
  tool that shows names only need show no sentence, and its `conversation` layout by saying a tool that shows one
  element and no thread draws it as a document and asks nothing of the layout; the layout is the one string
  `OWViews` bakes of the two (`_meta` is not baked), so the views table moved in that string, its stamp and its
  sha256, by `codegen/generate.py`. The checks fixture gains two room-mark rules (an extension key as the field) with
  eight cases, and the checks page names the White_Space set `present` trims; this SDK has no checks reader. The
  room page says a sitting's own mark holds the world's id and a sitting's winning spec is named in its `x_star`;
  the room fixture's pairs and cases are the same, so `OWLens` is unchanged. The other generated headers moved in
  their stamp only.
- Schema pin to `v0.34.0-dist.117` (`8f16a18`); the standard stays at 00.34.00, no schema file or walk moved, and
  `views.json` is still version 3. The views table's description says a tool's own words for a heading or a fold are
  its drawing, and a fold's label the word a tool uses where it has none of its own; `OWViews`' header quotes it.
  `_meta` is not baked, so the views table moved in its stamp and sha256 only. The views fixture gains a 46th case, a
  Pin whose generic link has one key holding and the other White_Space alone, which holds nothing: `OWViews.view_of`
  already read it so, and the fixture's count test now holds 46. Only the generated headers and the views table's
  stamp moved.
- Schema pin to `v0.34.0-dist.116` (`51a2496`); the standard stays at 00.34.00, no schema file, fixture or walk moved.
  The review page says who a mark's `by` names: the writer's own word, a claim, read as stored and never trimmed
  (White_Space alone, or a value that is not a String, names nobody), shown as the mark's word and in a name's place
  only where the platform resolves it. This SDK reads the review marks by presence and reads no mark's `by`, so no
  reader moved. The review cases follow the TypeScript SDK 4.155.0 (one row renamed, two added, 31 in all; every
  answer here is presence and unchanged). Only the generated headers and the views table's stamp moved.
- Schema pin to `v0.34.0-dist.115` (`9652e1b`); the standard stays at 00.34.00, no schema file moved. A lens's
  `first_line` row now carries as `description` the first line, the description split at every carriage return and
  every line feed (no other character breaks a line), that holds something after trimming White_Space, as stored with
  its own spaces; a description with no such line, or one that is not a String, gives no `description`. Before, the
  row carried everything up to the first line break, so a description opening with a line break gave `""` and one of
  White_Space alone was carried. The lens fixture's ten new cases pass (220 in all). `views.json` is version 3 (a
  generic link, a Pin's `element`, is one field of the drawing order, read by its two keys) with a fixture of 45
  cases, read by `OWViews` (Added). The charter page's empty mark (settled) and a Domain's sentence (trimmed, cut at
  the first line break, trimmed again) are how `OWCharter` already read them; the charter fixture's four new cases
  pass (31 in all). The report page's keeper report in one write and its reporter by `created_by`, the packet page's
  optional producer `version`, and the folder lint's review warnings bind readers this SDK has none of. No package
  had published a reader of the lens or views rule at this serial: both are built to the profiles' words and the
  fixtures. Only the generated headers and the views table moved beside the code.
- Schema pin to `v0.34.0-dist.114` (`428227a`); the standard stays at 00.34.00, no schema file moved. A lens's short
  rows (`show` `first_line` or `name`) now carry `supertype` and `subtype`, each only where the body the reader is
  served holds it as a String with something left after trimming White_Space, as stored (never trimmed): `OWLens`'s
  rows do, and the lens fixture's nine new cases pass (210 in all). Parity with the TypeScript SDK 4.151.0. The review
  page's new rule 5 (an object holding a key is a mark, whatever its keys) is how `OWLens.is_proposed` already read
  it; npm's two vectors join the review cases. The report page's rule 8 (a `consequences` line may stand for a change
  made to many, with no address) binds a reader of report lines, which this SDK has none of. `views.json` is version
  2 (the order a page draws its fields in) with a fixture of 41 cases; both vendored, and read by `OWViews` (Added). The
  lens page's `lenses_from` gains `none`, which the client's roster and `/me` answers hand on as served. Only the
  generated headers moved.
- Schema pin to `v0.34.0-dist.113` (`e3e2499`); the standard stays at 00.34.00, no schema file moved. The serial adds
  two presentation files at the distribution's root, `views.json` (how a report, a charter, a message and a line in a
  room are shown: the one sentence, what leads, what folds, the layout, the marks at a page's head) and its fixture,
  `views.fixture.json`. This SDK vendors both; `OWViews` reads them since version 2 (Added). The room
  page now says the order of its pairs carries no meaning (no pair or case moved; the tests still hold the fixture's
  order, which is stricter than the page), and two texts changed in words only (the report page's example, one
  checks fixture case's description). Only the generated headers moved.
- Schema pin to `v0.34.0-dist.112` (`04ce83d`); the standard stays at 00.34.00, no schema file moved. A report is a
  room element: `OWLens.ROOM_PAIRS` holds the room profile's tenth pair, `narrative/report`, third in the fixture's
  order, so the lens's room rule leaves a Narrative with supertype `Report` and `x_room_of` out of a lore view and a
  lens's `types` may name it; without the mark it stays lore. The room fixture's three new cases pass (35 in all) and
  the lens fixture's `room_pairs` is held to the pairs in the new order. The new report profile's key
  `x_report_answers` and the packet profile's new optional `x_packet_for` have no reader here (none in the TypeScript
  SDK or the Python package either); `lenses_in_use`'s `membership` is null only for a folder world, as the lens page
  now says, its behaviour unchanged. Only the generated headers moved.
- Schema pin to `v0.34.0-dist.111` (`bfc90b4`); the standard stays at 00.34.00, no schema file moved. Four more
  `layout_cases` (twenty-one: code point order, a repeated Pin id, a Pin row and a Map row without a string id), the
  page's sentence that a Map row without a string id is no Map, and a case that names the Map it reads by `map_index`
  (positions in its elements) when the row has no id; the replay reads every row a case names. `layout_of` needed no
  change. Only the generated headers moved.
- Schema pin to `v0.34.0-dist.110` (`533a581`); the standard stays at 00.34.00, no schema file moved. The map space
  profile gains its layout keys, rules 8 to 10 (`x_layout` on a Map, its ground, `x_hand` on a Pin), and a second,
  small reading of one Map, with seventeen `layout_cases` beside the fixture's `cases`, which keep their 34 entries
  unchanged. Only the generated headers moved.
- Schema pin to `v0.34.0-dist.109` (`bc30626`); the standard stays at 00.34.00. The calendar profile's refusal list now
  says an era's `year_base` is refused when it is "present and not 0 or 1", as its field table always did, and its
  fixture gains `refuse-year-base-five` (77 cases, 43 refusals). `OWCalendar.read_value` refused it already; no reader
  change. The generated headers moved and the calendar parity vectors were regenerated from the TypeScript SDK
  4.133.2, which reads the new case the same way.
- Schema pin to `v0.34.0-dist.108` (`c618b9d`); the standard stays at 00.34.00, descriptions only (canonical PR 20): no
  field, type, link, fixture or reader change. Seventeen time-field descriptions on thirteen types say one thing, "in
  the world's time unit (World `time_basic_unit`)"; `Event.constructs` reads "concepts, systems or built entities";
  `Map.hierarchy` reads "an integer to order or group the maps that share a parent; how a tool reads it is the tool's
  own". The generated models' doc comments for those 19 fields and the generated headers moved; nothing else did.
- Schema pin to `v0.34.0-dist.107` (`1d774b9`); the standard stays at 00.34.00, no model, fixture or reader change. The
  serial changes two profile pages' prose: the charter page names a reader's `open` as the World's `public_read`, the
  standard's field on world.yaml, and the map space page dates its exact-range sentence. Only the generated headers
  and `OWSchemaPin` moved. `OWCharter.charter_of` and `domains_of` now say in their doc comments that the world's
  `open` key is `OWWorldInfo.public_read`, read from a folder's `world.json` or the world GET.
- Schema pin to `v0.34.0-dist.106`; the standard stays at 00.34.00, no model change. The serial adds the map space
  page's readings I to K and four rulings from the first engine ports (the fixture at 34 cases, the 24 of 105
  unchanged).
- Schema pin to `v0.34.0-dist.105`; the standard stays at 00.34.00, no model change. The serial adds the map space
  profile (`profiles/map-space.md`, 24 cases): how a world's Maps, Zones, Pins and what is left out are read. The
  landing page's door sentence changes words only: the landing fixture is unchanged and passes as before.
- Schema pin to `v0.34.0-dist.104`; the standard stays at 00.34.00, no model change. The serial adds the lens
  profile's `reading_aids` graph flag (five cases; the lens fixture at 201) and two landing rulings, `orphan` and
  `near_orphan` by the page's own degree and a `heads` past the reader's range read as the largest (three cases, the
  landing fixture at 33). `OWLanding` already read both: the three cases pass with no reader change.
- Schema pin to `v0.34.0-dist.103`, the standard at 00.34.00: `OWLocation` gains `vehicle`, a single link to the
  Object a place is the inside of (a ship, a train, a walking city), generated. The serial adds the landing profile
  (`profiles/landing.md`, 30 cases), cases degree and out-degree on the lens profile's graph section (the lens
  fixture at 196 cases), and seven readings on the record profile (its fixture at 40 cases).
- `OWRecord.records_of` reads a run or a story as proposed exactly when the review profile's reader does (the record
  profile's reader rule 1 at serial 103): `x_review_proposed` a Dictionary with a key. An empty mark (`{}`, `""` or
  White_Space only, `[]`) and a value that is not a Dictionary are settled, so the run and its stories are read;
  before, any value but null hid them. Parity with the TypeScript SDK's and the Python package's readers. The serial's
  other readings (`played_at` upper-case `T` and `Z`, ASCII digits, seconds and a fraction optional; ties and stories
  by code point; an Event or a Narrative whose `id` is not a string never read; a name that is not a string read as
  `""`) were this reader's already; the 40 cases pass.
- `OWGraph.world_graph` without a lens takes about a second less on a large world: the lens view builds its reverse
  link index (who links to each element) on the first lens reading that asks for it, not in its constructor. Over a
  world of 20,570 elements (8,896 nodes, 32,215 edges), one read went from 2.6 to 3.6 s to 1.0 to 2.4 s (headless
  Godot 4.7.2, two alternating rounds of five). No answer changes: the index is built in the same order as before,
  and the suite is unchanged (1,184 passed, 4 skipped). The same change as the Unity SDK's 0.31.0.
- Schema pin to `v0.33.0-dist.102`: the record profile, new (`profiles/record.md` and its 32-case fixture): a game's
  run kept in the world its Characters live in, an Event marked `x_record`. The strand profile's ruled line moved;
  no schema field moved, and the generated headers move with the serial.
- Parity with the TypeScript SDK 4.123.2: `OWOpeners.openers_for` refuses a tools row whose `open.world` or
  `open.element` template does not begin with its scheme, or whose scheme (in any case) is `javascript`, `data`,
  `vbscript`, `file`, `blob` or `about`, which open no app. The refusal is a mistake with a message naming the tool
  and the key, as the reader's other malformed rows are; a null template is still null. The shared openers fixture is
  re-vendored at 61 cases.
- Parity with the TypeScript SDK 4.123.3: a value that is not one path segment is refused before anything is sent.
  The element type must be a lower-case word (letters, digits and underscores, starting with a letter); the id and
  the link field letters, digits and `_ . -`, not starting with a dot or a dash. `list`, `list_all`, `get_element`,
  `create`, `upsert`, `patch`, `delete` and `edit_links` answer an `OWApiError` of kind `refused` naming the value
  (`id "..." is not one path segment. Nothing was sent.`). The server decodes an escaped slash before it routes, so
  the escape the client already applied could not hold one; what passes is still escaped.
- The shared openers fixture is re-vendored at 65 cases, in parity with the TypeScript SDK: one refused case for each
  scheme that opens no app (`vbscript:`, `file:`, `blob:`, `about:` beside `javascript:` and `data:`), so a reader that
  forgot one of the six no longer passes. No reader changed; the six were already refused.
- `OWTools.ALL` carries Little Lens, in parity with the TypeScript SDK 4.123.5. The tools list is repinned at `a1573ac`
  (from `86208c8`): Little Lens, a world as a web of its elements and links, read only, is a listed row, so
  `OWOpeners.openers_for` offers it in the Open with menu for a world and for an element, to anyone (it needs no account).
  No type or function changed.
- Schema pin to `v0.33.0-dist.101`: the strand profile's Where it shows says what a reader draws. An empty slot as
  the next thing to make is a writer's rule; a surface that only reads may draw the filled slots alone, and still
  shows a half-built strand as the strand. No fixture, schema or reader rule moved; the generated headers move
  with the serial.
- The test runner awaits each test, and hands it the tree (`t.tree`), so a test can wait a frame.
- Schema pin to `v0.33.0-dist.100`: the strand on the front door. The strand profile's rule 2 says the server's front
  door (`GET /me` and an agent's join reply) serves `reading_aids.strand`, the six slots of the strand as that key
  reads the world, six null slots when the world has none or its story is out of the key's view; the charter
  profile's rule 2 orders the aids the Charter, the Guide, the Domains, then the strand. No fixture or schema file
  moved; the generated headers move with the serial.
- Schema pin to `v0.33.0-dist.99`: the strand profile's mark relaxed (only the story's id required; the event and
  the place null or absent read as unset, any other value there no mark) and its readings for a non-list multi-link,
  a nameless slot and the public rung, nine new cases (26). `OWStrand.strand_of` already answered them so.
- Schema pin to `v0.33.0-dist.98`: the strand profile, new (`profiles/strand.md` and its fixture, 17 cases): one
  story in a world in miniature, named on the World by `x_strand`'s three ids and read through four existing links.
  No schema file moved; the generated headers move with the serial.
- Schema pin to `v0.33.0-dist.97`: the address profile's four format cases on an empty string, one per part (an
  empty world, type, id or lens refuses by that part's own reason; only null or a missing key is absent), which
  `OWAddress` already answered so.
- Schema pin to `v0.33.0-dist.96`: two graph cases on a guest's own hidden creation (out of an unlensed graph with no
  count and no counted cut edge; a node of a lensed graph that keeps it, marked hidden, its edge to an element the
  lens never reached `outside_lens`), which `OWGraph.world_graph` already answered so.
- Schema pin to `v0.33.0-dist.95`: five new cases across the charter, lens and message fixtures, and `pairs.json`
  beside `presentation.json` (vendored with the rest; no reader for it here yet). `OWMessage.read_mark_of` takes
  `keyless`, as `is_to_everyone` does: a mark served without a credential is ignored, since the keyless public reader
  is served no `created_by` or `changed_by` on any body.
- Hidden beats `known_of`: a hidden element named in a guest's `known_of` that is not its own creation is not in that
  guest's view (`OWLens.resolve`, `OWGraph.world_graph`, and the owner reading as that guest): no stub, no row, no
  node, no count and no mark; a link to it is left out of the guest's served lists, and the owner reading as the guest
  counts an edge to it `not_visible` and an anchor on it `anchor_not_visible`. A hidden id in a guest's `whole` stays
  its own creation, served whole and marked.
- Schema pin to `v0.33.0-dist.94`: the charter, lens and names fixtures' twenty-four new cases. `OWLens.resolve` reads
  an anchor list's empty or White_Space-only string as no id, so a lens holding only such strings is a filter; a
  served body carries `hidden: true` where the hidden mark keeps the element (the owner's body, and below the owner a
  guest's own creation, never a stub), and no `hidden` key otherwise, a stored `false` dropped; below the owner an
  unseen anchor is recorded under no reason, so a child's cut of the element counts; a note goes with its anchor.
  `OWCharter`'s Domain hubs leave out an element the reader does not see as the field's type, so a proposed Object
  is no hub, the owner's view included.
- `OWLens.resolve` (and `OWGraph.world_graph` with a lens) reads as the lens profile's maintainers read the cases its
  fixture did not decide yet, ahead of the fixture's next serial, which carries a case for each: a link reaches only an
  element of its field's target type, and a generic pair (a Pin's `element_type`/`element_id`) only when its type key
  is one of the 22 slugs exactly as stored, nothing trimmed or folded, so a stored `"Character"` links nothing and is
  served to a reader below the owner as an unset pair; an anchor id no element of its field's type holds is counted
  for the owner as `anchor_not_visible`, never skipped; an umbrella's hop keeps a child lens it reaches as an element
  before it is entered; a lens id a child cut before it was entered stays counted in the cut; a known-of stub keeps
  the base fields (`change_seq` too) and its type's public fields, a public link as the reader is served it, every
  other field at its unset value and no extension key; the mail part keeps two messages with one `created_at` in the
  order of the world's list, as the message profile rules, never by id. A whole float in an `x_lens` key already read
  whole, as the profile now says for every reader. Each reading is held by a test named for it.
- `OWGraph.world_graph` reads the graph section's open cases the same way, ahead of the same serial: a Pin's generic
  pair is placement, never an edge; a node's `name` is the stored value, null when absent; a node's `type` is as
  stored, never folded; an edge's `index` is the target's place in the link list as served to that reader, so a
  contributor's counts a link to a proposed element. An edge to an anchor the reader cannot see already carried the
  lens's `anchor_not_visible`. The link rule reaches the edge list too: a schema link to an
  element of another type than its field's target (a Character's `friends` naming a Location) names nothing, a
  dangling link, neither an edge nor counted in `edges_cut`.
- Pinned to schema-dist `v0.33.0-dist.92`: a Zone leaves map space in the lens profile's graph. Zones are nodes by
  default, for a public reader too; Map, Pin and Marker stay out until `map_space` (`OWGraph.MAP_SPACE`). The
  fixture's graph cases that changed with it were red on the old table and pass now.
- Pinned to schema-dist `v0.33.0-dist.93`: the lens fixture carries a case for each of the rulings above, nineteen
  new cases over a ninth world (171 in all: 86 resolve, 45 graph, 5 uses), and `profiles/lens.md` states each
  reading. The `text_only` keys case this SDK skipped is retired for `keys-an-integral-float-reads-whole`, which runs
  and passes, so the lens replay skips nothing now. Every case passes.
