# ow-link: open `ow://` links in your running game (Windows)

A small handler for address links (`ow://<world id>/<type>/<id>`) on Windows. When something on the machine opens
such a link, Windows runs this forwarder. It offers the link to each port in its config in turn, on the loopback
interface, where an `OWLinkListener` in your running game may be listening. The first that answers `ok` has it. When
none does, it starts your game with the link as an argument.

Nothing here runs or is registered until you run the installer yourself. The folder holds a `.gdignore`, so Godot
never imports it and it is not packed into your exported game.

| File | What it is |
|---|---|
| `ow-link.ps1` | The forwarder. It runs on Windows PowerShell, which every Windows has, so there is nothing to install. |
| `install.ps1` | Registers the forwarder for the current Windows user, or removes it (`-Uninstall`). |
| `ow-link.example.json` | A config to copy and edit. |

The three files are the same bytes as the Unity SDK's `Tools~/ow-link` (since its 0.31.0). The protocol, the config
and the installer are shared, so one install can serve a Unity game and a Godot game side by side.

## The config

```json
{
  "ports": [47615, 47616],
  "timeout_ms": 600,
  "player": {
    "path": "%LOCALAPPDATA%\\Programs\\MyWorldPlayer\\MyWorldPlayer.exe",
    "args": ["--ow-link", "{link}"]
  }
}
```

- `ports`: the ports to try, in order. Use the port your own code passes to `OWLinkListener.new`. A game run from the
  editor and an exported game can listen on two different ports. List both, in the order you want them tried.
- `timeout_ms`: how long each port may take to answer (default 600).
- `player` (optional): the program to start when no port takes the link. `path` may hold environment variables. Each
  entry of `args` is one argument, with `{link}` replaced by the link. Without a player, a link nobody takes is
  dropped.
- `scheme` (optional, default `ow`): the link scheme this install answers. `ow:` is the standard's own scheme, so a
  link in it means whichever OnlyWorlds app the machine has. A game that wants links of its own gives its own name
  (`"scheme": "mygame"`) and installs with `-Scheme mygame` to match. A `mygame://<world>/...` link then reaches your
  listener, and your game's command line, as the `ow://<world>/...` address it carries.

The installed config is at `%LOCALAPPDATA%\OnlyWorlds\<scheme>-link\ow-link.json` (`ow-link` for the default). You can
edit it there at any time: the forwarder reads it fresh on every link.

## Install and uninstall

From this folder:

```
powershell -ExecutionPolicy Bypass -File install.ps1 -Config my-ow-link.json
powershell -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\OnlyWorlds\ow-link\install.ps1" -Uninstall
powershell -ExecutionPolicy Bypass -File install.ps1 -Scheme mygame -Config my-game-link.json
powershell -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\OnlyWorlds\mygame-link\install.ps1" -Scheme mygame -Uninstall
```

The installer copies the forwarder, itself and your config to `%LOCALAPPDATA%\OnlyWorlds\<scheme>-link`, so the
handler keeps working if the addon is updated or removed. It also writes `HKCU\Software\Classes\<scheme>`, with `URL
Protocol` and a `shell\open\command` that runs the forwarder in a hidden window. It never writes `HKLM` and never asks
for administrator rights. If an `ow:` handler that is not its own is already registered, it leaves it alone unless you
pass `-Force`. `-DryRun` prints what it would do and changes nothing. Uninstall removes the key (only when it is this
forwarder's) and the folder.

## What it will and won't pass on

- It passes only links in the install's scheme, at most 4096 characters long, made of the characters an address can
  hold. A link with a quote, a space or a backslash is refused before anything is sent or started, so it can never
  reach a command line.
- The config is never read from an argument, so an argument smuggled in beside the link cannot pick another config or
  another program to start.
- If a listener reads the link and refuses it (`refused unknown_type`, say), the forwarder stops there: no other
  listener and no player would read it either. A listener with nobody to take the link (`refused no_receiver`) and a
  port where nothing answers both pass the link on to the next.

The window is hidden, so the outcome of the last link is written to `last-run.txt` beside the config. Exit codes: 0
delivered, 1 the player started, 2 the link was refused, 3 nowhere to deliver it, 4 the config is unusable.

## The protocol

To write a listener or a sender of your own: connect to `<port>` on the loopback interface (127.0.0.1), write the link
as UTF-8 followed by `\n` (at most 4096 bytes before it), and read one line back: `ok`, or `refused <reason>`. The
listener closes the connection after answering. `OWLinkListener.try_send` is the GDScript sender.

**In Godot, the line must end in `\n`.** Unity's listener also takes a line that ends where the sender closes its
side. Godot's cannot: when Godot reads that a sender has closed, it closes its own end of the connection too, so
nothing could be answered after it. The Godot listener therefore never reads past what has arrived. A sender that
closes before its newline hears `refused no_line` at the timeout, if it is still reading, and nothing is handed on.
The forwarder, `try_send` and the Unity SDK's `TrySend` always end the line, so they are not affected.
