# Feature: the shared base of the login-*.service systemd user units, which run a command from each login, outside the
# slices a light sleep freezes, retrying while an encrypted home is still locked. Features that install one (e.g.
# claude_remote_control, tmux_restore) require it. See docs/features/linux.md.

LOGIN_SERVICES_BIN="root/opt/dotfiles/bin/login-service"
LOGIN_SERVICES_DROPIN="root/etc/systemd/user/login-.service.d/dotfiles.conf"

# Copy login-service, which the units run their commands through, into /opt/dotfiles/bin and the drop-in every
# login-*.service shares into /etc/systemd/user (needs sudo).
#
# @machine any
# @os linux
# @gui any
declare_login_services() {
  hook_file 755 "$LOGIN_SERVICES_BIN"
  hook_file 644 "$LOGIN_SERVICES_DROPIN"
}
