# Feature: copy a WirePlumber rule into /etc that picks the default audio output.

# Copied, not linked: WirePlumber reads it at boot, before an encrypted home is unlocked.
AUDIO_OUTPUT_SRC="root/etc/wireplumber/wireplumber.conf.d"
AUDIO_OUTPUT_DST="/etc/wireplumber/wireplumber.conf.d"
AUDIO_OUTPUT_GLOB="60-audio-output.conf"

# Copy the rule (replacing any old symlink), which makes the Cosmos 4K SE projector's HDMI speakers the default
# output over the built-in speakers, keep it across SteamOS updates, then restart WirePlumber so it applies now.
#
# @machine any
# @os linux
# @gui any
feature_audio_output() {
  local changed
  f_call install_system_dir changed -- audio_output "$DOTFILES_ROOT/$AUDIO_OUTPUT_SRC" "$AUDIO_OUTPUT_GLOB" \
    "$AUDIO_OUTPUT_DST"
  [[ -n "$changed" ]] || return 0
  restart_wireplumber
}

# Remove the rule, stop keeping it across SteamOS updates, then restart WirePlumber.
uninstall_feature_audio_output() {
  local removed
  f_call uninstall_system_dir removed -- audio_output "$DOTFILES_ROOT/$AUDIO_OUTPUT_SRC" "$AUDIO_OUTPUT_GLOB" \
    "$AUDIO_OUTPUT_DST"
  [[ -n "$removed" ]] || return 0
  restart_wireplumber
}

# Restart the user's WirePlumber, if it runs, so it reads its rules again (audio stops for a moment).
# Usage: restart_wireplumber
restart_wireplumber() {
  systemctl --user is-active --quiet wireplumber 2>/dev/null || return 0
  info "Restarting WirePlumber..."
  run systemctl --user restart wireplumber
}
