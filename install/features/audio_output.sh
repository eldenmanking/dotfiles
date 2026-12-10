# Feature: copy a WirePlumber rule into /etc that picks the default audio output.

# Copied, not linked: WirePlumber reads it at boot, before an encrypted home is unlocked.
AUDIO_OUTPUT_SRC="root/etc/wireplumber/wireplumber.conf.d"
AUDIO_OUTPUT_DST="/etc/wireplumber/wireplumber.conf.d"
AUDIO_OUTPUT_GLOB="60-audio-output.conf"

# Copy the rule (replacing any old symlink), which makes the Cosmos 4K SE projector's HDMI speakers the default
# output over the built-in speakers, and keep it across SteamOS updates. WirePlumber isn't restarted: that drops the
# audio streams of running apps, and some (Celeste) never reopen them. The rule applies from the next boot.
#
# @machine any
# @os linux
# @gui any
feature_audio_output() {
  local changed
  f_call install_system_dir changed -- audio_output "$DOTFILES_ROOT/$AUDIO_OUTPUT_SRC" "$AUDIO_OUTPUT_GLOB" \
    "$AUDIO_OUTPUT_DST"
  [[ -n "$changed" ]] || return 0
  info "The new audio output priorities apply from the next boot (or: systemctl --user restart wireplumber)"
}

# Remove the rule and stop keeping it across SteamOS updates; like the install, it applies from the next boot.
uninstall_feature_audio_output() {
  local removed
  f_call uninstall_system_dir removed -- audio_output "$DOTFILES_ROOT/$AUDIO_OUTPUT_SRC" "$AUDIO_OUTPUT_GLOB" \
    "$AUDIO_OUTPUT_DST"
  [[ -n "$removed" ]] || return 0
  info "The default audio output priorities return at the next boot"
}

