# homm2-modern

Fixes, music and network play for **Heroes of Might and Magic II** (GOG,
`HEROES2W.EXE`) on modern Windows. This repo is the index: each component
lives in its own repository, linked here as a git submodule, under that
component's license.

```
git clone --recurse-submodules https://github.com/moranms/homm2-modern.git
```

## Components

| Folder | What it is | Upstream | License |
|---|---|---|---|
| [`cnc-ddraw/`](cnc-ddraw) | Fork of cnc-ddraw, branch `heroes2-hack`: runs the game's full-screen mode in a window or full screen, scaled, and fixes the colour cursor disappearing and the adventure-map border being overwritten (`heroes2_hack=true`) | [FunkyFr3sh/cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) | MIT (FunkyFr3sh) |
| [`wing32/`](wing32) | The `wing/` folder of DxWnd.reloaded, split out unchanged: a `wing32.dll` that maps WinG onto plain GDI. The game needs it to run | [DxWnd/DxWnd.reloaded](https://github.com/DxWnd/DxWnd.reloaded) (`wing/`) | LGPL-2.1+ (Wine's WinG, Dmitry Timoshkov) |
| [`ogg-winmm/`](ogg-winmm) | Fork of ogg-winmm, branch `homm2`: a `winmm.dll` that plays the game's CD music from `.ogg` files. Adds Visual Studio and GCC builds, CD position fixes, and optional per-track resume, so the castle music continues where it stopped | [ayuanx/ogg-winmm](https://github.com/ayuanx/ogg-winmm) | GPL-2.0 (libogg, libvorbis: BSD-style) |
| [`dpwebsp/`](dpwebsp) | New: a DirectPlay service provider that brings back DirectPlay's game search over a normal LAN (find and join games without typing the host's IP), plus `dpproxy` (a DirectPlay proxy with the in-game connection list, game list and host-left handling) and `dptest` | — | MIT |

Each component's README has more detail. [`settings/`](settings) holds the
recommended `ddraw.ini` and `winmm.ini` (see "Settings" below).

## Build

`build.ps1` builds all four, with Visual Studio or with a free compiler:

```
powershell -ExecutionPolicy Bypass -File build.ps1
```

| Option | Meaning |
|---|---|
| `-Compiler auto` | default: Visual Studio if it is installed (with "Desktop development with C++"), otherwise GCC |
| `-Compiler msvc` | Visual Studio 2022 or later |
| `-Compiler gcc` | [w64devkit](https://github.com/skeeto/w64devkit) 2.11.0 (GCC, free and open source). Downloaded once (about 60 MB) into `.tools\`, checked against its SHA-256, and used from there; nothing is installed |
| `-Configuration Release` or `Debug` | default Release |

The result is in `out\<compiler>-<configuration>\`: everything for the game
folder (the DLLs and the recommended ini files), plus `dptest.exe`, a
`licenses\` folder and `SOURCES.txt` (the source commit of each component).
Visual Studio users can also open each component's own solution
(`cnc-ddraw.sln`, `ogg-winmm.sln`, `dpwebsp.sln`); GCC users can run each
component's Makefile from the w64devkit shell.

## Install

Copy into the game folder (e.g. `C:\GOG Games\HoMM 2 Gold`), on every PC:

1. **WinG:** `wing32.dll`.
2. **Display:** `ddraw.dll` and `ddraw.ini`.
3. **Music:** `winmm.dll` and `winmm.ini`. The GOG version already has the
   music as `.ogg` files in its `MUSIC` folder, and its own `winmm.dll`:
   back that up first, then replace it.
4. **Network:** `dpwebsp.dll`, `dpwebsp.ini`, `dplayx.dll` and `dplay.dll`,
   then register the provider as described in `dpwebsp/README.md`.

## Settings

### Run HoMM2 in its full-screen mode

The game has a window mode of its own, but it doesn't use DirectDraw there,
so **cnc-ddraw, and all of its fixes, only take effect when HoMM2 runs in
full-screen mode.** In its own window mode, press **F4**: the game switches
to full-screen mode, cnc-ddraw takes over the display, and from then on F4
belongs to cnc-ddraw. With the settings below, F4 then switches between
cnc-ddraw's window and full screen, and you never get back to the game's own
window mode. `ddraw.ini` decides the window or full-screen look, the scaling,
and the other options.

### `ddraw.ini` (cnc-ddraw)

The recommended file is [`settings/ddraw.ini`](settings/ddraw.ini):

```ini
[ddraw]
renderer=direct3d9
windowed=true
fullscreen=false
nonexclusive=true
toggle_borderless=true

; choose ONE of these two pairs:
boxing=true
d3d9_filter=0
; maintas=true
; d3d9_filter=1

maxfps=-1
vsync=false
singlecpu=true

; Heroes of Might and Magic II
[HEROES2W]
adjmouse=true
game_handles_close=true
keytogglefullscreen2=0x73
heroes2_hack=true
```

| Setting | What it does |
|---|---|
| `keytogglefullscreen2=0x73` | once cnc-ddraw has the display, **F4** switches between its window and full screen (`0x73` is the F4 key code), the same key the game itself uses. Alt+Enter does the same |
| `toggle_borderless=true` | that switch goes to a borderless full-screen window rather than exclusive full screen, so Alt+Tab and other windows keep working |
| `windowed=true`, `fullscreen=false` | start in a window. For starting full screen (borderless): `fullscreen=true` with `windowed=true` |
| `renderer=direct3d9` | draw with Direct3D 9 |
| `nonexclusive=true` | no exclusive full-screen mode for Direct3D 9 |
| `boxing=true` with `d3d9_filter=0` | sharp pixels: scale by whole numbers only, with black borders, no smoothing. **Or** `maintas=true` with `d3d9_filter=1`: fill the window keeping the 4:3 shape, smoothed. Use one pair, not both |
| `maxfps=-1`, `vsync=false` | draw at the screen's refresh rate, without vsync's input lag |
| `singlecpu=true` | keep the game on one CPU core, which avoids freezes in old games |
| `adjmouse=true` (under `[HEROES2W]`) | scale the mouse speed with the window size |
| `game_handles_close=true` | closing the window goes through the game's own exit |
| `heroes2_hack=true` | the HoMM2 fixes in this fork: the colour cursor no longer disappears, and the adventure-map border is no longer overwritten while a hero moves |

cnc-ddraw has many more options; a new `ddraw.ini` that it creates itself
lists them all with explanations.

### `winmm.ini` (ogg-winmm)

The recommended file is [`settings/winmm.ini`](settings/winmm.ini). It is
ogg-winmm's own file with one change:

```ini
ResumeTracks = 5-10
ResumeTimeout = 0
```

HoMM2 restarts a castle's music from the beginning every time you enter the
castle. With this setting, tracks 5 to 10 (the castle themes) continue where
they stopped instead; a track that has played to its end starts over.
`ResumeTimeout` forgets a resume point after that many seconds (0 = never).
Leave `ResumeTracks` empty for the game's normal behaviour. The rest of the
file sets the music folder (`CDDAPath = Music`) and the CD, MIDI and sound
volumes.

### `dpwebsp.ini`

See `dpwebsp/README.md`; the defaults suit HoMM2.

## Game files

None of these repositories contain files, art, music or code from Heroes of
Might and Magic II. You need your own copy of the game. The HoMM2-specific
code calls into the game's EXE at known addresses for interoperability, and
checks the EXE before doing so. Heroes of Might and Magic is a trademark of
its owner; this project is not affiliated with or endorsed by them.

## License

The files in this repo (documentation, `settings/` and `build.ps1`) are
MIT-licensed, see `LICENSE`. Each submodule has its own license, listed
above.
