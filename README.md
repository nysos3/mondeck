# mondeck

**Control your KDE Plasma 6 displays from shell buttons** — built for
[OpenDeck](https://github.com/nekename/OpenDeck) / Elgato Stream Deck style
macropads, which have no native monitor plugin.

`mondeck` is a single Bash script wrapping `kscreen-doctor`. It gives you
short, one-shot commands to toggle displays, toggle HDR, and switch between
extend and mirror — with compact, button-friendly output. It **auto-detects**
your layout (which display is primary, positions, resolution) and caches it, so
there's nothing to hardcode.

```
$ mondeck toggle HDMI-A-2
H2
OFF
```

## Features

- **Toggle a display** on/off (one command per display).
- **Toggle HDR** on/off per display (Plasma 6).
- **Extend** (side-by-side) and **Mirror** (clone) in one command each.
- **Auto-detection + caching** — primary/secondary output, positions, and a
  shared mode are read from the live config and cached under `$XDG_CACHE_HOME`.
  Nothing is hardcoded to one machine.
- **Primary stays put** — re-asserts your primary display's priority on every
  enable, working around KDE reassigning priority when an output is toggled.
- **Button-friendly output** — two short lines (`ID` + state), with dynamic
  short names (`HDMI-A-1` → `H1`, `DP-1` → `D1`).

## Requirements

| Dependency | Notes |
|------------|-------|
| KDE Plasma 6 | HDR verbs require Plasma 6. Toggle/extend/mirror also work on Plasma 5, but that's untested. |
| `kscreen-doctor` | Ships with KDE's libkscreen/kscreen. |
| `jq` | JSON parsing. |
| `bash` 4+ | Uses associative arrays. |

`mondeck` checks for `kscreen-doctor` and `jq` at startup and exits with a
clear message if either is missing.

## Install

```sh
git clone https://github.com/nysos3/mondeck.git
cd mondeck
./install.sh            # symlinks ./mondeck into ~/bin
# or: ./install.sh ~/.local/bin
```

`install.sh` symlinks the script into a bin directory (default `~/bin`), warns
if that directory isn't on your `PATH`, and checks dependencies.

**Manual install** (equivalent):

```sh
ln -s "$PWD/mondeck" ~/bin/mondeck
```

## Usage

```
mondeck toggle <OUTPUT>    toggle a display on/off      -> ID + ON/OFF
mondeck hdr    <OUTPUT>    toggle HDR on/off            -> ID + HDR/SDR
mondeck status <OUTPUT>    read state, no change        -> ID + ON/OFF
mondeck extend             side-by-side layout          -> EXTEND
mondeck mirror             clone primary + secondary    -> MIRROR
mondeck primary            re-assert primary priority   -> ID
mondeck reset-cache        clear cached values
```

`<OUTPUT>` is a `kscreen-doctor` output name. List them with `kscreen-doctor -o`
(e.g. `HDMI-A-1`, `HDMI-A-2`, `DP-1`).

## OpenDeck setup

Point each button at a `mondeck` command and enable OpenDeck's option to **use
the command's output as the button title**. Suggested layout:

| Button | Command |
|--------|---------|
| Screen 1 on/off | `mondeck toggle HDMI-A-1` |
| Screen 2 on/off | `mondeck toggle HDMI-A-2` |
| Screen 1 HDR | `mondeck hdr HDMI-A-1` |
| Screen 2 HDR | `mondeck hdr HDMI-A-2` |
| Extend | `mondeck extend` |
| Mirror | `mondeck mirror` |

The `toggle`/`hdr` commands **act, then print the resulting state**, so the
button label updates itself on each press — no separate status command needed.

> **PATH tip:** if a button does nothing, OpenDeck is likely launching commands
> in a shell that doesn't have `~/bin` on `PATH`. Use the absolute path in the
> button instead, e.g. `/home/you/bin/mondeck toggle HDMI-A-1`.

## How detection & caching work

On first use, `mondeck` reads values from the live display configuration and
caches them at `${XDG_CACHE_HOME:-~/.cache}/mondeck/config`:

| Key | Meaning | Detected from |
|-----|---------|---------------|
| `PRIMARY` | primary output | the enabled output at priority 1 |
| `SECONDARY` | the other output | the other connected output |
| `PRIMARY_POS` | primary position | its live `pos` |
| `SECONDARY_POS` | secondary position | its live `pos` (see below) |
| `MODE` | mirror resolution | highest mode both panels support, preferring primary's current |

Caching is **lazy and per-key**: each value is read and stored the first time it
can be read *reliably*, and reused afterward. A value that can't be trusted yet
is left uncached and retried on a later run — nothing gets a bad guess baked in.

In particular, `SECONDARY_POS` is captured only when the secondary is enabled
**and** not overlapping the primary. So pressing **extend** while currently
mirrored won't poison the cache with `0,0`; it falls back to placing the
secondary to the right of the primary for that press, and captures your real
offset once you're genuinely extended.

Run **`mondeck reset-cache`** to clear everything and re-detect — useful after
changing monitors, resolutions, or which display you want as primary.

### Editing detected values

You normally don't need to. If you want to override something, either
`reset-cache` and let it re-detect, or edit the cache file directly — it's plain
`KEY=VALUE` lines:

```
PRIMARY=HDMI-A-1
SECONDARY=HDMI-A-2
MODE=2560x1440@120
PRIMARY_POS=0,0
SECONDARY_POS=2560,957
```

## Behavior notes & limitations

- **Extend preserves each display's own mode** (it does not force a shared
  resolution), so mismatched monitors extend correctly. **Mirror forces a
  common mode**, which is required for a true clone.
- **Two-display extend/mirror.** With three or more outputs, the highest-priority
  non-primary output is used as the secondary.
- **Wayland/X11:** works under either; developed on Wayland.

## Troubleshooting

- **A button does nothing** → use the absolute path to `mondeck` (PATH isn't
  inherited by OpenDeck's shell). See the PATH tip above.
- **HDR toggle does nothing** → confirm you're on Plasma 6:
  `kscreen-doctor -j | jq '.outputs[0].hdr'` should print `true`/`false`, not
  `null`.
- **Primary keeps switching to the wrong monitor** → this is handled
  automatically on every toggle; you can also force it with `mondeck primary`.
- **First `extend` puts the second screen in the wrong spot** → `mondeck
  reset-cache`, arrange the displays how you like in KDE (or press extend once),
  then it will capture the correct offset.

## License

MIT — see [LICENSE](LICENSE).
