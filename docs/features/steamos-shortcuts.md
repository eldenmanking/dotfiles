# Gaming Mode shortcuts
The `--steamos_shortcuts` feature (on `steamos`) adds keyboard shortcuts to Gaming Mode that work on any keyboard, whatever has focus and even while Steam's UI is stuck:

| Shortcut | Mac layout | Does |
|---|---|---|
| **Print Screen** (the Framework 16's screenshot key), **Shift+Meta+4** | Cmd+Shift+4 (a Keychron in Mac mode sends it from its screenshot key) | save a screenshot |
| **Ctrl+Shift+Alt+Meta+R** | Ctrl+Shift+Option+Cmd+R | restart Gaming Mode |

Steam's own keyboard shortcuts (the main menu and quick access menu ones the `steam` feature sets, Ctrl+F11 and Ctrl+F12 for game recording) only work while Steam is responsive; Steam's screenshot shortcut, Steam + R1, needs a controller, and its F12 key only works while Steam's window has focus. Gaming Mode has no other place to bind a key to a command: gamescope has no keybinding config (its `Super+S` only works when nested in a window), and no hotkey daemon ships with SteamOS.

- `steamos-shortcuts` is linked into `~/.local/bin` by the feature; run it with no argument for its subcommands.
- `steamos-shortcuts watch` runs `evtest` (in the base image) on each keyboard in `/dev/input/by-id/*-event-kbd`, line-buffered into one `awk` that runs `steamos-shortcuts screenshot` or `steamos-shortcuts restart` on their shortcuts. `evtest` only reads and never grabs the devices, so games still get the keys, and logind gives the session's user access to them, so no `input` group is needed. With three keyboards it's 5 processes and about 14 MB, idle unless a key is pressed. It exits when a keyboard goes away, and systemd restarts it with the keyboards connected then.
- `steamos-shortcuts.service` runs the watch with `gamescope-session.target`, so only in Gaming Mode. `keyboard-rescan.path` watches `/dev/input/by-id` (systemd's inotify, so nothing polls) and starts `keyboard-rescan.service`, which waits 1 s for a new keyboard's links to settle and restarts the watch, so keyboards plugged in later are watched too.
- The units are copied into `/etc/systemd/user` and enabled with `systemctl --global enable` (with sudo), so the units and their links in `gamescope-session.target.wants` are all outside an encrypted home and the user manager sees them from boot. A `## feature steamos_shortcuts` subblock in the keep list `/etc/atomic-update.conf.d/dotfiles.conf` keeps them across SteamOS updates.

## Screenshots
`steamos-shortcuts screenshot` runs `gamescopectl screenshot <path>`; gamescope writes the PNG to `~/Pictures/Screenshots/<date>_<time>.png` itself, and the script waits for it (gamescopectl exits 0 even when it can't reach gamescope) and plays the freedesktop shutter sound. Run it by hand, e.g. over ssh, for one screenshot; an optional second argument picks gamescope's screenshot type (1, the focused app, the default; 2, with overlays; 3, every layer; 4, the screen buffer).

Screenshots land in `~/Pictures/Screenshots`, not in Steam's Media tab: Steam only imports screenshots it requested itself, and its client has no call to add one.

## Restarting Gaming Mode
The watch restarts Gaming Mode on **Ctrl+Shift+Alt+Meta+R** (Ctrl+Shift+Option+Cmd+R on a Keychron in Mac mode), for when Steam's UI is stuck, for example keyboard focus that keeps slipping back to a running app after switching Steam accounts, where restarting Steam alone isn't enough. It runs `steamos-shortcuts restart`, which is `systemctl --user restart --no-block gamescope-session.target`: systemd stops and starts gamescope, Xwayland, Steam and every other unit of the session within the same login (the login screen and `start-gamescope-session` are untouched), in a few seconds. Running games are closed. `--no-block` matters because the restart stops the watch's own service too. Fn can't be part of the shortcut: keyboards handle it in their firmware and never send it (neither the Framework 16's keyboard nor the Keychron reports a `KEY_FN`). Run `steamos-shortcuts restart` over ssh to do the same without a keyboard.

## Checking it
`--uninstall` stops the watch and removes the units, their links and the keep-list subblock, and keeps the screenshots. `journalctl --user -u steamos-shortcuts.service` shows the keyboards it watches, each screenshot and each restart.

To check hotplug on the Framework 16 without touching a cable, cut the power to the right USB-C PD controller (`0`, ports 0 and 1, where the Keychron receiver is plugged in) with the `framework_tool` the `orei_switch` feature installs, then restore it. The watch restarts without the receiver, then again with it (`watching ... Keychron ...`); `framework_tool --pd-info` shows each controller's enabled ports:

```sh
sudo /etc/dotfiles/bin/framework_tool --pd-disable 0
sudo /etc/dotfiles/bin/framework_tool --pd-enable 0
journalctl --user -u steamos-shortcuts.service -u keyboard-rescan.service -n 20
```
