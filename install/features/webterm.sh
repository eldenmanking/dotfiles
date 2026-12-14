# Feature: webterm, a browser shell served by ttyd and started on demand by systemd socket activation.
# The units go into /etc/systemd/user and are enabled globally, so both the units and their links are outside an
# encrypted home and the user manager starts the socket from boot. See docs/features/webterm.md.

WEBTERM_UNITS_SRC="root/etc/systemd/user"
WEBTERM_SOCKET="$DOTFILES_ROOT/$WEBTERM_UNITS_SRC/webterm.socket"
WEBTERM_SERVICES=(webterm.service webterm-ttyd.service)
WEBTERM_UNITS=(webterm.socket "${WEBTERM_SERVICES[@]}")
WEBTERM_STATE_DIR="$HOME/.local/state/webterm"
WEBTERM_CONF_DIR="$HOME/.config/webterm"
WEBTERM_ENV="$WEBTERM_CONF_DIR/env"
WEBTERM_TOKEN_FILE="$WEBTERM_CONF_DIR/token"
# webterm.service runs this; it ships with systemd.
WEBTERM_PROXYD=/usr/lib/systemd/systemd-socket-proxyd

TTYD_VERSION=1.7.7
TTYD_BIN="$LOCAL_BIN/ttyd"

# Look up the pinned static ttyd release asset for this machine.
# Usage: f_call ttyd_asset asset sha256
# Returns: asset sha256
#   asset: the release asset's file name
ttyd_asset() {
  case "$(uname -m)" in
    x86_64)  f_return asset=ttyd.x86_64  sha256=8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55 ;;
    aarch64|arm64) f_return asset=ttyd.aarch64 sha256=b38acadd89d1d396a0f5649aa52c539edbad07f4bc7348b27b4f4b7219dd4165 ;;
    *)       error "no ttyd build pinned for $(uname -m)" ;;
  esac
}

# Print the URL the socket serves the terminal on, under the secret token $1 if there is one.
# Usage: webterm_url <token>
webterm_url() {
  local token="$1" listen
  listen="$(sed -n 's/^ListenStream=//p' "$WEBTERM_SOCKET")"
  printf '%s' "http://$listen/${token:+$token/}"
}

# Print the saved token (the secret URL path), or a new random one if none is saved yet. The token keeps other sites
# (incl. DNS rebinding) from finding the shell. It is kept in its own file, not env, so env can be linked from the repo.
# Usage: webterm_token
webterm_token() {
  if [[ -f "$WEBTERM_TOKEN_FILE" ]]; then
    sed -n 's/^WEBTERM_TOKEN=//p' "$WEBTERM_TOKEN_FILE"
  else
    od -An -N16 -tx1 /dev/urandom | tr -d ' \n'
  fi
}

# Save token $1 to the token file, unless one is saved already.
# Usage: save_token <token>
save_token() {
  local token="$1"
  [[ ! -f "$WEBTERM_TOKEN_FILE" ]] || return 0
  run mkdir -p "$WEBTERM_CONF_DIR"
  (umask 077 && printf 'WEBTERM_TOKEN=%s\n' "$token" | write_file "$WEBTERM_TOKEN_FILE")
}

# Poke the socket once to prove activation works (it exits again when idle)
# Usage: check_socket_activation <url>
check_socket_activation() {
  local url="$1"
  if $DRY_RUN; then
    info "[dry-run] would check that $url answers"
  elif curl -fsS --noproxy '*' -o /dev/null --max-time 10 "$url"; then
    info "Check: $url answered, socket activation works."
  else
    warn "$url did not answer; see: journalctl --user -u webterm.service -u webterm-ttyd.service"
  fi
}

# Serve a shell in the browser on localhost: download ttyd next to the linked webterm scripts and install systemd user
# units into /etc (needs sudo) that start it on demand (see docs/features/webterm.md).
#
# @machine any
# @os linux
# @gui any
# @requires link
declare_webterm() {
  local asset sha256
  f_call ttyd_asset asset sha256
  hook_download 755 "$TTYD_BIN" "https://github.com/tsl0922/ttyd/releases/download/$TTYD_VERSION/$asset" "$sha256"
  hook_units user "$WEBTERM_UNITS_SRC" "${WEBTERM_UNITS[@]}"
}

# Build the page, save the URL token, then start the socket (restarting it if its unit changed: a socket that is
# already listening keeps its old address until restarted, which stops the services too, since they require it) and
# restart the services if they are running, so the new units and settings apply right away (open tabs reconnect on
# their own, their shells restarted). Then check that the URL answers. Needs a systemd user session.
# Usage: post_webterm <os> <profile> <machine> <enabled> <changed>
post_webterm() {
  local changed="$5" token url
  require_commands curl systemctl
  has_user_session || error "no systemd user session (log in graphically or via ssh, not su/sudo)"
  [[ -x "$WEBTERM_PROXYD" ]] || error "$WEBTERM_PROXYD not found"
  [[ -f "$WEBTERM_ENV" ]] || $DRY_RUN || error "$WEBTERM_ENV not found; run with --link first"

  run "$LOCAL_BIN/webterm-index" \
    || warn "could not build the webterm page; ttyd will serve its stock page"
  token="$(webterm_token)"
  save_token "$token"
  if [[ " $changed " == *" $USER_UNITS_DIR/webterm.socket "* ]]; then
    run systemctl --user restart webterm.socket
  else
    run systemctl --user start webterm.socket
  fi
  run systemctl --user try-restart "${WEBTERM_SERVICES[@]}"

  url="$(webterm_url "$token")"
  info "Installed. Open $url"
  info "(server starts on first visit, exits when idle)"
  check_socket_activation "$url"
}

# Remove the page webterm-index built, once ttyd and the units are gone. The URL token is kept.
# Usage: post_uninstall_webterm <os> <profile> <machine> <enabled> <removed>
post_uninstall_webterm() {
  if [[ -d "$WEBTERM_STATE_DIR" ]]; then
    run rm -rf "$WEBTERM_STATE_DIR"
  fi
  info "Removed webterm. Your URL token stays in $WEBTERM_TOKEN_FILE."
}
