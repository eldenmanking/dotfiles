# Feature: keep `claude remote-control` running in ~/dotfiles as a login-*.service systemd user unit. See
# docs/features/claude.md.

CLAUDE_REMOTE_CONTROL_UNIT=login-claude-remote-control.service

# Install login-claude-remote-control.service into /etc (needs sudo) and enable it for every user, so
# `claude remote-control` runs in ~/dotfiles from each login, restarted whenever it exits, and keeps running through a
# light sleep. Needs the claude CLI on PATH; it isn't installed here.
#
# @machine any
# @os linux
# @gui any
# @requires link login_services
declare_claude_remote_control() {
  hook_units user --restart-on-change root/etc/systemd/user "$CLAUDE_REMOTE_CONTROL_UNIT"
}

# Start the unit now (one that changed was restarted already), warning if claude isn't on PATH yet: the unit then
# retries every 30 s until it is.
# Usage: post_claude_remote_control <os> <profile> <machine> <enabled> <changed>
post_claude_remote_control() {
  $DRY_RUN || require_commands systemctl
  has_user_session || $DRY_RUN || error "no systemd user session (log in graphically or via ssh, not su/sudo)"
  command -v claude >/dev/null 2>&1 \
    || warn "claude not found on PATH; install Claude Code and run 'claude remote-control' once to log in"
  run systemctl --user start "$CLAUDE_REMOTE_CONTROL_UNIT"
  info "claude remote-control runs in ~/dotfiles. Logs: journalctl --user -u $CLAUDE_REMOTE_CONTROL_UNIT"
}
