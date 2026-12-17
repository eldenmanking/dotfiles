# Feature: keep `claude remote-control` running in ~/dotfiles as a systemd user service. See docs/features/claude.md.

CLAUDE_REMOTE_CONTROL_UNITS_SRC="$DOTFILES_ROOT/root/etc/systemd/user"
CLAUDE_REMOTE_CONTROL_UNIT=claude-remote-control.service

# Install the claude-remote-control user unit into /etc (needs sudo), enable it for every user and start it, so
# `claude remote-control` runs in ~/dotfiles from each login, restarted whenever it exits, and keeps running through a
# light sleep. Needs the claude CLI on PATH; it isn't installed here.
#
# @machine any
# @os linux
# @gui any
# @requires link
feature_claude_remote_control() {
  local changed
  require_commands systemctl
  has_user_session || $DRY_RUN || error "no systemd user session (log in graphically or via ssh, not su/sudo)"
  command -v claude >/dev/null 2>&1 || $DRY_RUN \
    || error "claude not found on PATH; install Claude Code and run 'claude remote-control' once to log in"

  keep_across_steamos_updates claude_remote_control \
    $(unit_keep_paths "$USER_UNITS_DIR" "$CLAUDE_REMOTE_CONTROL_UNITS_SRC" "$CLAUDE_REMOTE_CONTROL_UNIT")
  f_call install_user_units changed -- "$CLAUDE_REMOTE_CONTROL_UNITS_SRC" "$CLAUDE_REMOTE_CONTROL_UNIT"
  if [[ -n "$changed" ]]; then
    run systemctl --user restart "$CLAUDE_REMOTE_CONTROL_UNIT"
  else
    run systemctl --user start "$CLAUDE_REMOTE_CONTROL_UNIT"
  fi
  info "claude remote-control runs in ~/dotfiles. Logs: journalctl --user -u $CLAUDE_REMOTE_CONTROL_UNIT"
}

# Stop claude-remote-control and remove its unit and enable links.
uninstall_feature_claude_remote_control() {
  local removed
  f_call uninstall_user_units removed -- "$CLAUDE_REMOTE_CONTROL_UNIT"
  [[ -z "$removed" ]] || info "Removed $removed"
  forget_across_steamos_updates claude_remote_control
}
