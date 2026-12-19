# PITWALL

PITWALL is a keyboard-driven application launcher for [Hyprland](https://hypr.land/) built with [Quickshell](https://quickshell.org/). Each app gets a car number and a driver on a monochrome map of Interlagos. Type a name to follow the closest match, then press **Enter** to launch it.

![PITWALL showing twelve cars on the Interlagos circuit, the search box, and the selected application](docs/launcher.webp)

*Offscreen preview with a sample application catalog.*

## Run it

Use a Linux Wayland session with Hyprland and Quickshell. You need `qs` on your `PATH`, Qt 6 SVG support, and a Quickshell build with the Hyprland, Wayland, MPRIS and UPower modules. For the intended typography, install Inter and IBM Plex Mono.

On Arch Linux, from an existing Hyprland session:

```sh
sudo pacman -S --needed git quickshell qt6-svg inter-font ttf-ibm-plex
```

Clone into a **new** Quickshell configuration directory. The repository includes the rendered track and car artwork.

```sh
git clone https://github.com/0xnarasimha/pitwall.git \
  "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/pitwall"
qs -n -c pitwall -d
qs -c pitwall ipc call launcher open
```

PITWALL starts hidden. Press **Esc** to dismiss it. The process stays running for the next shortcut.

If you already have a top-level `quickshell/shell.qml`, Quickshell may skip named configurations. Use `-p` in place of `-c pitwall` for both startup and IPC:

```sh
pitwall="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/pitwall"
qs -n -p "$pitwall" -d
qs -p "$pitwall" ipc call launcher toggle
```

## Hyprland shortcuts

For Hyprland's Lua configuration, add these lines to `hyprland.lua`:

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -n -c pitwall")
end)
hl.bind("SUPER + Space", hl.dsp.global("pitwall:launcher"))
```

For the older `hyprland.conf` syntax:

```ini
exec-once = qs -n -c pitwall
bind = SUPER, SPACE, global, pitwall:launcher
```

Choose one startup method. If a user service starts PITWALL, keep just the binding. Remove any existing launcher binding on the same keys. You can check registration with `hyprctl globalshortcuts` or use IPC from a script:

```sh
qs -c pitwall ipc call launcher toggle
qs -c pitwall ipc call launcher isOpen
qs -c pitwall ipc call launcher close
```

## Controls

| Input | Action |
| --- | --- |
| Type | Search names, aliases, keywords and desktop entry descriptions |
| **↑ / ↓** or scroll | Move through matches or desktop actions |
| **Page Up / Page Down** | Move 12 places through the results |
| **Enter** | Launch the selected app or run its selected action |
| **Tab / Shift+Tab** | Toggle the app's desktop actions, such as opening a new window |
| **Alt+1** through **Alt+8** | Launch one of the first eight entries on the current page |
| **Ctrl+P** | Pin or unpin the selected app |
| **Ctrl+scroll** / **Ctrl+0** | Rotate the circuit / reset the camera |
| **Esc** | Close the launcher, or return from the lyrics view |

Click a car to launch its app. In the circuit overview, click a window thumbnail to focus that window. Without a query, pinned apps come first, followed by launch frequency and name.

## Desktop integration

- **Media:** Use an MPRIS player for track details and transport controls. Click the media card to open lyrics. **Space** toggles playback and **← / →** seek five seconds when the player supports it. For the spectrum display, install `cava` with PulseAudio or PipeWire's PulseAudio compatibility service.
- **Lyrics:** Opening the lyrics view sends the track title, artist and, when available, album and duration to [LRCLIB](https://lrclib.net/). To disable lookups, set `PITWALL_NO_LYRICS=1` in the environment that starts PITWALL.
- **System:** CPU and memory readings come from `/proc`. Battery readings require UPower and a laptop battery. Window previews use Wayland screencopy on the focused Hyprland display.
- **Settings:** The footer link and **Shift+→** with an empty query call the separate `x-shell` configuration's `deck open pitwall:settings` IPC endpoint. Without it, you can still use the launcher. The settings shortcut will report “Desktop view unavailable”.

## Configuration and local data

Edit [Theme.qml](config/Theme.qml) for the shared palette and [Dimensions.qml](config/Dimensions.qml) for the 1920 × 1080 canvas and screen scaling. The overlay uses the `pitwall-launcher` layer namespace for compositor rules. Set audio sampling options in [pit-radio.conf](config/pit-radio.conf).

For Compose keys, [shell.qml](shell.qml) sets `LC_CTYPE=C.UTF-8` inside PITWALL. If you use a locale-specific Compose table, replace that value with your installed UTF-8 locale and restart PITWALL.

PITWALL saves application IDs, car numbers, pins, aliases and launch counts in `$XDG_STATE_HOME/pitwall/usage.json` (default: `~/.local/state/pitwall/usage.json`). Stop the launcher before editing or backing up that file. If you see a storage warning, check the file's format and permissions. You can still launch apps during that session.

## Development

Run these checks from the repository root with Python 3, Qt 6 Quick Test, `qs` and `dbus-run-session` on your system. On Arch, use `/usr/lib/qt6/bin/qmltestrunner` if `qmltestrunner` points to Qt 5.

```sh
python3 -m unittest discover -s tests
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  /usr/lib/qt6/bin/qmltestrunner -input tests
python3 tools/validate_geometry.py
python3 tools/capture.py
```

The capture tool renders 12 frames into `review/` with a temporary application catalog and private D-Bus session. Run `python3 tools/bench.py` for the longer open/close, search and animation checks.

## Circuit credits

The centerline comes from Tomislav Bacinger's [f1-circuits](https://github.com/bacinger/f1-circuits) under its [MIT license](assets/circuits/interlagos/LICENSE.md). The surrounding roads, buildings and terrain are schematic illustrations. See [circuit sources and regeneration steps](assets/circuits/interlagos/SOURCES.md) for the pinned GeoJSON and artwork tools.
