# Linux features

These run on any Linux OS (`@os linux`: `arch` and `steamos`).

## `font`
Installs the pinned JetBrainsMono Nerd Font to `~/.local/share/fonts`, unless it is already installed elsewhere. Webterm uses it ([Font](webterm.md#font)).

## `distrobox`
Creates an `arch` distrobox from `archlinux:latest` and enters it once to finish its setup. `--distrobox --reinstall` asks before deleting it, then recreates and enters it. On SteamOS, [`steamos_make` and `steamos_xclip`](steamos.md) copy tools out of it.

## `flatpak`
Installs the flathub apps in `FLATPAK_APPS` per-user, so no root is needed on a read-only rootfs. Needs a desktop session.

## `webterm`
Serves a shell in the browser on localhost, started on demand by systemd from user units it copies into `/etc/systemd/user` and enables for all users (with sudo), so they start from boot even with an encrypted home; see [Webterm](webterm.md) and [SteamOS setup](../one-time-installs/steamos-setup.md). Requires `link`.

## `login_services`
The shared base of the `login-*.service` systemd user units, which run a command from each login: [`tmux_restore`](#tmux_restore) and [`claude_remote_control`](claude.md#claude_remote_control) require it. It copies, with sudo, two files the units share:

 - `root/opt/dotfiles/bin/login-service`, which every unit's `ExecStart=` runs as `login-service <dir> <command> [<arg>...]`. It runs the command in `<dir>` from a login shell (`/bin/sh -l`), so `PATH` comes from `~/.profile` (linked by `link`) as in a terminal. While `<dir>` isn't there, as with an encrypted home that is still locked, or the command isn't on that `PATH` yet, it exits with an error, so the unit tries again.
 - `root/etc/systemd/user/login-.service.d/dotfiles.conf`, a drop-in that systemd applies to every unit whose name starts with `login-` (a unit's drop-ins include those named after each prefix of its name ending in `-`, since systemd 246). It runs them in `tmux.slice`, outside `app.slice`, so `light_sleep`'s light sleep doesn't freeze them, as with the tmux servers the `tmux` function starts there (a real suspend still pauses them, like everything else), and waits 30 s between retries.

Both are copied, not linked, since the units start before an encrypted home may be unlocked, and on SteamOS they are kept across updates. Each unit sets its own `Restart=`, which a shared drop-in would override, and its `[Install]` section, which drop-ins can't set. To add one, put `login-<name>.service` in `root/etc/systemd/user` with `ExecStart=/opt/dotfiles/bin/login-service <dir> <command>`, a `Restart=` and `WantedBy=default.target`, and install it from a feature that `@requires login_services` with `hook_units user`. Uninstalling `login_services` while such a unit is installed leaves the unit unable to start.

## `tmux_restore`
Restores your last saved tmux sessions (saved with tmux-resurrect's `prefix + C-s`) at each login. It links `home/.local/bin/tmux-restore` and copies `login-tmux-restore.service` into `/etc/systemd/user` (with sudo), enabled for every user, which runs it once from each login through `login_services`. `tmux-restore` does nothing if a tmux server is already running or nothing was saved; otherwise it starts a server, in a scope of its own in `tmux.slice` like the `tmux` function does, so it outlives the unit, and restores the newest non-empty save into it with `~/.tmux/resurrect/saferestore.sh last`, as `prefix + C-r` does: windows, layouts, pane contents, nvim sessions and Claude sessions (resumed with `claude --resume`). Then attach with `tmux attach`. Requires `link`, `tmux` (for tmux-resurrect) and `login_services`.

The feature doesn't run it: the restore happens at your next login, or run `tmux-restore` yourself. The unit isn't retried once it succeeded, so a server you stop later stays stopped. The restored panes start with the user manager's environment and `~/.profile`'s, not a terminal's: variables a graphical session or ssh sets later (`DISPLAY`, `SSH_AUTH_SOCK`) reach only the panes opened after you attach, through tmux's `update-environment`. Like any tmux server outside a login session, it stops when your systemd user manager does, when your last session ends, unless lingering is on (see [Webterm](webterm.md)). Logs: `journalctl --user -u login-tmux-restore.service`.

## `audio_output`
Copies `root/etc/wireplumber/wireplumber.conf.d/60-audio-output.conf` into `/etc` (with sudo), and keeps it across SteamOS updates. It takes effect from the next boot: the feature doesn't restart WirePlumber, since that drops the audio streams of running apps and some, like Celeste, never reopen them. The rule makes the speakers on the Cosmos 4K SE projector the default output over the laptop's built-in speakers, while Bluetooth headphones still win over both. It matches the projector by the name it reports over HDMI (`node.nick`), so it works on any HDMI port, and does nothing while the projector is off.

WirePlumber normally remembers the output you last chose, in `~/.local/state/wireplumber/default-nodes`. With an encrypted home it starts at boot, before the home is unlocked, can't read that file (`failed to create directory ... Required key not available` in its log), and falls back to the output with the highest `priority.session`: Bluetooth outputs get 1010, the built-in analog output about 1009 and HDMI outputs about 700. The rule sets the built-in analog outputs (`alsa_output.pci-*analog*`) to 1000 and the projector to 1005. Check with `wpctl status` (the default sink has a `*`) and `wpctl inspect <id> | grep priority`. The file is copied, not linked, since a link into the locked home couldn't be read at boot.
