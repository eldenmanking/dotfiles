# Migrations
`install.sh` doesn't clean up after changes to the repo's layout: a feature only installs the current layout and
never removes what an older one left behind. When a change on `main` leaves stale files on machines that installed
an older version, it is listed here, oldest first, with the steps to fix it by hand.

## For agents
You are updating a machine whose `~/dotfiles` checkout was just pulled, or is about to be.

1. Find the commit the machine was on before the pull: `git -C ~/dotfiles reflog` (the entry before the latest
   `pull`/`merge`/`reset`), or `ORIG_HEAD` right after a pull. If you can't tell, treat it as older than every
   entry: each one has a check that is safe to run on any machine.
2. Resolve each entry's commit on `main`. Entries name the squash-merged PR, so look it up with
   `git -C ~/dotfiles log --oneline --grep='(#<number>)' origin/main` (the hash is given too, once known).
   An entry applies if its commit is not an ancestor of the old commit:
   `! git -C ~/dotfiles merge-base --is-ancestor <commit> <old commit>`.
3. Work through the entries that apply in order. For each step, run its **Check** first and skip the step if it
   finds nothing; only then run **Fix**, and confirm with **Verify**. Steps that run `sudo` or delete files: show
   the user what will change and ask first.
4. Report which steps you ran, skipped (and why), and anything that did not verify.

Don't add migration code to `install.sh` or the features for these; when a change needs one, add an entry here
instead (newest last) in the same shape. The `update-migrations` skill (`.claude/skills/update-migrations`) says when
an entry is needed, how to write one, and how to fill in its commit once it merges.

## Move clip and vis out of /usr/local/bin (079c1c2)
`clip` and `vis` moved from `root/usr/local/bin` to `home/.local/bin`, so `--link` now links them into
`~/.local/bin` and no longer into `/usr/local/bin`. Applies to machines that linked them into `/usr/local/bin` with
an earlier `install.sh` (or `light-install.sh --link-bin`).

### Old clip and vis links in /usr/local/bin (all)
- **Check:** `find /usr/local/bin -maxdepth 1 -type l \( -name clip -o -name vis \) -lname "$HOME/dotfiles/*" 2>/dev/null`
- **Fix:** run `~/dotfiles/install.sh --link` first (use your `--variant`), so `~/.local/bin/clip` and
  `~/.local/bin/vis` exist; then, after asking, `sudo rm` each link the check listed (only links, never regular
  files).
- **Verify:** the check prints nothing, and `command -v clip vis` finds both under `~/.local/bin`.

## Merge steamos-config into dotfiles (#18, 9e2f895)
The standalone steamos-config repo moved into `~/dotfiles/steamos`, and `home_units` started installing its files
under names after `dotfiles`. Applies to SteamOS machines that ran steamos-config's installer.

### Old home-units files in /etc
- **Check:** `ls -d /etc/steamos-config /etc/atomic-update.conf.d/steamos-config.conf /etc/atomic-update.conf.d/home-units.conf 2>/dev/null`
- **Fix:** run `~/dotfiles/install.sh --variant steamos --home_units` first, so the new files are in place, then
  `sudo rm -f /etc/steamos-config/home-units-start /etc/atomic-update.conf.d/steamos-config.conf /etc/atomic-update.conf.d/home-units.conf`
  and `sudo rmdir /etc/steamos-config`.
- **Verify:** the check prints nothing, and `systemctl --user cat home-units.service` shows `ExecStart=/etc/dotfiles/home-units-start`.

### Old webterm units
- **Check:** `grep -l steamos-config ~/.config/systemd/user/webterm*.service 2>/dev/null`
- **Fix:** `~/dotfiles/install.sh --variant steamos --link --webterm`. Once the check prints nothing, a leftover
  standalone checkout (e.g. `~/steamos-config`) can be deleted, after asking the user.
- **Verify:** the check prints nothing and the URL `--webterm` prints answers.

## Move steamos/ into home/ and root/ (#46, ac0512a)
webterm's scripts, page and units moved from `steamos/` into `home/` (ttyd now downloads to `~/.local/bin/ttyd`),
home-units and hdmi-audio-fix files moved under `root/etc/`, and `LINK_ARCH_DESKTOP_PATHS` stopped linking `root/etc`
and `root/usr` as whole directories.

### webterm units still point into steamos/ (steamos)
- **Check:** `grep -l 'dotfiles/steamos' ~/.config/systemd/user/webterm*.service 2>/dev/null`
- **Fix:** `~/dotfiles/install.sh --variant steamos --link --webterm` (`--link` first: the units now run the scripts
  it links into `~/.local/bin`).
- **Verify:** the check prints nothing, `~/.local/bin/ttyd` exists, and the URL `--webterm` prints answers.

### Old ttyd download in the checkout (steamos)
Once `steamos/.gitignore` is gone, git shows the old download as untracked.
- **Check:** `git -C ~/dotfiles status --short --ignored -- steamos`
- **Fix:** only after the step above verified, `rm -rf ~/dotfiles/steamos` if the check lists nothing but
  `steamos/bin/ttyd` and `__pycache__` directories; otherwise show the user what else is there and ask.
- **Verify:** the check prints nothing.

### Links into /etc that are now copied, or no longer linked (arch)
`root/etc` used to be linked as a whole, which also linked files their features copy instead (the udev rule and the
tmpfiles config).
- **Check:** `sudo find /etc /usr/local /usr/share/kbd -type l -lname "$HOME/dotfiles/root/*"`, then compare each
  link with `LINK_ARCH_DESKTOP_PATHS` in `~/dotfiles/install/features/link.sh`: a link whose repo path is not listed
  there is stale.
- **Fix:** on a Framework 16, `~/dotfiles/install.sh --variant arch --udev --tmpfiles`, which replaces those links
  with copies. Otherwise, after asking, `sudo rm` each stale link (only links, never regular files), then
  `sudo udevadm control --reload` if a udev rule was removed.
- **Verify:** rerunning the check lists only paths in `LINK_ARCH_DESKTOP_PATHS`.

## Stop installing atomic-update.conf.d/orei-switch.conf (61396a2)
The `orei_switch` feature no longer copies its own `/etc/atomic-update.conf.d/orei-switch.conf` (a copy, not a
link); its keep list is now part of `/etc/atomic-update.conf.d/dotfiles.conf`, written by
`keep_across_steamos_updates`. Applies to SteamOS machines that ran `--orei_switch` before the change.

### Old orei-switch keep list (steamos)
The old file keeps `/etc/dotfiles/orei-switch/**` across SteamOS updates, a directory that no longer exists after
the move to `/etc/dotfiles/bin` (see #62).
- **Check:** `ls /etc/atomic-update.conf.d/orei-switch.conf 2>/dev/null`
- **Fix:** run `~/dotfiles/install.sh --variant steamos --orei_switch` first, so `dotfiles.conf` has the new keep
  list; then, after asking, `sudo rm /etc/atomic-update.conf.d/orei-switch.conf`.
- **Verify:** the check prints nothing, and `grep -c orei-switch /etc/atomic-update.conf.d/dotfiles.conf` is nonzero.

## Install webterm's units into /etc/systemd/user (#51, 21beb51)
webterm's units moved from `home/.config/systemd/user` to `root/etc/systemd/user`, and `--webterm` now copies them
into `/etc/systemd/user` (with sudo), so `home-units-start` can start them after an encrypted home is unlocked
without a `daemon-reload`.

### Old webterm units in the home (steamos)
Units in `~/.config/systemd/user` override the ones in `/etc/systemd/user`, so the old copies must go.
- **Check:** `ls ~/.config/systemd/user/webterm.socket ~/.config/systemd/user/webterm.service ~/.config/systemd/user/webterm-ttyd.service 2>/dev/null`
- **Fix:** `systemctl --user disable webterm.socket`, then
  `rm -f ~/.config/systemd/user/webterm.socket ~/.config/systemd/user/webterm.service ~/.config/systemd/user/webterm-ttyd.service`,
  then `~/dotfiles/install.sh --variant steamos --link --webterm --home_units` (`--home_units` reinstalls the
  `home-units-start` that no longer reloads).
- **Verify:** the check prints nothing, `systemctl --user cat webterm.socket` starts with
  `# /etc/systemd/user/webterm.socket`, `readlink ~/.config/systemd/user/sockets.target.wants/webterm.socket` is
  `/etc/systemd/user/webterm.socket`, and the URL `--webterm` prints answers.

## Use the eldenmanking/tmux-resurrect fork (#58, 4a5e0b5)
`.tmux.conf` now installs tmux-resurrect from the eldenmanking fork, which keeps panes with an empty title from
restoring in the wrong directory. tpm skips plugins whose directory exists, so machines that installed the upstream
plugin keep it, and tpm updates keep pulling from upstream.

### tmux-resurrect still cloned from upstream (all)
- **Check:** `git -C ~/.tmux/plugins/tmux-resurrect remote get-url origin 2>/dev/null | grep -v eldenmanking`
- **Fix:** if `git -C ~/.tmux/plugins/tmux-resurrect status --short` lists anything but
  `strategies/nvim_obsession.sh` (linked by `.tmux.conf`), show the user and ask first. Then
  `git -C ~/.tmux/plugins/tmux-resurrect remote set-url origin https://github.com/eldenmanking/tmux-resurrect`,
  `git -C ~/.tmux/plugins/tmux-resurrect fetch origin` and
  `git -C ~/.tmux/plugins/tmux-resurrect reset --hard origin/master`.
- **Verify:** the check prints nothing, and `grep -c '\\037' ~/.tmux/plugins/tmux-resurrect/scripts/restore.sh`
  prints a nonzero count.

## Remove auto-suspend (#60, 91fa967)
The auto-suspend timer, its service and `auto-suspend` script are gone: `--link` no longer links them and
`--services` now only enables bluetooth. Applies to arch machines that ran `--link --services`.

### Leftover auto-suspend links (arch)
- **Check:** `ls -l /etc/systemd/system/auto-suspend.service /etc/systemd/system/auto-suspend.timer /usr/local/bin/auto-suspend 2>/dev/null`
- **Fix:** after asking, `sudo systemctl disable --now auto-suspend.timer`, then remove each path the check listed
  with `sudo rm` if it is a symlink into `~/dotfiles` (only links, never regular files), then
  `sudo systemctl daemon-reload`.
- **Verify:** the check prints nothing and `systemctl list-timers --all | grep auto-suspend` prints nothing.

## Enable webterm globally and remove home_units (#62, 80a4e5a)
`--webterm` now enables its units for all users (`systemctl --global enable`), so their enable links are in
`/etc/systemd/user` with the units and start from boot even with an encrypted home. The `home_units` feature, which
started units enabled in the home once dirlock unlocked it, is gone. Applies to SteamOS machines that ran
`--webterm` or `--home_units`.

### Old home-units files in /etc (steamos)
- **Check:** `ls /etc/systemd/user/home-units.service /etc/systemd/user/default.target.wants/home-units.service /etc/dotfiles/home-units-start 2>/dev/null; grep -x '## feature home_units' /etc/atomic-update.conf.d/dotfiles.conf 2>/dev/null`
- **Fix:** after asking, `sudo systemctl --global disable home-units.service`, then
  `sudo rm -f /etc/systemd/user/home-units.service /etc/dotfiles/home-units-start` and
  `sudo sed -i '/^## feature home_units$/,/^$/d' /etc/atomic-update.conf.d/dotfiles.conf`.
- **Verify:** the check prints nothing, and `ls /etc/dotfiles` still lists `orei-switch` if `--orei_switch` ran.

### webterm still enabled per user (steamos)
- **Check:** `ls ~/.config/systemd/user/sockets.target.wants/webterm.socket 2>/dev/null`
- **Fix:** if it is a symlink, `rm ~/.config/systemd/user/sockets.target.wants/webterm.socket`, then
  `~/dotfiles/install.sh --variant steamos --webterm`.
- **Verify:** the check prints nothing, `readlink /etc/systemd/user/sockets.target.wants/webterm.socket` is
  `/etc/systemd/user/webterm.socket`, and after a reboot the URL `--webterm` prints answers once you log in.

## Move service scripts into /etc/dotfiles/bin (#62, 80a4e5a)
The scripts and binaries that system units and the login screen run moved into `/etc/dotfiles/bin`:
`/etc/dotfiles/orei-switch/orei-switch.sh` is now `/etc/dotfiles/bin/orei-switch`, and `framework_tool` and
`sddm-xsetup` moved beside it. The units and the SDDM config point at the new paths.

### Old orei-switch directory (framework16)
- **Check:** `ls -d /etc/dotfiles/orei-switch 2>/dev/null`
- **Fix:** `~/dotfiles/install.sh --variant steamos --orei_switch` first, so the new files and units are in place;
  once `systemctl cat orei-switch.service` shows `ExecStart=/etc/dotfiles/bin/orei-switch sleep`, after asking,
  `sudo rm -rf /etc/dotfiles/orei-switch`.
- **Verify:** the check prints nothing, `/etc/dotfiles/bin/framework_tool --version` runs, and
  `grep DisplayCommand /etc/sddm.conf.d/orei-switch.conf` shows `/etc/dotfiles/bin/sddm-xsetup`.

## Move webterm to port 7681 (#79, 04c39e5)
`webterm.socket` listens on `127.0.0.1:7681` instead of `127.0.0.1:3000`, which dev servers often take. Applies to
machines that ran `--webterm` (steamos).

### webterm still on port 3000 (steamos)
- **Check:** `grep -x 'ListenStream=127.0.0.1:3000' /etc/systemd/user/webterm.socket 2>/dev/null; systemctl --user show -p Listen webterm.socket 2>/dev/null | grep ':3000'`
- **Fix:** `~/dotfiles/install.sh --variant steamos --webterm`, which copies the new socket unit and restarts it.
  Then tell the user to replace their bookmark with the URL it prints (`http://localhost:7681/<token>/`).
- **Verify:** the check prints nothing, and the URL `--webterm` prints answers.

## Copy boot-time files instead of linking them (#101, 2cc6a47)
`root/etc/logid.cfg`, `root/etc/modprobe.d/hid_apple.conf`, `root/etc/vconsole.conf` and
`root/usr/share/kbd/keymaps/us-caps.map` are now copied by `--logiops` and the new `--console` instead of linked, since
the kernel, initramfs and `logid.service` read them before an encrypted home is unlocked. `~/.config/sh`, `~/.config/zsh`
and `~/.config/git` are no longer linked either: nothing read them from there. Affects arch.

### Links into the checkout left in /etc and /usr (arch)
- **Check:** `sudo find /etc /usr/share/kbd -type l -lname "$HOME/dotfiles/root/*"`, which lists the four files above
  while they are still links.
- **Fix:** `~/dotfiles/install.sh --variant arch --logiops --console`, which replaces each link with a copy (`--logiops`
  also restarts `logid.service` if the copy differs). A `/etc/vconsole.conf` that was a link becomes a copy of the
  repo's; a regular one (e.g. from the Arch installer) is left as it is.
- **Verify:** the check prints nothing for those paths.

### Dead links in ~/.config (arch)
- **Check:** `find ~/.config/sh ~/.config/zsh ~/.config/git -type l -lname "$HOME/dotfiles/*" 2>/dev/null`
- **Fix:** after asking the user, `rm` the listed links (only links, never regular files), then `rmdir` any of those
  directories that is now empty.
- **Verify:** the check prints nothing; new shells still start, since the startup files source the checkout directly.

## Claude skills and scripts links from older layouts (#106, f53c168)
The `claude` feature no longer replaces an old directory-level symlink at `~/.claude/scripts` or `~/.claude/skills`,
and no longer removes broken links into `~/dotfiles/.claude/` or `~/.claude/commands`. Applies to machines that
linked those directories to a tools repo, or from `~/dotfiles/.claude`, before per-entry links.

### Directory symlinks in ~/.claude
- **Check:** `find ~/.claude/scripts ~/.claude/skills -maxdepth 0 -type l 2>/dev/null`
- **Fix:** `rm` each path the check printed (they are symlinks; this removes only the link), then
  `~/dotfiles/install.sh --claude`.
- **Verify:** the check prints nothing and `~/.claude/skills` is a real directory of per-entry links.

### Broken links into dotfiles/.claude
- **Check:** `find ~/.claude/scripts ~/.claude/skills ~/.claude/commands -maxdepth 1 -xtype l -lname "$HOME/dotfiles/.claude/*" 2>/dev/null`
- **Fix:** `rm` each link the check printed.
- **Verify:** the check prints nothing.

## Light sleep freezes only the graphical session; webterm gets its own slice (#118, 7a9d2e1)
`light-sleep` now freezes only the graphical session (its scope and the units in the user's `app.slice`,
`session.slice` and `background.slice`) instead of all of `user.slice`, and webterm's services run in their own
`webterm.slice` so they keep running. Machines that installed webterm before still have its units in `app.slice`, and a
tmux server started from webterm then stays in the old `app.slice/webterm-ttyd.service` cgroup even after the units
move, so a light sleep would still freeze it and every shell in it. Affects steamos and arch with webterm; the frozen
tmux matters only with `light_sleep` (steamos, framework16).

### webterm's units still in app.slice (steamos, arch)
- **Check:** `systemctl --user show -p Slice --value webterm-ttyd.service 2>/dev/null | grep -x app.slice`
- **Fix:** `~/dotfiles/install.sh --variant <steamos|arch> --webterm`, which copies the new units and restarts ttyd
  (open webterm tabs reconnect). Ask the user first if a tmux server runs inside `webterm-ttyd.service` (the check
  below prints it): tmux 3.7 makes every pane `PartOf=` the server's unit, so the restart ends all its panes, and with
  them any work running there.
- **Verify:** the check prints nothing, and the command prints `webterm.slice` without the `grep`.

### tmux server from webterm left in app.slice (steamos, framework16)
- **Check:** `for p in $(pgrep -x 'tmux: server'); do grep -H 'app.slice/webterm-ttyd.service' /proc/$p/cgroup; done 2>/dev/null`
- **Fix:** after the step above, ask the user, since it ends every tmux session: from a shell outside that tmux
  (a new webterm tab is fine once the step above ran), `tmux kill-server`, then start tmux again; or reboot. A tmux
  started from a Desktop Mode terminal is in `app.slice` by design and freezes with the session.
- **Verify:** the check prints nothing; a new tmux from webterm shows `webterm.slice` in `/proc/<pid>/cgroup`.

## Light sleep suspends for real once its reason is gone (#124, c24702b)
A light sleep now ends in a real suspend when a power supply change leaves no reason for it (the charger unplugged with
no eGPU attached). In the `steamos_vm` VM that suspend must stay a no-op, since the guest's GPU doesn't survive one, so
the VM's `systemd-suspend.service` drop-in now runs `light-sleep` with `LIGHT_SLEEP_SUSPEND=true`. VMs installed before
have the old drop-in, and unplugging their fake charger (`steamos-vm power battery`) during a light sleep would really
suspend the guest, hanging what uses the GPU. Affects the `steamos_vm` VM only, with `light_sleep` installed in it.

### VM suspend drop-in without LIGHT_SLEEP_SUSPEND (steamos, steamos_vm)
- **Check:** `steamos-vm run 'grep -L LIGHT_SLEEP_SUSPEND /etc/systemd/system/systemd-suspend.service.d/zz-steamos-vm.conf 2>/dev/null'`
  (on the host, with the VM running)
- **Fix:** either `~/dotfiles/install.sh --reinstall --steamos_vm`, which erases the VM after asking (ask the user
  first), or edit the drop-in in place:
  `steamos-vm run --root 'sed -i "s|then exec /etc/dotfiles/bin/light-sleep|then LIGHT_SLEEP_SUSPEND=true exec /etc/dotfiles/bin/light-sleep|" /etc/systemd/system/systemd-suspend.service.d/zz-steamos-vm.conf && systemctl daemon-reload'`.
  The drop-in is in `/etc` of the running A/B slot, so repeat it after a slot switch.

## Move system files from /etc/dotfiles to /opt/dotfiles (#121, 0712029)
The scripts, `framework_tool` and the steamos-manager device file that system units, the login screen and boot use
moved from `/etc/dotfiles` to `/opt/dotfiles`, which SteamOS keeps across updates without a keep list (it bind-mounts
`/opt` from `/home/.steamos/offload/opt`, outside the dirlock-encrypted `/home/deck`). The units, the light-sleep and
vpower drop-ins and the SDDM config point at the new paths, and the keep list no longer names those files. Applies to
Framework 16 machines that ran `--orei_switch`, `--light_sleep`, `--quiet_slow_charger` or `--charge_limit` (steamos).

### Old copies in /etc/dotfiles (steamos)
- **Check:** `ls -d /etc/dotfiles 2>/dev/null`
- **Fix:** rerun each of those features the machine has, so the new files, units and SDDM config are in place, e.g.
  `~/dotfiles/install.sh --variant steamos --machine framework16 --orei_switch --light_sleep --quiet_slow_charger --charge_limit`.
  Once `grep -rl /etc/dotfiles /etc/systemd/system /etc/sddm.conf.d 2>/dev/null` prints nothing, after asking,
  `sudo rm -rf /etc/dotfiles`.
- **Verify:** the check prints nothing, `/opt/dotfiles/bin/framework_tool --version` runs (if `--orei_switch` ran),
  `systemctl status orei-switch-boot.service vpower-filter.service --no-pager` shows no missing-file errors, and
  `findmnt /usr/share/steamos-manager/devices` shows `lowerdir=/opt/dotfiles/steamos-manager/devices` (if
  `--charge_limit` ran).

### Keep list still names /etc/dotfiles (steamos)
- **Check:** `grep -nE '^/etc/dotfiles/|^## feature (light_sleep|quiet_slow_charger)$' /etc/atomic-update.conf.d/dotfiles.conf 2>/dev/null`
- **Fix:** after the step above (which rewrites the `orei_switch` and `charge_limit` subblocks), after asking, delete
  the `## feature light_sleep` and `## feature quiet_slow_charger` subblocks (each heading and the path lines under it)
  from `/etc/atomic-update.conf.d/dotfiles.conf` with `sudoedit`, leaving the `## Managed by dotfiles` markers.
- **Verify:** the check prints nothing.

### The steamos_vm VM's suspend drop-in still runs /etc/dotfiles (hosts with steamos_vm)
`--steamos_vm` writes `zz-steamos-vm.conf` into the VM's `/etc` when it installs the VM, so a VM installed before this
still runs `/etc/dotfiles/bin/light-sleep`, which a light_sleep install from now on doesn't create: suspend in the VM
then silently does nothing, even on its fake external power.
- **Check:** `steamos-vm status >/dev/null 2>&1 && steamos-vm run 'grep -l /etc/dotfiles /etc/systemd/system/systemd-suspend.service.d/zz-steamos-vm.conf 2>/dev/null'`
- **Fix:** after asking (it edits the VM's `/etc`), `steamos-vm run --root "sed -i 's|/etc/dotfiles/|/opt/dotfiles/|g' /etc/systemd/system/systemd-suspend.service.d/zz-steamos-vm.conf && systemctl daemon-reload"`;
  or, if nothing in the VM needs keeping, `~/dotfiles/install.sh --reinstall --steamos_vm` (erases the VM).
- **Verify:** the check prints nothing.

## Rename gamescope_screenshot to steamos_shortcuts (#128, 3b62c41)
The `gamescope_screenshot` feature became `steamos_shortcuts` when it gained a shortcut that restarts Gaming Mode: its
script `gamescope-screenshot` is now `steamos-shortcuts` (with subcommands `screenshot`, `restart` and `watch`), and
its unit `gamescope-screenshot.service` is now `steamos-shortcuts.service`. `keyboard-rescan.path` and
`keyboard-rescan.service` keep their names. SteamOS machines that installed `--gamescope_screenshot` keep the old unit
running (watching the keyboards a second time, with the old script gone once the checkout moves on), its global
enable link, its subblock in the keep list, and a dangling `~/.local/bin/gamescope-screenshot`.

### Old gamescope-screenshot.service still installed (steamos)
- **Check:** `ls /etc/systemd/user/gamescope-screenshot.service /etc/systemd/user/gamescope-session.target.wants/gamescope-screenshot.service 2>/dev/null`
- **Fix:** after asking (it uses `sudo` and removes files): `systemctl --user stop gamescope-screenshot.service`,
  `sudo systemctl --global disable gamescope-screenshot.service`, then `sudo rm` the unit file the check listed (it
  is a copy of the repo's old unit, not a user file), and `systemctl --user daemon-reload`.
- **Verify:** the check prints nothing, and `systemctl --user status gamescope-screenshot.service` says it could not
  be found.

### Old gamescope_screenshot subblock in the SteamOS keep list (steamos)
- **Check:** `grep -n 'feature gamescope_screenshot' /etc/atomic-update.conf.d/dotfiles.conf 2>/dev/null`
- **Fix:** after asking, delete the subblock (the `## feature gamescope_screenshot` line through the line before the
  next `## ` line), e.g. with `sudoedit /etc/atomic-update.conf.d/dotfiles.conf`. Keep the rest of the file.
- **Verify:** the check prints nothing.

### Dangling ~/.local/bin/gamescope-screenshot link (steamos)
- **Check:** `find ~/.local/bin -maxdepth 1 -name gamescope-screenshot -type l ! -exec test -e {} \; -print 2>/dev/null`
- **Fix:** `rm ~/.local/bin/gamescope-screenshot` (only if the check listed it, so it is a dangling link).
- **Verify:** the check prints nothing.

### Install steamos_shortcuts (steamos)
- **Check:** `ls /etc/systemd/user/steamos-shortcuts.service ~/.local/bin/steamos-shortcuts >/dev/null 2>&1 || echo missing`
- **Fix:** after the steps above, `~/dotfiles/install.sh --variant steamos --link --steamos_shortcuts` (add your
  `--machine`).
- **Verify:** the check prints nothing, and in Gaming Mode `journalctl --user -u steamos-shortcuts.service` lists the
  keyboards it watches.
