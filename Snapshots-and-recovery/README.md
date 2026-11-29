# Snapshots and recovery: Limine, cachyos-recovery, Docker

## Start here

This helps if you run CachyOS on Btrfs with Snapper, snap-pac and Limine, and want a broken update to be something you can roll back and then undo. It also covers why Docker should not live inside the root subvolume. Everything here was done on 22 November 2026 and checked after a reboot.

```bash
bootctl status | grep Product                      # expect Limine 12.11.1, or whatever pacman has now
efibootmgr | grep -E 'BootOrder|known good|Recovery'
findmnt /var/lib/docker; findmnt /var/lib/containerd # expect FSROOT /@docker and /@containerd
pacman -Q cachyos-recovery-keeproot
sudo snapper -c root list
```

## What I found first

The snapshot rules were already there: snap-pac takes a pre and post snapshot on every pacman transaction, and limine-snapper-sync puts them in the boot menu with matching kernels. `NUMBER_LIMIT` is 5, which keeps about a day of history at my update pace. I kept it at 5 on purpose.

Three problems sat underneath:

- The firmware booted `EFI/BOOT/BOOTX64.EFI`, a Limine 12.5.2 copy from August. Pacman updates `EFI/limine/limine_x64.efi`, which the firmware never used. Limine updates never reached the boot path.
- `/var/lib/docker` and `/var/lib/containerd` were ordinary directories inside `@`. Any rollback would also rewind every container database.
- Stock [cachyos-recovery](https://github.com/CachyOS/cachyos-recovery) (2026.11.22) deletes the old root after a rollback, so a rollback to the wrong snapshot cannot be undone. Worse, in a VM it bricked the system. When the chosen snapshot's initramfs failed to build, `limine-mkinitcpio-install` still exited 0. Recovery then deleted the current kernels as orphans, swapped the root, deleted the old one and reported success. The VM no longer booted.

## What changed

| Piece | Before | After |
|---|---|---|
| Firmware boot copy | Limine 12.5.2, never updated | Matches the package. `ENABLE_LIMINE_FALLBACK=yes` keeps it updated |
| Escape hatch | none | `EFI/limine-12.5.2/BOOTX64.EFI` as firmware entry "Limine 12.5.2 known good", last in BootOrder |
| Recovery | not installed | `cachyos-recovery-keeproot`, the official image with a patched script |
| Docker data | inside `@` | top-level `@docker` and `@containerd`, mounted from fstab |

The recovery patch ([keep-old-root.patch](keep-old-root.patch), 5 commits on top of upstream `da4d702`):

1. Before swapping roots, it takes a read-only snapshot of the current root as `@backup.<date>.<random>`. That snapshot shows up in the existing "Boot Btrfs snapshot" and "Rollback Btrfs snapshot" menus, so undo is just another rollback. Backups are never pruned automatically.
2. It checks that every kernel in the target snapshot got a kernel and an initramfs before anything is changed. This fixes the brick above.
3. A failed `/boot` delete or sync now fails the rollback instead of being ignored.
4. If copying and then reverting `/boot` both fail, it reports failure instead of "rollback completed, reboot?".

Gemini 4 Neon wrote the first commit. Codex reviewed three rounds and blocked twice, both times correctly.

## How it was tested

The UEFI VM used real OVMF, the real Limine packages, `limine-mkinitcpio-hook`, two kernels and a disk with this machine's subvolume layout. It ran at one CPU and idle priority while I was gaming.

- 237 checks: rollback, undo, undo in the same session, six chained rollbacks, kexec into a backup, and seven injected failures at each stage. Every injected fault asserts it was reached. That rule caught two tests that were passing for the wrong reason.
- The stock script failed the generator, `/boot` and revert tests. The patched one passed.
- The packaged image was driven through its real menu with keystrokes.
- My live `limine.conf` booted 20 of 20 on both Limine versions.

One VM trap is worth knowing. OVMF with KVM randomly stalled before or right after the bootloader loaded, with or without Limine. `-machine q35,accel=kvm,kernel-irqchip=split` fixed it completely. I nearly blamed Limine for it.

The Docker move was a cold reflink copy into new subvolumes. `rsync -aHAXn` showed no differences, and volume contents compared byte for byte before switching. The volume, image and container lists were identical afterwards. A rehearsal covered a failure after the switch and a clean revert.

## Live paths

Prefer live paths if these copies drift.

| Piece | Live path | Copy |
|---|---|---|
| Snapper retention | `/etc/snapper/configs/root` | [snapper-root.conf](snapper-root.conf) |
| Limine settings | `/etc/default/limine` | [default-limine](default-limine) |
| Docker mounts | `/etc/fstab` | [fstab-docker-lines](fstab-docker-lines) |
| Refuse to start without the mount | `/etc/systemd/system/{docker,containerd}.service.d/10-requires-data-mount.conf` | [docker-requires-mount.conf](docker-requires-mount.conf) |
| Recovery source | `~/Documents/Code/cachyos-recovery`, branch `feat/keep-old-root` | [keep-old-root.patch](keep-old-root.patch) |
| Recovery package recipe | `~/Documents/Code/cachyos-recovery/.audit/pkg/` | [PKGBUILD](PKGBUILD), [build-uki.sh](build-uki.sh), [95-recovery-install.hook](95-recovery-install.hook) |
| Host change scripts | `~/Documents/Code/cachyos-recovery/.audit/host/` | [apply.sh](apply.sh), [root-steps.sh](root-steps.sh), [move-docker.sh](move-docker.sh), [verify-boot.sh](verify-boot.sh) |

The package is named `cachyos-recovery-keeproot` and conflicts with `cachyos-recovery`, so `pacman -Syu` cannot swap in the stock one. It also means no upstream updates. `build-uki.sh` takes the official release image, checks its SHA-256 and appends one cpio holding the patched script to the initrd, so the kernel and every other file are upstream's.

## Commands

Undo a rollback from the recovery menu. Choose "Rollback Btrfs snapshot" and pick the newest `@backup.*`. The same works from "Boot Btrfs snapshot" if you want to look first.

If Limine itself breaks, press F11 at the MSI logo and pick "Limine 12.5.2 known good".

Rebuild after changing the script:

```bash
cd ~/Documents/Code/cachyos-recovery/.audit/pkg
bash build-uki.sh <lab-dir> ~/Documents/Code/cachyos-recovery .   # needs the extracted official image in <lab-dir>
makepkg -f && sudo pacman -U cachyos-recovery-keeproot-*.pkg.tar.zst
```

Remove old rollback backups by hand when you're sure:

```bash
sudo mount -o subvolid=5 /dev/sda2 /mnt && ls -d /mnt/@backup.* && sudo umount /mnt
```

## Gotchas

- A rollback to a snapshot taken before 22 November 2026 23:41 brings back an fstab without the Docker mounts. Docker would then start on the stale copy inside that snapshot.
- Limine remembers the last entry. After using Recovery, pick CachyOS once.
- The NVIDIA `nvidia-drm-crtc.h:371` flip-event warning at desktop start predates all of this. It also appears on 12.5.2 boots.
- `pgrep -x` with a pattern longer than 15 characters matches nothing as root. One guard in `root-steps.sh` silently did nothing because of it. Stopping Docker made it harmless here.

## Related

- [Administrative dialogs](../Loging%20screen%20and%20logout%20button/authentication-on-right-monitor/) explains why every root step here was a Polkit prompt on the right monitor.
- [Wuthering Waves](../Wuthering-Waves/) also deals with keeping heavy work off the machine while a game runs.
