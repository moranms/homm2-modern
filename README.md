# homm2-modern

Fixes and network play for **Heroes of Might and Magic II** (GOG, `HEROES2W.EXE`)
on modern Windows. This repo is the index: each component lives in its own
repository, linked here as a git submodule, under that component's license.

```
git clone --recurse-submodules https://github.com/moranms/homm2-modern.git
```

## Components

| Folder | What it is | Upstream | License |
|---|---|---|---|
| [`cnc-ddraw/`](cnc-ddraw) | Fork of cnc-ddraw, branch `heroes2-hack`: fixes the colour cursor disappearing and the adventure-map border being overwritten in a scaled window (`heroes2_hack=true`) | [FunkyFr3sh/cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) | MIT (FunkyFr3sh) |
| [`wing32/`](wing32) | The `wing/` folder of DxWnd.reloaded, split out unchanged: a `wing32.dll` that maps WinG onto plain GDI. The game needs it to run | [DxWnd/DxWnd.reloaded](https://github.com/DxWnd/DxWnd.reloaded) (`wing/`) | LGPL-2.1+ (Wine's WinG, Dmitry Timoshkov) |
| [`dpwebsp/`](dpwebsp) | New: a DirectPlay service provider that runs HoMM2's IPX game over a normal LAN, plus `dpproxy` (a DirectPlay proxy with the in-game connection list, game list and host-left handling) and `dptest` | — | MIT |

Each component's README has the build and install steps.

## Quick setup

1. **WinG:** build `wing32` (Release | Win32; Visual Studio upgrades the old
   project when you open it) and copy `wing32.dll` into the game folder.
2. **Display:** build `cnc-ddraw` (branch `heroes2-hack`), copy `ddraw.dll`
   into the game folder, and set `heroes2_hack=true` under `[HEROES2W]` in
   `ddraw.ini` (a newly created `ddraw.ini` has it already).
3. **Network:** build `dpwebsp` (x86), copy `dpwebsp.dll`, `dpwebsp.ini`, and
   `dplayx.dll` (also as `dplay.dll`) into the game folder, then register the
   provider as described in `dpwebsp/README.md`. Do this on every PC.

## Game files

None of these repositories contain files, art or code from Heroes of Might
and Magic II. You need your own copy of the game. The HoMM2-specific code
calls into the game's EXE at known addresses for interoperability, and checks
the EXE before doing so. Heroes of Might and Magic is a trademark of its
owner; this project is not affiliated with or endorsed by them.

## License

The files in this repo (documentation only) are MIT-licensed, see `LICENSE`.
Each submodule has its own license, listed above.
