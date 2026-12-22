# AGENTS.md: the OnlyWorlds SDK for Godot

For an AI working in a Godot project that uses this addon. The addon is `addons/onlyworlds/`, in this repository and
in a project that installed it; the other paths here are in this repository only.

## What it is

[OnlyWorlds](https://www.onlyworlds.com) is an open standard for world data: a world's characters, places, events and
lore as elements of 22 types, linked by id, that any tool can read. This addon brings such a world into a Godot game:
read at run time over the onlyworlds.com API, or shipped with the game as a folder of JSON files
(`OWWorld.read_folder(path)`, no server). A GDScript addon for Godot 4.7, the standard build (no .NET), with a class for
each of the 22 element types. Install: from Godot's Asset Library (search OnlyWorlds) or the release zip, so it lands at
`addons/onlyworlds/`; then open the project in the editor once so Godot registers the `OW…` classes.

## Try it with no account

The demo key `0000000001` reads Moppetopia, a public sample world, read-only:

```gdscript
var client := OWClient.new({"api_key": "0000000001"})   # demo key: Moppetopia, read-only
var world := await client.get_world()                    # world.value["name"] is "Moppetopia"
```

`README.md`, section First run, has the whole script and a headless one (`demo/first_run_headless.gd`). Every call
answers a reply: `value` on success, else `error`.

## Where to read next

1. `README.md`, by section: Install, First run, Your own world (keys, links, a world on disk, sign-in, a world kept
   current), What's in it (every class), How it follows the standard.
2. `docs/reference.md`: every call, with what it answers and what it refuses.
3. The Godot page: https://docs.onlyworlds.com/docs/development/godot
4. Games: https://docs.onlyworlds.com/docs/development/games (bake a world in, read it live, write back)
5. The docs' index for AI agents: https://docs.onlyworlds.com/llms.txt (Markdown copies of the pages, by topic)

## What not to invent

- **The 22 element types and their fields are fixed by the OnlyWorlds standard.** Never add a type or a field. The
  classes are generated into `addons/onlyworlds/models/` (do not edit) from the pinned schema release in `codegen/PIN`,
  vendored in `codegen/schema-dist/`, whose `schema.json` lists every field with its kind and link target. Your own
  data goes in an extension field (`x_yourgame_*`), which the server stores and returns as it is.
- **A link field names a relation and the type it points at**: a Character's `birthplace` holds one Location's id. A
  link takes the linked element's id; a list of links is changed with `edit_links`, which adds or removes ids without
  touching the others.
- **`patch` sends only the fields you pass**, and the server replaces each one it receives: never send back a whole
  element you read earlier.
- **Fixtures pin reading and writing**: `codegen/schema-dist/fixtures/owworld/` (`.owworld` files a reader must accept
  or refuse, with `verdicts.json`), `codegen/schema-dist/fixtures/folder-writer/` and `file-names.fixture.json` (how a
  world folder's files are named), and `tests/data/keel-wire.json` (the API's own description, which every request is
  checked against). The suite: `godot --headless --path . --script res://tests/run.gd`, no network and no key.
- **Never put a real key or PIN in a repository, a script, a scene or an exported variable**: it is packed into the
  export. A game reads a public world with no key (`world`, its id, in the client's config), as the public sees it. If
  it ships with a key, that is a read key (`ow_r_`), and one its owner made also reads the elements they hid. Read write
  credentials at run time. An AI that writes takes an agent seat of its own:
  https://docs.onlyworlds.com/docs/development/agents

## Where changes are

- `CHANGELOG.md`: what each version changed.
- Stability: https://docs.onlyworlds.com/docs/development/api/stability (a patch fixes, a minor adds; no public name is
  removed or renamed before 1.0, and a name that will go is marked deprecated first).
