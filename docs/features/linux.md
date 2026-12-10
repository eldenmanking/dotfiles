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

## `audio_output`
Copies `root/etc/wireplumber/wireplumber.conf.d/60-audio-output.conf` into `/etc` (with sudo), and keeps it across SteamOS updates. It takes effect from the next boot: the feature doesn't restart WirePlumber, since that drops the audio streams of running apps and some, like Celeste, never reopen them. The rule makes the speakers on the Cosmos 4K SE projector the default output over the laptop's built-in speakers, while Bluetooth headphones still win over both. It matches the projector by the name it reports over HDMI (`node.nick`), so it works on any HDMI port, and does nothing while the projector is off.

WirePlumber normally remembers the output you last chose, in `~/.local/state/wireplumber/default-nodes`. With an encrypted home it starts at boot, before the home is unlocked, can't read that file (`failed to create directory ... Required key not available` in its log), and falls back to the output with the highest `priority.session`: Bluetooth outputs get 1010, the built-in analog output about 1009 and HDMI outputs about 700. The rule sets the built-in analog outputs (`alsa_output.pci-*analog*`) to 1000 and the projector to 1005. Check with `wpctl status` (the default sink has a `*`) and `wpctl inspect <id> | grep priority`. The file is copied, not linked, since a link into the locked home couldn't be read at boot.
