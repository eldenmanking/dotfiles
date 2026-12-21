# Feature: restore the last saved tmux sessions at login, with a login-*.service systemd user unit. See
# docs/features/linux.md.

# Link tmux-restore into ~/.local/bin and install login-tmux-restore.service into /etc (needs sudo), enabled for every
# user, so each login starts a tmux server with the last tmux-resurrect save restored, unless one is already running.
#
# @machine any
# @os linux
# @gui any
# @requires link tmux login_services
declare_tmux_restore() {
  hook_link home/.local/bin/tmux-restore
  hook_units user root/etc/systemd/user login-tmux-restore.service
}

# Say when the restore happens: not now, since a tmux server may be running or wanted empty.
# Usage: post_tmux_restore <os> <profile> <machine> <enabled> <changed>
post_tmux_restore() {
  info "Your last saved tmux sessions (prefix + C-s) are restored at your next login; run tmux-restore to restore them now."
}
