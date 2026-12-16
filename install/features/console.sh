# Feature: copy the console keymap and keyboard module options into place.

# Files read at boot or in the initramfs are copied, not linked: an encrypted home isn't mounted yet.
CONSOLE_KEYMAP="root/usr/share/kbd/keymaps/us-caps.map"
CONSOLE_MODPROBE="root/etc/modprobe.d/hid_apple.conf"
CONSOLE_VCONSOLE="root/etc/vconsole.conf"

# Copy the us-caps console keymap and the hid_apple module option, and root/etc/vconsole.conf (which selects the
# keymap) only where there is none, it is a link from an older install, or it is already the repo's: one that is
# there already may hold the keymap chosen when installing Arch, which this leaves alone (and so never removes).
#
# @machine any
# @os arch
# @gui any
declare_console() {
  hook_file 644 "$CONSOLE_KEYMAP"
  hook_file 644 "$CONSOLE_MODPROBE"
  if [[ ! -e /etc/vconsole.conf || -L /etc/vconsole.conf ]] || cmp -s "$DOTFILES_ROOT/$CONSOLE_VCONSOLE" /etc/vconsole.conf
  then
    hook_file 644 "$CONSOLE_VCONSOLE"
  else
    info "Keeping /etc/vconsole.conf; set KEYMAP=us-caps there to use the keymap in the console"
  fi
}
