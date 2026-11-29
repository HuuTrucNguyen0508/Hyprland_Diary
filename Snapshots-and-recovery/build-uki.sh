#!/usr/bin/bash
# Official release image + one overlaid file (the patched script).
set -euo pipefail
L=$1; R=$2; P=$3
echo "e4c824d3ecf1ce1cb85407e4e876d6c9246de4ace990e56be3abbf5b99513a02  $L/dl/cachyos-recovery.efi" | sha256sum -c --quiet
test -z "$(git -C "$R" status --porcelain -- mkosi.extra)"
d=$(mktemp -d "$L/run/overlay.XXXX")
install -d -m755 "$d/usr" "$d/usr/local" "$d/usr/local/bin"
install -m755 "$R/mkosi.extra/usr/local/bin/cachyos-recovery" "$d/usr/local/bin/cachyos-recovery"
(cd "$d" && find usr -print0 | sort -z | cpio --null -o -H newc -R 0:0 --quiet) > "$d.cpio"
cat "$L/uki/initrd" "$d.cpio" > "$d.initrd"
"$L/root/usr/bin/ukify" build \
  --linux="$L/uki/linux" --initrd="$d.initrd" \
  --cmdline=quiet --os-release=@"$L/uki/osrel" --uname="$(tr -d '\0' < "$L/uki/uname")" \
  --stub=/usr/lib/systemd/boot/efi/linuxx64.efi.stub \
  --output="$P/cachyos-recovery.efi"
