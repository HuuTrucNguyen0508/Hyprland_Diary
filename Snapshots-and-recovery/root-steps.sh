#!/usr/bin/bash
# Root half of apply.sh. root-steps.sh <limine|docker|recovery>; each step is safe to rerun.
set -Eeuo pipefail
export LC_ALL=C PATH=/usr/bin
OLD_LIMINE=b057606b26b377d561eeaa28332a729134c63aa458b803ee290e859671180f70f51bd1230516ddc3d2c07b9ee143f83d409ac41b270440a222426be74f1451e3
PKG=$HOME/Documents/Code/cachyos-recovery/.audit/pkg/cachyos-recovery-keeproot-2026.11.22-1-any.pkg.tar.zst
PKG_SHA=cba7502cae8ca23cc30ee257d35afee5d571dc53916144d4291173afc1be0847
BACKUP=/var/backups/recovery-work
SUFFIX=pre-subvol

say() { printf '\n== %s\n' "$*"; }
die() { printf 'STOP: %s\n' "$*" >&2; exit 1; }
sum() { b2sum < "$1" | cut -d' ' -f1; }
boot_order() { efibootmgr | sed -n 's/^BootOrder: //p'; }
second_entry() { grep -m1 -E '^ *//[^/]' /boot/limine.conf | tr -d ' '; }

step_limine() {
  say "Limine fallback"
  local src=/usr/share/limine/BOOTX64.EFI dst=/boot/EFI/BOOT/BOOTX64.EFI keep=/boot/EFI/limine-12.5.2/BOOTX64.EFI
  local order id
  order=$(boot_order)
  cp -n --preserve=timestamps /boot/limine.conf "$BACKUP/limine.conf" || true
  cp -n /etc/default/limine "$BACKUP/default-limine" || true

  if [[ ! -e $keep ]]; then
    [[ $(sum "$dst") == "$OLD_LIMINE" ]] || die "fallback is not the 12.5.2 binary that was tested"
    install -D -m644 "$dst" "$keep"
    sync "$keep"
  fi
  [[ $(sum "$keep") == "$OLD_LIMINE" ]] || die "known-good copy does not match"

  if ! efibootmgr | grep -q 'Limine 12.5.2 known good'; then
    efibootmgr --create-only --disk /dev/sda --part 1 --label 'Limine 12.5.2 known good' \
      --loader '\EFI\limine-12.5.2\BOOTX64.EFI' --unicode > /dev/null
    id=$(efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\).*Limine 12.5.2 known good.*/\1/p')
    efibootmgr -o "$order,$id" > /dev/null
  fi
  [[ $(boot_order) == "$order"* ]] || die "boot order changed"

  grep -q '^ENABLE_LIMINE_FALLBACK=' /etc/default/limine \
    || printf '\nENABLE_LIMINE_FALLBACK=yes\n' >> /etc/default/limine
  order=$(boot_order)
  if ! limine-install || [[ $(sum "$dst") != "$(sum "$src")" ]]; then
    install -m644 "$keep" "$dst" && sync "$dst" || die "could not restore the fallback, DO NOT REBOOT"
    efibootmgr -o "$order" > /dev/null
    die "fallback was not updated, old one restored"
  fi
  if [[ $(boot_order) != "$order" ]]; then
    efibootmgr -o "$order" > /dev/null
    [[ $(boot_order) == "$order" ]] || die "boot order changed and could not be restored"
  fi
  sync -f /boot
  echo "fallback now matches the limine package"
}

step_docker() {
  say "Docker subvolumes"
  if mountpoint -q /var/lib/docker && mountpoint -q /var/lib/containerd; then
    echo "already migrated"
    return 0
  fi
  local top=/run/recovery-work-top uuid n sub drop=10-requires-data-mount.conf
  local -a moved=()
  uuid=$(findmnt -no UUID /)
  for n in docker containerd; do
    [[ ! -e /var/lib/$n.$SUFFIX ]] || die "/var/lib/$n.$SUFFIX exists from an earlier run"
  done
  (( $(df --output=avail -B1 / | tail -n1) > 32212254720 )) || die "less than 30G free"

  systemctl stop docker.socket docker.service containerd.service
  revert() {
    trap - ERR EXIT
    set +e
    echo "FAILED, putting Docker back as it was" >&2
    local m
    for m in docker containerd; do
      mountpoint -q "/var/lib/$m" && umount "/var/lib/$m"
      rm -f "/etc/systemd/system/$m.service.d/$drop"
    done
    for m in "${moved[@]}"; do
      rmdir "/var/lib/$m" 2>/dev/null
      [[ -e /var/lib/$m ]] || mv -T "/var/lib/$m.$SUFFIX" "/var/lib/$m"
    done
    [[ -f $BACKUP/fstab.before-docker ]] && cp "$BACKUP/fstab.before-docker" /etc/fstab
    mountpoint -q "$top" && umount "$top"
    systemctl daemon-reload
    systemctl start containerd.service docker.socket docker.service
    exit 1
  }
  trap revert ERR EXIT

  ! pgrep -x 'containerd-shim.*' > /dev/null || die "a container shim is still running"
  ! findmnt -rn -o TARGET | grep -qE '^/var/lib/(docker|containerd)(/|$)' || die "something is still mounted inside"
  cp /etc/fstab "$BACKUP/fstab.before-docker"

  mkdir -p "$top"
  mount -o subvolid=5 "UUID=$uuid" "$top"
  for n in docker containerd; do
    sub=$top/@$n
    [[ -d $sub ]] || btrfs --quiet subvolume create "$sub"
    if [[ -n $(ls -A "$sub") ]]; then
      echo "finishing earlier copy of $n"
      rsync -aHAX --numeric-ids --delete "/var/lib/$n/" "$sub/"
    else
      echo "copying $n"
      cp -a --reflink=always "/var/lib/$n/." "$sub/"
    fi
    echo "verifying $n"
    diff=$(rsync -aHAXn --numeric-ids --delete --itemize-changes "/var/lib/$n/" "$sub/")
    [[ -z $diff ]] || { printf '%s\n' "$diff" | head -n 20; false; }
  done
  echo "comparing volume contents byte for byte"
  diff=$(rsync -aHAXnc --numeric-ids --delete --itemize-changes /var/lib/docker/volumes/ "$top/@docker/volumes/")
  [[ -z $diff ]] || { printf '%s\n' "$diff" | head -n 20; false; }
  sync -f "$top"
  umount "$top"

  for n in docker containerd; do
    mv -T "/var/lib/$n" "/var/lib/$n.$SUFFIX"
    moved+=("$n")
    mkdir -m700 "/var/lib/$n"
    printf 'UUID=%s /var/lib/%s btrfs subvol=/@%s,defaults,noatime,compress=zstd,nofail 0 0\n' "$uuid" "$n" "$n" >> /etc/fstab
    mkdir -p "/etc/systemd/system/$n.service.d"
    printf '[Unit]\nRequiresMountsFor=/var/lib/%s\n' "$n" > "/etc/systemd/system/$n.service.d/$drop"
  done
  systemctl daemon-reload
  for n in docker containerd; do
    mount "/var/lib/$n"
    [[ $(findmnt -no FSROOT "/var/lib/$n") == "/@$n" ]]
  done
  # Past this point Docker writes to the new subvolumes, so reverting would lose those writes.
  trap - ERR EXIT
  systemctl start containerd.service docker.socket docker.service
  echo "originals kept at /var/lib/{docker,containerd}.$SUFFIX"
}

step_recovery() {
  say "cachyos-recovery"
  local order entry tmp
  order=$(boot_order); entry=$(second_entry)
  tmp=$(mktemp -d)
  install -m600 "$PKG" "$tmp/${PKG##*/}"
  echo "$PKG_SHA  $tmp/${PKG##*/}" | sha256sum -c --quiet || die "package changed since it was tested"
  pacman -U --needed --noconfirm "$tmp/${PKG##*/}"
  rm -rf "$tmp"
  local target=/boot/EFI/Linux/cachyos-recovery.efi line
  # pacman ignores hook failures and --needed skips the hook on a rerun
  /usr/share/libalpm/scripts/cachyos-recovery-installer || die "recovery installer failed"
  [[ -s $target.extra.d/root.addon.efi ]] || die "installer did not write the root addon"
  cmp /usr/lib/cachyos-recovery/cachyos-recovery.efi "$target"
  # the installer only warns when this fails
  limine-entry-tool --add-efi "CachyOS Recovery" "$target" --overwrite --quiet || die "Limine entry update failed"
  line=$(grep -E '^[[:space:]]*(path|image_path):.*/EFI/Linux/cachyos-recovery\.efi(#[0-9a-f]+)?$' /boot/limine.conf) || die "no Limine entry"
  [[ $(wc -l <<< "$line") == 1 ]] || die "more than one Limine entry"
  [[ $line != *#* || ${line##*#} == "$(sum "$target")" ]] || die "Limine entry has a stale hash"
  [[ $(boot_order) == "$order"* ]] || die "boot order changed"
  [[ $(second_entry) == "$entry" ]] || die "default Limine entry moved"
  sync -f /boot
  echo "installed; default boot entry is still $entry"
}

main() {
  ((EUID == 0)) || die "needs root"
  [[ ! -e /var/lib/pacman/db.lck ]] || die "pacman is running"
  install -d -m700 "$BACKUP"
  local s
  for s in "$@"; do
    case $s in limine|docker|recovery) "step_$s" ;; *) die "unknown step $s" ;; esac
  done
  say "all requested steps finished"
}

main "$@"
