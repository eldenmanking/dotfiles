# Light sleep with an eGPU or on external power (Framework 16)
The `light_sleep` feature (part of `./install.sh --variant steamos --machine framework16 --all`, or alone with
`--light_sleep`) keeps an eGPU on the Framework 16 expansion bay working across sleep. While a live one is attached,
or the laptop is on external power, a suspend idles with the displays off instead, with only the graphical session
frozen, so SSH logins (Tailscale SSH included) and webterm keep working. On battery without an eGPU it suspends as
before. It installs
`/opt/dotfiles/bin/light-sleep` and a `systemd-suspend.service` drop-in that runs
`light-sleep suspend` in place of `systemd-sleep suspend`. SteamOS updates keep both: `/opt` without a keep list,
and the drop-in through SteamOS's default one.

## Setup
- Framework 16 (AMD 7040, BIOS 04.04) on SteamOS, with the dual M.2 interposer in the expansion bay
  (`framework_tool --expansion-bay`: `DualInterposer`, `Pcie4x2`).
- An RX 9070 in a dock with its own power supply, on an M.2 OCuLink adapter. It sits behind the card's own PCIe switch
  (`01:00.0`, `02:00.0`, AMD IDs `1478`/`1479`) on root port `00:01.5` (ACPI `GPP4`), at 16 GT/s x2 or 8 GT/s x4.

## Problem
Every suspend loses the eGPU. On resume the switch, the GPU and its audio report
`Unable to change power state from D3hot to D0, device inaccessible`, amdgpu then fails with
`resume of IP block <gfx_v12_0> failed -110`, the card's config space reads all ones (`ffffffff`), and only a reboot
brings it back. Gaming Mode suspends through `dbus-send` to logind (the power button or Steam's sleep menu), so
`lid.conf` (the `logind` feature) doesn't help.

## Findings
- Every one of 8 suspends failed, including 11 and 14 s ones. Runtime power-off of the idle card (BOCO or BACO) came
  back almost every time; once (a single boot) it didn't, see below.
- These made no difference: keeping the left PD controller on (`orei-switch.service` disabled), `d3cold_allowed=0` on
  the root port, a cold power cycle of the dock, and `d3cold_allowed=0` on `03:00.0` and `03:00.1`, which keeps the
  root port and both switch ports in D0 into the suspend (setting it on the root port itself doesn't: the kernel only
  applies it to a device's upstream bridges).
- The EC keeps every bay rail on in s2idle: in Framework's EC source (`zephyr/program/framework/lotus/src/
  gpu_configuration.c`, `set_gpu_gpios_powerstate`) S0ix ranks above S0, and rails only drop in S3 and S5.
  `framework_tool` has no expansion bay power control, and `GPP4` has no ACPI power resource.
- The SoC reaches hardware sleep (`/sys/power/suspend_stats/last_hw_sleep` is nonzero), and in S0i3 the platform
  drops the bay's PCIe link whatever state Linux left the devices in. A GPU powered by the laptop would start over on
  wake; this one keeps its own power and never gets the reset (PERST#) a new link needs. Nothing from software brings
  it back afterwards: a link retrain, a secondary bus reset and a link disable and re-enable on the root port all
  leave the link training with nothing answering.
- Linux has no way to keep s2idle out of S0i3, and the laptop offers no other sleep state (`/sys/power/mem_sleep`:
  `[s2idle]`).
- The idle card was also lost without any suspend, three times: amdgpu powers it off while idle (BACO), which also
  lets the root port and the card's switch drop to D3hot, and the next wake failed with `device lost from bus!` or
  `rlc autoload: gc ucode autoload timeout`, then a gfx or SMU resume error (`-110`, `-62`). Gaming Mode then stays
  blank until a cold boot. It matches AMD's own fix for Navi 3x laptops that use BACO while the root port powers down
  (kernel commit 134b8c5d, "Fix detection of _PR3 on the PCIe root port"), which doesn't cover an eGPU on an M.2 slot.
  `root/etc/udev/rules.d/90-egpu-no-runpm.rules` (the `udev` feature) sets `power/control` to `on` for an amdgpu card
  below `00:01.5` as soon as it binds, so the card and the bridges above it stay powered; with it, the card came
  through all of the light sleep tests below. The card draws its idle power from the dock's supply instead.

## What light-sleep does
- **When:** a light sleep while a live eGPU is attached, whatever the power source, or on external power (a `Mains`
  power supply, `ACAD`, reports `online`), so the network stays up for SSH and webterm. On battery with no live eGPU
  (no display controller below `00:01.5`, or one whose config space reads `ffff`) it runs `systemd-sleep suspend`, as
  without the drop-in. The network stays up in every light sleep, an eGPU one on battery too, which costs battery but
  keeps the machine reachable.
- **Leaving the reason behind:** the wait also reads udev's `power_supply` events (the charger's, and the battery's
  periodic ones) and checks again on each. Once there is no reason left, such as the charger unplugged with no eGPU
  attached, it logs `no reason for a light sleep any more` and suspends for real, so a laptop put in a bag doesn't idle
  until its battery is flat. It checks once more as soon as it listens, since an unplug during the freeze sends no
  later event. It puts NetworkManager back to sleep first, runs `systemd-sleep suspend` with the sessions still frozen
  and the key grabs held, and on resume wakes NetworkManager, keeps the grabs a second longer (so the press that woke
  it doesn't reach Steam, which would suspend again on the power button) and thaws them as after a light sleep. Any
  wake that reaches userspace ends it, as after an ordinary suspend; a failed `systemd-sleep` fails
  `systemd-suspend.service`, also as before.
- **What freezes:** only the graphical sessions: for each `wayland` or `x11` logind session, its scope
  (`session-N.scope`: sddm-helper, `start-gamescope-session` or `startplasma`) and each unit in its user's
  `app.slice`, `session.slice` and `background.slice` (Steam and games in `steam-launcher.service` or
  `app-steam@autostart.service`, gamescope, KWin, Plasma and its apps, PipeWire). These keep running:
  - the user manager (`init.scope`), so `systemctl --user` works;
  - the user bus (`dbus-broker.service` in `session.slice`): tmux asks the user manager over it for a scope for each
    server and pane, so with it frozen, tmux hangs;
  - the audio server (`pipewire.service`, `pipewire-pulse.service`, `wireplumber.service` and SteamOS's
    `filter-chain.service`, in `session.slice`). Frozen mid-song, PipeWire left the speakers looping the last 0.68 s
    of the sound card's buffer all night: the card replays its buffer until something refills it, and PipeWire turns
    off the period interrupts that would have caught the underrun. Running, it plays silence in place of the frozen
    players, and they carry on from where they were on wake;
  - `webterm.slice`, where the `webterm` feature's services run, with the shells and tmux scopes they start;
  - other logind sessions, such as SSH and Tailscale SSH logins (`session-N.scope` with no graphical type);
  - units started during the sleep, even in the frozen slices.
  A tmux server started from a terminal in Desktop Mode lives in that terminal's slice and freezes with it; one
  started from SSH or webterm keeps running.
- **How:** through each cgroup's `cgroup.freeze`, not `systemctl freeze`. A user manager refuses to freeze
  `app.slice` (`dbus.socket` in it can't be frozen), and with its `dbus-broker` frozen in `session.slice`, its thaw
  jobs hung in the SteamOS VM and left Game Mode stuck. The wake thaws the same list.
- **Network:** NetworkManager puts itself to sleep on logind's `PrepareForSleep`, as before any suspend, which takes
  every connection down (Ethernet and Wi-Fi), so a light sleep would leave SSH, Tailscale and webterm unreachable from
  other machines. After the freeze, light-sleep wakes it again with its D-Bus `Sleep(false)` call, if it is asleep
  (`State` 10), and logs `woke NetworkManager`. On the real wake, logind's `PrepareForSleep` finds it awake already,
  and the next suspend puts it to sleep as usual.
- **Sleep:** the compositor has already turned the displays off on logind's `PrepareForSleep`, as it does before any
  suspend (gamescope and KWin both do), so light-sleep freezes the graphical sessions and waits. In
  Desktop Mode it first runs `kscreen-doctor --dpms off` as `deck`: when `orei-switch` cuts PD 1, the projector's
  output vanishes and KWin lights the laptop panel, which would then stay lit all sleep. This runs after the PD cut, as
  `orei-switch` is ordered before `systemd-suspend.service`. KWin applies the request about a second after
  `kscreen-doctor` returns, so it waits (up to 3 s) for the connectors to report off before freezing, which stops KWin;
  frozen straight after the call, the panel stayed lit. Switching VT is not just unneeded but harmful: with KWin it
  lights the display up again.
- **Wake:** on a key press on a keyboard, or the power button (logged as `woken by <key> on <device>`, e.g.
  `KEY_SPACE on usb-Keychron_...-event-kbd`; each `evtest`'s lines are prefixed with its device), or remotely with `sudo /opt/dotfiles/bin/light-sleep
  wake` (e.g. over Tailscale SSH), which writes a line into the fifo the wait reads, `/run/light-sleep.wake` (root's
  only; it exists only during a light sleep, so `wake` says when none is running). The fifo is made first, before the
  DPMS wait and the freeze, so a `wake` sent during those few seconds ends the sleep as soon as the wait starts. Each
  key and the power button has an `evtest --grab`, so the press reaches nothing else; without the grab, the frozen
  session's input queues would deliver it on thaw, and Steam would suspend again on the power button. The grabs stay for
  a second after the press, to swallow any presses after it. `udevadm monitor` starts an `evtest` for a keyboard
  connected during the sleep, if it has a `/dev/input/by-id/*-event-kbd` link (USB ones do, Bluetooth ones often don't),
  and one exits by itself when its device goes away, so the `evtest`s are only stopped on wake. That uses `SIGKILL`: a
  `SIGTERM` sent just after forking one can be lost to the script's `EXIT` trap, and the sleep would then never end.
  Then it thaws the graphical sessions, and the compositor turns the displays back on (in Desktop Mode, `kscreen-doctor
  --dpms on`, as KWin only answers once thawed).
- **Lid:** closing it on external power must not suspend, or the light sleep's wake would be followed by a real suspend
  that the eGPU doesn't survive. In Gaming Mode logind handles the lid, and the `logind` feature's `lid.conf` ignores
  it on external power. In Desktop Mode PowerDevil takes the lid switch from logind (it holds a `handle-lid-switch`
  inhibitor) and, with its default action, suspends about a second after a wake with the lid closed, while the
  projector's output is still coming back, so the `desktop_settings` feature sets `LidAction=0` for its AC profile in `powerdevilrc`.
  Closing the lid on battery still suspends.
- logind, Steam and the units on `sleep.target` (such as `orei-switch.service`) see an ordinary suspend: logind still
  sends `PrepareForSleep`, and the sleep only ends when `systemd-suspend.service` does. The hooks in
  `/usr/lib/systemd/system-sleep` are skipped: SteamOS's only act on hibernate or with a flag file.
- The laptop draws idle power, not sleep power, while the eGPU is attached, including on battery, and on external
  power.

## Tested
With `90-egpu-no-runpm.rules` in place and `orei-switch.service` enabled, these all passed: a 60 s, an 8 s and a
150 s sleep, a key pressed 1 s in (while orei-switch is still handing over; that press doesn't count, the next one
wakes it), a second suspend 5 s after a wake (while orei-switch's wake step is still running), and a sleep with the
projector already in standby. After each, amdgpu's test job passed on every ring and the projector was back on.

A `systemctl suspend` (the same logind request Steam sends) with amdgpu driving the eGPU took the light sleep path,
never reached hardware sleep (`last_hw_sleep` 0), woke on a key press, and Steam and gamescope logged a normal suspend
and resume. Before and after, the link answered, amdgpu was bound and `amdgpu_test_ib` (debugfs, as root) passed on
every ring. The config space read alone isn't proof the card works: after a warm reboot amdgpu can fail to start it
(`discovery failed: -2`) with the link up, which a dock power cycle with the laptop off fixes.

In the SteamOS VM (`steamos-vm`, whose own drop-in makes suspend a no-op), a copy of the script with
`on_external_power` returning true, started with `systemd-run`, froze 29 cgroups in Gaming Mode and about 40 in Desktop
Mode (Plasma on X11 there, with Steam as `app-steam@autostart.service`). Meanwhile webterm answered, a new login
session ran commands, `systemctl --user` worked and `tmux new` worked from both; a key press woke it, nothing stayed
frozen, and Game Mode drew again.

With the fake charger on AC, a Steam-style `systemctl suspend` in the VM took the light sleep and woke NetworkManager:
Ethernet came back within seconds, and from the laptop, over Tailscale, `tailscale ping` answered directly and
Tailscale SSH answered (with its browser check). Without the wake, NetworkManager stayed asleep and tailscaled reported
the network down. A suspend on battery after that, and a second light sleep, behaved as before.

Check with `journalctl -t light-sleep -b` (it logs what it froze) and `journalctl -u systemd-suspend -b`.
