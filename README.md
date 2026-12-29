# Passive Dogs v0.1.2-beta

![Three calm dogs in sunglasses next to the name Passive Dogs](images/banner.png)

**No dog dies. No dog bites.**

Passive Dogs is a small mod for story mode. Dogs can't be killed
and never attack, and that includes the dogs of gangs. Nothing else in the game changes.

> **Beta:** 0.1.2 has only had a short test in the game. See
> [What was tested](#what-was-tested). Back up your saves and your
> `mods` folder first.

## Features

- Dogs can't be killed
- Dogs never attack you or anyone else
- Calm dogs that stay put walk around their own spot (can be
  switched off). Dogs the game marks as mission dogs, which can be
  guard dogs too, stay where they are. This is new and has not been
  seen working in the game yet
- **F12** switches the mod on and off. Off puts the dogs back to
  normal
- Never reads or writes saves

## Requirements

- The game, build 1.0.2.1, story mode
- A launcher that loads mods
- [ViceHook 0.38.0](https://github.com/0x000NULL/vicehook/releases/tag/v0.38.0)
  by 0x000NULL. You need two files from
  `ViceHook-0.38.0-windows-x64.zip`:

| File in the zip | What it does | Where it goes |
|---|---|---|
| `bin\ViceHook.dll` | Lets mods talk to the game | your launcher's `mods` folder |
| `bin\ViceLua.asi` | Runs Lua mods like this one | your launcher's `mods` folder |

ViceHook is not included in this download. The mod was made and
tested with 0.38.0. No menu and no other mod is needed.

## Install

1. Close the game.
2. Put `ViceHook.dll` and `ViceLua.asi` in your launcher's `mods`
   folder. ViceHook's own `install.bat` can do this for you.
3. Download this mod: **Code > Download ZIP**, then extract it.
4. Copy its `scripts` folder into the same `mods` folder.
5. Start the game.

It should look like this:

```
mods/
  ViceHook.dll
  ViceLua.asi
  scripts/
    passive-dogs/
      main.lua
      manifest.ini
      config.ini
```

The `mods` folder is next to your launcher's program file in most
launchers. In Tequila it is next to `tequila.exe`, and mods must be
switched on in the launcher. For other launchers see
[ViceHook's list](https://github.com/0x000NULL/vicehook/blob/main/docs/wiki/launchers.md).

## Update

Close the game and copy the new `scripts` folder over the old one.
This replaces `config.ini`, so note your own settings first.

## Uninstall

Close the game and delete `mods/scripts/passive-dogs`. If no other
mod uses ViceHook, you can delete `ViceHook.dll` and `ViceLua.asi`
too.

## Settings

Open `mods/scripts/passive-dogs/config.ini` with Notepad. Changes
count from the next start of the game.

| Setting | Default | What it does |
|---|---|---|
| `enabled` | 1 | 1 = on when the game starts, 0 = off |
| `radius` | 80 | How far around you dogs are found, in metres (10 to 200) |
| `scan_ms` | 500 | Time between two looks, in milliseconds (100 to 5000) |
| `toggle_key` | F12 | Key that switches the mod on and off |
| `roam` | 1 | 0 = dogs stay as they are, 1 = calm dogs walk around, but not mission dogs, 2 = all dogs |
| `debug` | 0 | 1 = write more to `ViceHook.log` |

## Verify your files

Check a file in PowerShell and compare the result. Capital letters
don't matter.

```powershell
Get-FileHash ViceHook.dll -Algorithm SHA256
```

**ViceHook 0.38.0**

| File | SHA-256 | Checked against |
|---|---|---|
| `ViceHook-0.38.0-windows-x64.zip` | `9fbaefaf41d96b9007270a4aa0e3f0de3afb3123f1acea5e84a92ee502976bd4` | The `.sha256` file on ViceHook's release page |
| `ViceHook.dll` | `89b513c2fdaa6e4a1632a5340db2f8309a53c61a458447e35f874f2c0eb50ffa` | The list in ViceHook's own `install.ps1` |
| `ViceLua.asi` | `8621ca5ca61b006258cc7a80cfa6dffd202e87574f6a7ef7e064a1fd357e26e8` | Our own measurement, taken from the zip above. We found no hash from its maker for this file alone |

**Passive Dogs 0.1.2**

| File | SHA-256 |
|---|---|
| `main.lua` | `fabe66bc1674f11ec7f260566679d3d8a7db22e529fa4dcaa8b80d6edfa5239a` |
| `manifest.ini` | `3a25a386f8114f4821590c232f20b3db05ee5c0c32e43e1db62d189b14492e44` |
| `config.ini` | `4f2bbc03877bfc040a9c5ef784438302e1e0c8d7a5f032ea8423baa776feee8e` |

The `config.ini` hash is for the file as downloaded. It changes when
you change a setting. [SHA256SUMS.txt](SHA256SUMS.txt) lists the
other files too, and [hashes](hashes) keeps one list per version.
Every update is checked against these lists on GitHub.

## Good to know

- **FPS:** the mod's own script is light. But Tequila 0.8.1 turns off
  some of its CPU speedups as soon as any mod is loaded, so you may
  lose some FPS there. How much has not been measured yet.
- A mission may set its own rules for a dog. The mod sets its own
  again every few seconds.
- A resting dog may get up and walk. Use `roam = 0` if you don't
  want that.

## What was tested

In the game, version 0.1.2, Tequila 0.8.1, ViceHook 0.38.0, confirmed
by the player with a guard dog and gang dogs:

- they can't be killed
- they don't attack while the mod is on
- **F12** switches the mod without a stutter

Not confirmed yet:

- the walk for calm dogs. The game marks the tested dog as a mission
  dog, and `roam = 1` leaves those at their spot
- police dogs and dogs in missions
- other launchers and long play sessions

## Troubleshooting

- **Nothing happens:** open `ViceHook.log` in the `mods` folder. It
  should have a line with `v0.1.2 ready`. If not, check that both
  ViceHook files are there and that mods are on in your launcher.
- **F12 does something else too:** pick another `toggle_key`.

Reporting a bug? Include your Passive Dogs version, your launcher,
what you did and the log.

## Tests

The tests run in ViceHook's stand-in game, not in the real one.
You need Lua 5.4 and the `tools` folder from ViceHook's Lua template.
Put `tools` next to `scripts` and `tests`, then run:

```
lua tools/test.lua
```

Making a new version? See [RELEASING.md](RELEASING.md).

## License

GPL-3.0, see [LICENSE](LICENSE). Forks and modified versions are
welcome with credit: keep credit to **Whracing** as the original
creator, keep all copyright and license notices, and mark your
changes as yours.

## Credits

Passive Dogs was created by **Whracing**.

| Project | License | Used for |
|---|---|---|
| [ViceHook](https://github.com/0x000NULL/vicehook) and its ViceLua, by **0x000NULL** | MIT | Loads and runs the mod, and its test tool runs our tests. Not bundled |

### Contributors

- **Whracing**: creator, idea, in-game testing
- **Claude** (Anthropic): 0.1.2, code review, offline tests, docs
- **Muse** (Meta): the first versions of the script, publishing
