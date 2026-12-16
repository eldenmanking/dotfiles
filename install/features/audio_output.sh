# Feature: copy a WirePlumber rule into /etc that picks the default audio output.

# Copied, not linked: WirePlumber reads it at boot, before an encrypted home is unlocked.
AUDIO_OUTPUT_SRC="root/etc/wireplumber/wireplumber.conf.d"
AUDIO_OUTPUT_DST="/etc/wireplumber/wireplumber.conf.d"
AUDIO_OUTPUT_GLOB="60-audio-output.conf"

# Copy the rule (replacing any old symlink), which makes the Cosmos 4K SE projector's HDMI speakers the default
# output over the built-in speakers. WirePlumber isn't restarted: that drops the audio streams of running apps, and some
# (Celeste) never reopen them. The rule applies from the next boot.
#
# @machine any
# @os linux
# @gui any
declare_audio_output() {
  hook_files 644 "$AUDIO_OUTPUT_SRC" "$AUDIO_OUTPUT_DST" "$AUDIO_OUTPUT_GLOB"
}

# Say when the new rule applies, if it changed.
# Usage: post_audio_output <os> <profile> <machine> <enabled> <changed>
post_audio_output() {
  local changed="$5"
  [[ -n "$changed" ]] || return 0
  info "The new audio output priorities apply from the next boot (or: systemctl --user restart wireplumber)"
}

# Say when the default priorities return, if the rule was removed; like the install, it applies from the next boot.
# Usage: post_uninstall_audio_output <os> <profile> <machine> <enabled> <removed>
post_uninstall_audio_output() {
  local removed="$5"
  [[ -n "$removed" ]] || return 0
  info "The default audio output priorities return at the next boot"
}
