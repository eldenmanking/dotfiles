# Feature: keyboard shortcuts in SteamOS Gaming Mode. steamos-shortcuts watch watches the keyboards, saves a screenshot
# with gamescopectl to ~/Pictures/Screenshots on Print Screen or Shift+Meta+4 (macOS's Cmd+Shift+4), and restarts
# Gaming Mode on Ctrl+Shift+Alt+Meta+R.
# The units go into /etc/systemd/user and are enabled globally, so both the units and their links in
# gamescope-session.target.wants are outside an encrypted home and the user manager sees them from boot. See
# docs/features/steamos-shortcuts.md.

STEAMOS_SHORTCUTS_UNITS_SRC="root/etc/systemd/user"
STEAMOS_SHORTCUTS_UNITS=(steamos-shortcuts.service keyboard-rescan.path
  keyboard-rescan.service)
# The units gamescope-session.target wants; the rescan service is started by its path unit.
STEAMOS_SHORTCUTS_ENABLED=(steamos-shortcuts.service keyboard-rescan.path)

# Link steamos-shortcuts into ~/.local/bin and install systemd user units into /etc (needs sudo) that run it with
# Gaming Mode, save a screenshot when Print Screen or Shift+Meta+4 is pressed on any keyboard, restart Gaming Mode on
# Ctrl+Shift+Alt+Meta+R, and restart the watch when keyboards come or go.
#
# @machine any
# @os steamos
# @gui any
declare_steamos_shortcuts() {
  hook_link home/.local/bin/steamos-shortcuts
  hook_units user --restart-on-change "$STEAMOS_SHORTCUTS_UNITS_SRC" "${STEAMOS_SHORTCUTS_UNITS[@]}"
}

# Start the watch now if Gaming Mode is running (units that changed were restarted already).
# Usage: post_steamos_shortcuts <os> <profile> <machine> <enabled> <changed>
post_steamos_shortcuts() {
  if ! systemctl --user is-active --quiet gamescope-session.target 2>/dev/null; then
    info "steamos-shortcuts.service starts with Gaming Mode."
    return
  fi
  run systemctl --user start "${STEAMOS_SHORTCUTS_ENABLED[@]}"
  info "Press Print Screen or Shift+Meta+4 in Gaming Mode; screenshots go to ~/Pictures/Screenshots."
  info "Press Ctrl+Shift+Alt+Meta+R to restart Gaming Mode (gamescope and Steam)."
  info "Check with: journalctl --user -u steamos-shortcuts.service"
}
