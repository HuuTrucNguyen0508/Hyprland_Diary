#!/usr/bin/bash
# Read-only check of what the next boot will load.
set -uo pipefail
export LC_ALL=C PATH=/usr/bin
bad=0
check() { if [[ $2 == "$3" ]]; then echo "VERIFY-OK $1"; else echo "VERIFY-BAD $1 [$2] != [$3]"; bad=1; fi; }
sum() { b2sum < "$1" | cut -d' ' -f1; }
check "fallback is the packaged Limine" "$(sum /boot/EFI/BOOT/BOOTX64.EFI)" "$(sum /usr/share/limine/BOOTX64.EFI)"
check "limine_x64 is the packaged Limine" "$(sum /boot/EFI/limine/limine_x64.efi)" "$(sum /usr/share/limine/BOOTX64.EFI)"
check "known good is 12.5.2" "$(sum /boot/EFI/limine-12.5.2/BOOTX64.EFI)" b057606b26b377d561eeaa28332a729134c63aa458b803ee290e859671180f70f51bd1230516ddc3d2c07b9ee143f83d409ac41b270440a222426be74f1451e3
check "recovery image" "$(sum /boot/EFI/Linux/cachyos-recovery.efi)" "$(sum /usr/lib/cachyos-recovery/cachyos-recovery.efi)"
echo "addon cmdline: $(objcopy -O binary --only-section=.cmdline /boot/EFI/Linux/cachyos-recovery.efi.extra.d/root.addon.efi /dev/stdout 2>&1 | tr -d '\0')"
for c in EFI/limine EFI/limine-12.5.2 EFI/BOOT boot/limine boot limine; do
  [[ -e /boot/$c/limine.conf ]] && { echo "VERIFY-BAD shadowing config /boot/$c/limine.conf"; bad=1; }
done
n=0
while read -r ref; do
  p=${ref#boot():}; f=/boot${p%%#*}; n=$((n + 1))
  [[ -s $f ]] || { echo "VERIFY-BAD missing $f"; bad=1; continue; }
  [[ $p != *#* ]] || [[ $(sum "$f") == "${p##*#}" ]] || { echo "VERIFY-BAD hash $f"; bad=1; }
done < <(sed -nE 's/^[[:space:]]*(path|module_path|image_path|kernel_path):[[:space:]]*(boot\(\):.*)$/\2/p' /boot/limine.conf | sort -u)
echo "checked $n boot file references"
df -h /boot | tail -n1
echo "VERIFY-DONE bad=$bad"
echo "=== limine.conf"
cat /boot/limine.conf
echo "=== end limine.conf"
exit "$bad"
