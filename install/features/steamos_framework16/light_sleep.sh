# Feature: idle with the displays off instead of suspending while an eGPU is on the Framework 16 expansion bay, whose
# PCIe link doesn't survive s2idle, or on external power, freezing only the graphical session (see
# root/opt/dotfiles/bin/light-sleep and docs/light-sleep.md).

LIGHT_SLEEP_SCRIPT="root/opt/dotfiles/bin/light-sleep"
LIGHT_SLEEP_DROPIN_SRC="root/etc/systemd/system/systemd-suspend.service.d"
LIGHT_SLEEP_DROPIN_DIR="$SYSTEM_UNITS_DIR/systemd-suspend.service.d"
LIGHT_SLEEP_DROPIN="light-sleep.conf"

# Install light-sleep into /opt/dotfiles/bin, and a systemd-suspend.service drop-in that suspends through it, into
# /etc (sudo). Copied, not linked: systemd runs them while the home may be locked.
#
# @machine framework16
# @os steamos
# @gui any
declare_light_sleep() {
  hook_file 755 "$LIGHT_SLEEP_SCRIPT"
  hook_files 644 "$LIGHT_SLEEP_DROPIN_SRC" "$LIGHT_SLEEP_DROPIN_DIR" "$LIGHT_SLEEP_DROPIN"
}

# Say when suspend idles instead, and where its logs are.
# Usage: post_light_sleep <os> <profile> <machine> <enabled> <changed>
post_light_sleep() {
  info "Suspend idles instead with an eGPU on the bay or on external power. Logs: journalctl -t light-sleep -b"
}
