#!/usr/bin/env bash
# Install the now-loading Plymouth theme and rebuild the initramfs (Limine entries too).
# Run as root:  pkexec bash install.sh
# Undo:         pkexec plymouth-set-default-theme -R cachyos-bootanimation
set -euo pipefail

src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/theme"
dest=/usr/share/plymouth/themes/now-loading

if ((EUID != 0)); then
	echo "Run as root: pkexec bash $0" >&2
	exit 1
fi

rm -rf "$dest"
install -d -m 755 "$dest"
install -m 644 "$src"/now-loading.plymouth "$src"/now-loading.script "$src"/frame-*.png "$dest"/

# -R runs plymouth-update-initrd, which calls limine-mkinitcpio on this machine.
plymouth-set-default-theme -R now-loading
