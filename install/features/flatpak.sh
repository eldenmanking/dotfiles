# Feature: flatpak app installs from flathub (steamos).

# Flatpak app list (flathub app IDs)
FLATPAK_APPS=(
  "org.gnome.Boxes"                                             # virtual machines
  "com.google.Chrome"                                           # web browser
  "com.discordapp.Discord"                                      # social media
  "io.github.pwr_solaar.solaar"                                 # logitech pairing software
)

# Install the flathub apps in FLATPAK_APPS per-user, so no root is needed on the read-only rootfs.
#
# @machine any
# @os linux
# @gui desktop
declare_flatpak() {
  if ! command -v flatpak &>/dev/null; then
    warn "flatpak command not found, skipping flatpak setup."
    return
  fi
  hook_package flatpak "${FLATPAK_APPS[@]}"
}
