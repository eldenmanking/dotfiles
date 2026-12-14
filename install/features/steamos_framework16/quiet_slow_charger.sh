# Feature: stop Steam's Slow Charger dialog by reporting a charger that can't keep up as an ordinary one (see
# root/etc/dotfiles/bin/vpower-filter).

QUIET_SLOW_CHARGER_SCRIPT="root/etc/dotfiles/bin/vpower-filter"
QUIET_SLOW_CHARGER_UNIT_SRC="root/etc/systemd/system"
QUIET_SLOW_CHARGER_UNIT="vpower-filter.service"
QUIET_SLOW_CHARGER_DROPIN_SRC="root/etc/systemd/system/vpower.service.d"
QUIET_SLOW_CHARGER_DROPIN_DIR="$SYSTEM_UNITS_DIR/vpower.service.d"
QUIET_SLOW_CHARGER_DROPIN="vpower-filter.conf"

# Install vpower-filter into /etc/dotfiles/bin, its service, and a vpower.service drop-in that makes vpower write its
# state for vpower-filter to pass on, into /etc (sudo), then restart vpower if any of them changed. Copied, not
# linked: systemd starts them at boot, while the home may be locked.
#
# @machine framework16
# @os steamos
# @gui any
declare_quiet_slow_charger() {
  hook_file 755 "$QUIET_SLOW_CHARGER_SCRIPT"
  hook_units system "$QUIET_SLOW_CHARGER_UNIT_SRC" "$QUIET_SLOW_CHARGER_UNIT"
  hook_files 644 "$QUIET_SLOW_CHARGER_DROPIN_SRC" "$QUIET_SLOW_CHARGER_DROPIN_DIR" "$QUIET_SLOW_CHARGER_DROPIN"
}

# Restart vpower if anything changed, once systemd has reloaded the drop-in.
# Usage: post_quiet_slow_charger <os> <profile> <machine> <enabled> <changed>
post_quiet_slow_charger() {
  local changed="$5"
  if [[ -n "$changed" ]]; then
    # Restarting vpower restarts vpower-filter too (BindsTo=), and starts it if it wasn't running (Wants=).
    # vpower only runs where there is a battery (its ConditionPathExistsGlob=), so try-restart leaves it off otherwise.
    run sudo systemctl try-restart vpower.service
  fi
  info "Steam now shows a slow charger as connected. Logs: journalctl -b -u vpower-filter"
}

# Restart vpower once vpower-filter has stopped and the drop-in is gone, so it writes /run/vpower itself again and
# nothing copies over its own files.
# Usage: post_uninstall_quiet_slow_charger <os> <profile> <machine> <enabled> <removed>
post_uninstall_quiet_slow_charger() {
  local removed="$5"
  [[ -z "$removed" ]] || run sudo systemctl try-restart vpower.service
}
