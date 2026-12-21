# SteamOS.
# Usage: f_call os_steamos description platforms machines
# Returns: description platforms machines
os_steamos() {
  f_return description="SteamOS: per-user installs for the read-only rootfs"
  f_return platforms="steamos"
  f_return machines="generic framework16"
}

# The machine-specific features in these lists (an @machine other than any, e.g. orei_switch) are left out by --all on
# other machines (see machine_supported); naming one still runs it, with a warning.

# SteamOS desktop (KDE and Game Mode), plus webterm.
# Usage: f_call os_steamos_desktop features gui optional link_paths
# Returns: features gui optional link_paths
os_steamos_desktop() {
  # distrobox is near the end since it leaves you in the new container's shell; steamos_xclip and
  # steamos_make follow it to reuse that container instead of downloading another image.
  f_return features="link neovim starship tmux claude gitconfig flatpak desktop_settings steam steamgrid udev tmpfiles logind font webterm login_services tmux_restore claude_remote_control hdmi_audio_fix audio_output orei_switch light_sleep quiet_slow_charger charge_limit steamos_shortcuts tailscale distrobox steamos_xclip steamos_make steamos_arch_vm steamos_vm"
  f_return gui="kde"
  # claude_remote_control lets cloud sessions run commands here, so it runs only when named, like tailscale.
  f_return optional="steamgrid tailscale claude_remote_control steamos_arch_vm steamos_vm"
  # Link the shell startup files rather than running the shell and zsh features. zsh plugins load from
  # /usr/share/zsh/plugins when present and are skipped otherwise.
  f_return link_paths="${LINK_COMMON_PATHS[*]} ${LINK_SHELL_PATHS[*]} ${LINK_STEAMOS_PATHS[*]} ${LINK_WEBTERM_PATHS[*]}"
}

# SteamOS terminal setup, with the shell startup files linked.
# Usage: f_call os_steamos_minimal features gui optional link_paths
# Returns: features gui optional link_paths
os_steamos_minimal() {
  f_return features="link neovim starship $FEATURES_TOOLS login_services tmux_restore $FEATURES_SYSTEM orei_switch light_sleep quiet_slow_charger charge_limit tailscale"
  f_return gui="none"
  # tailscale logs in to your tailnet, so it runs only when named.
  f_return optional="tailscale"
  f_return link_paths="${LINK_COMMON_PATHS[*]} ${LINK_SHELL_PATHS[*]}"
}
