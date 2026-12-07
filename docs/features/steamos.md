# SteamOS features

The `steamos` variant installs everything per-user, since the SteamOS root filesystem is read-only; its `neovim` feature, for example, downloads the release binary into `~/.local`. These features run only on `steamos` (`@os steamos`); the Linux features ([Linux](linux.md)) run there too, its desktop settings are [KDE features](kde.md), and its Framework 16 fixes are [Framework 16 features](framework16.md). For setting up SteamOS itself, see [SteamOS setup](../one-time-installs/steamos-setup.md).

## `steam`
Sets Game Mode settings such as the main menu and quick access hotkeys in each Steam user's `localconfig.vdf`, replacing only keys Steam already wrote and only while Steam is closed, since Steam rewrites that file on exit; add more to `STEAM_SETTINGS` in `install/features/steam.sh`.

## `steamgrid`
Optional (`--all` skips it). Copies the artwork in `dump/steamgrid` into every Steam user's `config/grid`, for the apps in `STEAMGRID_APPS` (`install/features/steamgrid.sh`, each an app id and a name; add an app by putting its `<appid>p.png` and `<appid>_hero.png` in `dump/steamgrid` and listing it). It copies whether or not the user has the shortcut yet: Steam shows the artwork once the shortcut exists. A file that differs from one already there replaces it, after the first copy of the old one is backed up under `.backup`. Steam reads the artwork when it starts, so restart it afterwards.

`dump/steamgrid` holds custom Steam artwork for the Chrome and Discord shortcuts, named by each shortcut's app id (`<appid>p.png` portrait capsule, `<appid>_hero.png` hero): `--steamgrid` (SteamOS, optional) copies them into each Steam user's `config/grid`, or copy them into `~/.steam/steam/userdata/<user id>/config/grid/` by hand, then restart Steam. A shortcut's app id depends on its name and executable, so check `shortcuts.vdf` or the file names Steam writes in that folder when you set artwork by hand, and rename these to match.

## `steamos_make`
Installs make to `~/.local/bin` by copying it out of the `arch` distrobox (created if missing, then kept), since the SteamOS rootfs is read-only. Requires `distrobox`.

## `steamos_xclip`
Installs xclip to `~/.local/bin` the same way, out of the `arch` distrobox. Needs a desktop session; requires `distrobox`.

## `steamos_shortcuts`
Keyboard shortcuts for Game Mode that work even while Steam is stuck: screenshots on Print Screen or Shift+Meta+4, and a Game Mode restart on Ctrl+Shift+Alt+Meta+R; see [Gaming Mode shortcuts](steamos-shortcuts.md). Requires `link`.

## `tailscale`
Optional (`--all` skips it). Puts the machine on your [Tailscale](https://tailscale.com) network (tailnet), so your other devices can ssh into it from any network, behind NAT or CGNAT, without opening a port. Each device keeps a WireGuard tunnel to the others: Tailscale's coordination server only hands out their public keys and addresses, the devices punch through NAT to reach each other directly, and Tailscale's DERP relays carry the (still encrypted) traffic when they can't. [Tailscale SSH](https://tailscale.com/kb/1193/tailscale-ssh) handles ssh itself: `tailscaled` answers port 22 on the machine's tailnet address and authenticates you by your tailnet identity, under your tailnet's access controls, so there are no keys or passwords to manage and no sshd to run.

```sh
~/dotfiles/install.sh --variant steamos --tailscale
ssh <user>@<machine name>            # from another device on the tailnet (MagicDNS name, or its 100.x.y.z address)
```

- **Binaries**: downloads Tailscale's static build (pinned, `TAILSCALE_VERSION` in `install/features/tailscale.sh`) from `pkgs.tailscale.com`, checks it against a pinned SHA-256 and installs `tailscale` and `tailscaled` into `/opt/tailscale` (with sudo), as Tailscale's own SteamOS installer does. SteamOS bind-mounts `/opt` from `/home/.steamos/offload/opt` (`opt.mount`), on the home partition but outside any user's encrypted home directory, so it is there at boot, before you log in, and updates leave it alone; the drop-in below makes `tailscaled` wait for it. `~/.local/bin/tailscale` links to the CLI; sudo's `secure_path` leaves that out, so run it as root by its full path, `sudo /opt/tailscale/tailscale`. To upgrade, bump the version and checksums (see Pinned downloads in `.claude/CLAUDE.md`) and rerun `--tailscale`, which replaces the binaries when `tailscaled --version` differs; Tailscale's own `tailscale update` doesn't know this layout, so the feature turns Tailscale's auto-updates off (see Login).
- **Service**: the same layout as Tailscale's own SteamOS installer ([deck-tailscale](https://github.com/tailscale-dev/deck-tailscale); Tailscale's `install.sh` refuses SteamOS and points there), which isn't run itself since it always takes the latest release, unchecked. `root/etc/systemd/system/tailscaled.service` and `root/etc/default/tailscaled` are upstream's, unchanged, from the pinned release's `systemd/`, and the drop-in `tailscaled.service.d/dotfiles.conf` only points them at `/opt/tailscale` instead of `/usr/sbin` and adds `RequiresMountsFor=/opt/tailscale`. When a download's copies differ from the repo's, the feature warns: copy them in when bumping the version. It copies all three into `/etc` (with sudo), enables the unit, and restarts it when any of them or the binaries changed. `PORT` and `FLAGS` in `/etc/default/tailscaled` set `tailscaled`'s port and extra flags. Its state (this machine's key and login) is in `/var/lib/tailscale`.
- **Login**: if `tailscaled` isn't logged in yet, runs `tailscale up --ssh --operator=$USER --qr`: open the URL it prints, or scan the QR code with a phone, and sign in. `--operator` lets you run `tailscale` commands without sudo. Then it turns Tailscale's auto-updates off with `tailscale set --auto-update=false`, since they would replace the pinned binaries: `tailscale up` neither takes that flag nor keeps it (it resets it to the tailnet's default). Once logged in, a rerun only runs `tailscale set --ssh --auto-update=false`.
- **SteamOS updates**: the default keep list keeps the unit, its drop-in and its link, and `/var` is never reset, and so is `/opt`, so a `## feature tailscale` subblock in `/etc/atomic-update.conf.d/dotfiles.conf` only names `/etc/default/tailscaled`.

Who may ssh in, and as which users, is set by the tailnet's access controls (the admin console's Access controls page). The default policy lets you into your own devices as any user but root, in `check` mode, which asks you to sign in again in the browser every 12 hours; change the rule's `action` to `accept` to skip that. For a machine left unattended, also turn off key expiry for it in the admin console, or it drops off the tailnet when its login expires (180 days by default). Rerunning `--tailscale` when the binaries or unit changed restarts `tailscaled`, which drops connections over Tailscale, so over Tailscale SSH run it in tmux, or from another connection. The machine is only reachable while awake: a suspend (or a light sleep, which freezes every user session) stops ssh. `--uninstall` stops and removes the unit, its drop-in and defaults, the binaries and the link, and asks before logging out and removing `/var/lib/tailscale`; kept, a reinstall comes back as the same machine.

## `steamos_arch_vm`
Optional (`--all` skips it), on the `desktop` profile. Creates a GNOME Boxes VM for trying out Arch installs; see [Arch install test VM](test-vms.md#arch-install-test-vm). Requires `flatpak`.

## `steamos_vm`
Optional (`--all` skips it), on the `desktop` profile. Creates a virt-manager VM running SteamOS, for trying out changes; see [SteamOS test VM](test-vms.md#steamos-test-vm). Requires `flatpak`.
