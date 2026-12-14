# OREI HDMI switch handoff (Framework 16)
The `orei_switch` feature (part of `./install.sh --variant steamos --machine framework16 --all`, which `--infer --all`
picks on the laptop, or alone with `--orei_switch`) makes an OREI
4K 3-input HDMI switch (auto mode) follow a Framework 16's sleep and wake, and turns the projector off on sleep and
poweroff and back on on wake. It installs `/opt/dotfiles/bin/orei-switch`, a pinned `framework_tool` (Framework's EC
tool) beside it, `orei-switch.service` (enabled, wanted by `sleep.target`), `orei-switch-poweroff.service` (started at
boot; a shutdown stops it, and on a poweroff, not a reboot, that turns the projector off) and `/etc/sddm.conf.d/orei-switch.conf`. `/opt` survives SteamOS updates, so
the script and binary need no keep list entry.

## Setup
- Framework 16 (AMD iGPU) on SteamOS. HDMI expansion card on USB-C port 2 (left), the DRM connector `card0-DP-4` and
  `/dev/cec0`, into OREI input 1. A Nintendo Switch is on input 2 and an Apple TV on input 3, and the OREI feeds a projector.
- Gamescope drives one display: with the external display connected, the laptop screen is blank.

## Problem
1. Waking or booting the laptop doesn't make the OREI switch to it: the laptop shows on its own screen and DP-4 reports
   disconnected. The OREI apparently only presents HPD/EDID on the selected input, so the laptop never sees a display.
2. While the laptop sleeps, turning on the Apple TV doesn't take the OREI away from it (the Nintendo Switch does).

## Findings
- The OREI ignores CEC entirely (Active Source, Set Stream Path and Image View On from either device do nothing).
- It switches on a fresh HDMI +5V edge (a new source arriving), and falls back to another live input only when the
  current input's 5V stays gone. The Apple TV keeps 5V on in standby, so it never makes an edge.
- These did not keep 5V off: forcing `/sys/class/drm/card0-DP-4/status` off/on; toggling
  `/sys/class/typec/port2/port2.0/active` (DP alt mode); a single UCSI connector reset (the blip is too short and the
  controller re-enters DP mode within seconds).
- A UCSI connector reset works as a software replug for wake:
  `echo 0x30003 > /sys/kernel/debug/usb/ucsi/USBC000:00/command` (connector 3 = typec port 2 + 1). It takes two resets
  ~10s apart: the first makes the OREI switch, the second gives a clean hotplug so video comes up.
- `framework_tool --pd-disable 1` cuts power to the whole left PD controller (ports 2 and 3), which lets the Apple TV take
  over; `--pd-enable 1` restores it, and the fresh edge switches the OREI back with a picture. Granularity is left
  (PD 1) and right (PD 0) only, so **a charger on port 3 is cut during sleep: keep it on the right side** (check with
  `framework_tool --pdports`).

- The projector (a Nebula Cosmos, CEC vendor ID `mtk`) is reachable over CEC through the OREI as the TV (0.0.0.0), and
  the Apple TV answers as Playback Device 1 (1.2.0.0) with its power state. The projector acknowledges `<Standby>`, sent
  to it or broadcast, even after an `<Active Source>`, but ignores it. It does turn off on the remote's Power Off key:
  `cec-ctl -D amdgpu --to 0 --user-control-pressed ui-cmd=power-off-function`, then `--user-control-released`.
- The kernel re-registers the CEC adapter on each resume, alternating between `/dev/cec0` and `/dev/cec1`, so the
  script finds it by driver (`cec-ctl -D amdgpu`). SteamOS's `cecd` configures it (OSD name `steamdeck`).
- The laptop's CEC adapter needs HPD, so it can only talk on the bus while the OREI shows the laptop, and not at all
  while it sleeps. It can't watch for another device turning on during sleep.

- The projector reports its power state over CEC, and the display stays connected for a while after it goes to standby
  (the OREI keeps HPD up), so the laptop can wake it with `<Image View On>`. After roughly 30s in standby, HPD drops.
- An ordinary monitor doesn't answer CEC at logical address 0. Behind the OREI, the laptop's physical address is
  `1.1.0.0` (two levels deep); plugged straight into a TV it would be `1.0.0.0`.
- While asleep the laptop can't react to anything on the ports: Type-C events arrive through the EC, whose wakeups are
  disabled (`root/etc/tmpfiles.d/ec-no-wakeup.conf`), and a wake would be a full resume anyway.

## What the script does
It only touches a CEC TV, so sleeping away from the projector or on a plain monitor changes nothing.

- **Sleep:** if the external display answers as a CEC TV, press its Power Off key (CEC only works while the OREI shows
  the laptop, so it never turns off another input's picture) and mark `/run/orei-switch/projector-off`. If the laptop is
  also behind a switch, disable the PD controller.
- **Wake:** if `framework_tool --pd-info` shows the left controller's ports disabled (by sleep, or by anything else),
  re-enable them and wait up to 15s for the display (polling `/sys/class/drm/card*-DP-*/status`), otherwise do up to two
  UCSI resets, each followed by a 6s wait. If the projector was turned off, or the ports were re-enabled (which makes
  the OREI switch to the laptop), wake it with `<Image View On>` and check its power state every 3s, resending until it reports on, for
  up to 60s, in case it is still shutting down. SteamOS's `cecd` also tries to wake the TV on resume, but this projector
  doesn't respond to it. CEC calls first wait for `cecd` to claim a logical address after resume.
- **Boot:** before the login screen starts (`Before=display-manager.service`), if the ports are disabled (the laptop
  died or was forced off while asleep; the EC keeps the setting), re-enable them and wait for the display, so the login
  screen sees the projector. Then, in a background transient unit (`orei-switch-boot-tv`), turn a connected CEC TV on as
  on wake. Before login `cecd` isn't running, so the script claims a CEC address itself. Everything it needs is in
  `/etc` and `/opt`, so the locked home doesn't matter.
- **Poweroff:** if a CEC TV is connected, turn it off. `orei-switch-poweroff.service` is active from boot and runs
  this when a shutdown stops it (a unit started by the poweroff itself would race the unmount of `/opt`), and the
  script does nothing unless `systemctl list-jobs` shows a `poweroff.target` start job, so a reboot leaves the
  projector on. It stops once the user sessions have (`Before=systemd-user-sessions.service`, which they are all
  ordered after) and before `/opt` is unmounted: Steam has `cecd` wake the TV now and then, and one wake landing with
  the Power Off key during shutdown left the projector on. With `cecd` gone the script claims a CEC address itself, as
  at boot.
- **Login screen:** a dirlock-encrypted home can't be unlocked by autologin, so every boot stops at SDDM's X11 login
  screen (its Wayland one needs `weston`, which SteamOS lacks). With the projector connected, X11's default layout put
  the panel and projector side by side, which left the panel black and the projector without a signal.
  `/etc/sddm.conf.d/orei-switch.conf` replaces SteamOS's setup command (`holo-rotate-x11-screen`, which it still runs)
  with `sddm-xsetup`. With the lid closed (`/proc/acpi/button/lid/*/state`) it turns the panel off, so the login screen
  fills the external display at its own mode. With the lid open it mirrors the panel onto it, stretched to fit: the
  panel only offers its native 16:10 2560x1600, so a 16:9 display squashes it by about 10%. Letterboxing the mirror
  with an xrandr transform instead left the login screen in the top left corner of the projector. A background copy
  of the script checks the lid and the DRM connectors every second while the login screen is up, and lays the displays
  out again when they change (e.g. unplugging the projector and opening the lid); it exits with the X server on login.
  That copy also does the first layout, and the script SDDM runs (as the `sddm` user) waits at most 10s for it, then
  logs which step was still running: after 30s SDDM kills its setup command, which takes the X server down with it and
  once left a black screen with nothing to log into, when the first layout hung with an eGPU attached. The layout reads
  X's current state (`xrandr --current`) rather than making X probe every output of every GPU again.
- **Login screen exit:** on login, the login screen quits as soon as the password is accepted, which stops its X
  server, while SDDM opens the session. Once the session's process has taken its VT as controlling tty, it asks the
  kernel to switch to it. X holds its VT in `VT_PROCESS` mode, so the kernel waits for X to agree, and X only answers
  from its main loop: a request that lands while X is shutting down is dropped when X hands the VT back. The session
  then waits until SDDM gives up on it after 30s (Qt's `waitForStarted`), logs `Session started false`, and kills
  Gaming Mode (and the game in it) a minute later. `orei-switch.conf` also replaces SteamOS's stop command
  (`gamescope-wayland-teardown-workaround`, which it still runs) with `sddm-xstop`, which SDDM runs as the `sddm` user
  once the X server has exited, and kills after 5s. It looks for the user session SDDM opened after the login screen's
  own, and once a process holds that session's VT without it being active for 0.2s, asks logind to switch again
  (`loginctl activate`, which polkit allows while the login screen's session lasts). Asking any earlier breaks the
  login: switching to a VT nobody holds makes logind start a getty there, and the session then can't take it (`Failed
  to take control of "/dev/ttyN"`). That happens whenever opening the session takes a few seconds, so if the VT still
  isn't held after 4s the script leaves the switch to SDDM, which X can no longer drop. Setting `DisplayServer=x11`
  avoids the race too, since its X server stays up through the switch, but it keeps a root X server (and
  `sddm-xsetup`) running beside every session, and gamescope then aborted with `drm: fatal flip error` on every start.

It logs each step; tune `PD_WAIT` and `RESET_WAIT` from the timings (`journalctl -t orei-switch -b -o short-precise`).
In 15 real suspend/resumes (RTC wakes after 12s to 5 min, the projector on, already in standby, or the ports cut
before sleep) the display connected 2.5–9.5s after the PD enable and the projector reported on 9–19s after resume. In
2 of them the connector came up "connected" without an EDID (kernel `No EDID read`): no CEC adapter, and gamescope
fell back to 640x480. A UCSI reset fixes that, so the wait treats it as not connected and moves on to the reset after
3s.

Known gaps:
- Connecting to the OREI while the laptop sleeps makes the OREI switch to the sleeping laptop (its card is powered), and
  nothing can hand it back until the laptop wakes. Use the OREI remote, or wake and sleep the laptop again.
- If the projector has been in standby long enough to drop HPD (e.g. turned off with its own remote), a sleep finds no
  TV and leaves the ports on, so another source can't take over. Use the OREI remote.

## Operating
- Logs: `journalctl -t orei-switch -b`
- Recovery, if the left ports stay dead: `sudo /opt/dotfiles/bin/framework_tool --pd-enable 1` (or reboot)
- Remove: `./install.sh --variant steamos --machine framework16 --orei_switch --uninstall`

## Open questions
- Verify a real poweroff and boot, the UCSI reset fallback on wake, and turning on a projector that is still shutting
  down. (Suspend/resume, including turning the projector off and on, works.) Accidental wakes turning the projector on
  are fine.
- Boot login screen: verify the mirroring with the projector connected (`journalctl -t orei-switch -b` shows what X11
  saw and did).
- Boot login screen with the eGPU attached: what hung the first layout for over 10s. On both boots it finished within
  0.15s of the script SDDM runs giving up, as if it waited on SDDM; the next one logs which step it was in
  (`holo-rotate-x11-screen` probes every output itself).
- Remove `sddm-xstop` once SteamOS ships an SDDM with commit `da0b64d` (after 0.21): its login screen no longer quits
  on login, so its X server stays up until the switch is done.
