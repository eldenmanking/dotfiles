# Feature: keyboard shortcuts in SteamOS Gaming Mode. steamos-shortcuts watch watches the keyboards, saves a screenshot
# with gamescopectl to ~/Pictures/Screenshots on Print Screen or Shift+Meta+4 (macOS's Cmd+Shift+4), and restarts
# Gaming Mode on Ctrl+Shift+Alt+Meta+R.
# The units go into /etc/systemd/user and are enabled globally, so both the units and their links in
# gamescope-session.target.wants are outside an encrypted home and the user manager sees them from boot. See
# docs/features/steamos-shortcuts.md.

STEAMOS_SHORTCUTS_UNITS_SRC="$DOTFILES_ROOT/root/etc/systemd/user"
STEAMOS_SHORTCUTS_UNITS=(steamos-shortcuts.service keyboard-rescan.path
  keyboard-rescan.service)
# The units gamescope-session.target wants; the rescan service is started by its path unit.
STEAMOS_SHORTCUTS_ENABLED=(steamos-shortcuts.service keyboard-rescan.path)

# Install systemd user units into /etc (needs sudo) that run with Gaming Mode and save a screenshot when Print Screen
# or Shift+Meta+4 is pressed on any keyboard, restart Gaming Mode on Ctrl+Shift+Alt+Meta+R, and restart the watch when
# keyboards come or go.
#
# @machine any
# @os steamos
# @gui any
# @requires link
feature_steamos_shortcuts() {
  local changed
  keep_across_steamos_updates steamos_shortcuts $(unit_keep_paths "$USER_UNITS_DIR" \
    "$STEAMOS_SHORTCUTS_UNITS_SRC" "${STEAMOS_SHORTCUTS_UNITS[@]}")
  f_call install_user_units changed -- "$STEAMOS_SHORTCUTS_UNITS_SRC" \
    "${STEAMOS_SHORTCUTS_UNITS[@]}"

  if ! systemctl --user is-active --quiet gamescope-session.target 2>/dev/null; then
    info "steamos-shortcuts.service starts with Gaming Mode."
    return
  fi
  if [[ -n "$changed" ]]; then
    run systemctl --user restart "${STEAMOS_SHORTCUTS_ENABLED[@]}"
  else
    run systemctl --user start "${STEAMOS_SHORTCUTS_ENABLED[@]}"
  fi
  info "Press Print Screen or Shift+Meta+4 in Gaming Mode; screenshots go to ~/Pictures/Screenshots."
  info "Press Ctrl+Shift+Alt+Meta+R to restart Gaming Mode (gamescope and Steam)."
  info "Check with: journalctl --user -u steamos-shortcuts.service"
}

# Stop the screenshot watch and remove its units and their enablement links. Screenshots already taken are kept.
uninstall_feature_steamos_shortcuts() {
  uninstall_user_units "${STEAMOS_SHORTCUTS_UNITS[@]}"
  forget_across_steamos_updates steamos_shortcuts
}
