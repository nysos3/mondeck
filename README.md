# mondeck

**Control your KDE Plasma 6 displays from shell buttons** — built for
[OpenDeck](https://github.com/nekename/OpenDeck) / Elgato Stream Deck style
macropads, which have no native monitor plugin.

`mondeck` is a single Bash script wrapping `kscreen-doctor`. It gives you
short, one-shot commands to toggle displays, toggle HDR, and switch between
extend and mirror — with compact, button-friendly output. It **auto-detects**
your layout (which display is primary, positions, resolution) and caches it, so
there's nothing to hardcode.

Displays are addressed by **role** (`primary` / `secondary`), never by
connector name — because connector names like `HDMI-A-2` are unstable (see
[Stable display identity](#stable-display-identity)).

```
$ mondeck toggle secondary
H2
OFF
```

## Features

- **Toggle a display** on/off (one command per display).
- **Toggle HDR** on/off per display (Plasma 6).
- **Extend** (side-by-side) and **Mirror** (clone) in one command each.
- **Stable identity** — monitors are tracked by their EDID-based UUID, so roles
  survive connector-name changes across reboots and cable swaps.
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

Then, with your displays arranged the way you like, capture that layout as the
baseline:

```sh
mondeck init
```

This is optional — mondeck also detects values lazily on first use — but running
it up front means the first `extend` already knows your exact positions.

## Usage

```
mondeck toggle <TARGET>    toggle a display on/off      -> ID + ON/OFF
mondeck hdr    <TARGET>    toggle HDR on/off            -> ID + HDR/SDR
mondeck status <TARGET>    read state, no change        -> ID + ON/OFF
mondeck extend             side-by-side layout          -> EXTEND
mondeck mirror             clone primary + secondary    -> MIRROR
mondeck primary            re-assert primary priority   -> ID
mondeck init               capture the current layout into the cache
mondeck list               show outputs, UUIDs, roles
mondeck reset-cache        clear cached values
```

`<TARGET>` is a **role** — `primary` or `secondary` — or, for power use, a
literal `kscreen-doctor` output name (e.g. `HDMI-A-1`). Use `mondeck list` to
see the current outputs, their UUIDs, and which role each maps to:

```
$ mondeck list
OUTPUT     UUID                                   ROLE      ON   HDR
HDMI-A-1   7e232da2-6fba-4fec-a051-aecb1fba531e   primary   yes  on
HDMI-A-2   b2ed7531-97e0-4de8-b172-9e9b1f8e3310   secondary yes  off
```

## OpenDeck setup

Point each button at a `mondeck` command and enable OpenDeck's option to **use
the command's output as the button title**. Suggested layout:

| Button | Command |
|--------|---------|
| Screen 1 on/off | `mondeck toggle primary` |
| Screen 2 on/off | `mondeck toggle secondary` |
| Screen 1 HDR | `mondeck hdr primary` |
| Screen 2 HDR | `mondeck hdr secondary` |
| Extend | `mondeck extend` |
| Mirror | `mondeck mirror` |

Because the buttons use roles, not port names, they keep working even if your
connector names shuffle between boots.

The `toggle`/`hdr` commands **act, then print the resulting state**, so the
button label updates itself on each press — no separate status command needed.

> **PATH tip:** if a button does nothing, OpenDeck is likely launching commands
> in a shell that doesn't have `~/bin` on `PATH`. Use the absolute path in the
> button instead, e.g. `/home/you/bin/mondeck toggle primary`.

## Stable display identity

Connector names such as `HDMI-A-2` are **not stable**. The trailing index is
assigned by the kernel/driver at enumeration time and can change between boots,
GPU-driver updates, or cable/port swaps — your "secondary" can silently become
`HDMI-A-3` overnight.

KDE gives every connected monitor a **UUID derived from its EDID** (which
includes the panel's serial number, so even two identical monitors get distinct
UUIDs). This UUID is stable across connector renames. `mondeck` anchors the
`primary` and `secondary` roles to these UUIDs and resolves the current
connector name from the UUID on every run — so nothing you type or bind ever
contains a volatile port name.

The UUID isn't in `kscreen-doctor -j`; `mondeck` reads it from the header lines
of `kscreen-doctor -o`.

## How detection & caching work

On first use, `mondeck` reads values from the live display configuration and
caches them at `${XDG_CACHE_HOME:-~/.cache}/mondeck/config`:

| Key | Meaning | Detected from |
|-----|---------|---------------|
| `PRIMARY_ID` | primary monitor UUID | UUID of the enabled output at priority 1 |
| `SECONDARY_ID` | secondary monitor UUID | UUID of the other connected output |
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

Run **`mondeck init`** to (re)capture all values from the current layout in one
step, or **`mondeck reset-cache`** to clear everything and let it re-detect
lazily — both are useful after changing monitors, resolutions, or which display
you want as primary.

### Editing detected values

You normally don't need to. If you want to override something, either
`reset-cache` and let it re-detect, or edit the cache file directly — it's plain
`KEY=VALUE` lines (get the UUIDs from `mondeck list`):

```
PRIMARY_ID=7e232da2-6fba-4fec-a051-aecb1fba531e
SECONDARY_ID=b2ed7531-97e0-4de8-b172-9e9b1f8e3310
MODE=2560x1440@120
PRIMARY_POS=0,0
SECONDARY_POS=2560,957
```

To swap which physical monitor is "primary", swap the two `*_ID` values (or
`reset-cache` after setting the desired primary in KDE).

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
- **A connector got renamed (e.g. `HDMI-A-2` → `HDMI-A-3`)** → nothing to do;
  roles follow the monitor UUID. Confirm with `mondeck list`.

## License

MIT — see [LICENSE](LICENSE).
