# Plymouth boot splash: "Now Loading"

## Start here

This helps if you want an animated clip as your Linux boot splash, played at its real speed and centred on every monitor, and you want to test it in a VM before you reboot.

Current behaviour: from the moment the initramfs starts until the SDDM greeter takes over (about 6 s here), both monitors show a cream screen with a small sleepy fox-eared character in the middle. It chews and flops its ears in a 1.35 s loop. The same splash shows on shutdown and reboot.

Sanity checks:

```sh
plymouth-set-default-theme                       # now-loading
ls /usr/share/plymouth/themes/now-loading | wc -l   # 29 (27 frames, .plymouth, .script)
journalctl -b -u plymouth-start --no-pager       # "Started Show Plymouth Boot Screen."
```

Undo (back to the CachyOS animation):

```sh
pkexec plymouth-set-default-theme -R cachyos-bootanimation
```

## Opening

Added November 2026. The machine already booted with Plymouth (`splash` on the kernel command line, `plymouth` hook in mkinitcpio) using CachyOS's `cachyos-bootanimation` theme. I swapped it for a "Now Loading…" GIF that kuu (POSSESSION3939 on X) posted on 2 November 2026: <https://x.com/POSSESSION3939/status/2117332868502630736>.

The artwork is not in this repo. `make_frames.py` regenerates the frames from the clip, so download it yourself if you want to rebuild.

## What shipped

| Piece | Choice | Why |
|---|---|---|
| Plugin | `script`, not `two-step` | `two-step` throbbers always stretch the whole frame set over 2.0 s (`THROBBER_DURATION` in `ply-throbber.c`). The clip is 27 frames at 20 fps (1.35 s), so it would play 48% slow. The script plugin redraws at 50 Hz and the script picks `Math.Int(tick * 20 / 50) % 27`. |
| Multi-monitor | Centre on `Window.GetWidth() / 2` | The script plugin centres each display inside the largest one (`script-lib-sprite.c`), so one sprite lands in the middle of both the 3440×1440 AW and the 2560×1440 ASUS. |
| Background | Cream `#F0E4C5`, sampled from the clip | Picked over the greeter's dark surface (`#0e0e12`, the brown "zzz" disappears) and the greeter wallpaper (frozen inside the initramfs, never follows wallpaper changes). |
| Frames | 27 transparent PNGs, 426×660, cropped from 1280×1280 | See below. 3.6 MB in the theme folder. |
| Prompts | Message, password and question callbacks | No LUKS here, but an fsck message or a password request still shows as brown text under the fox instead of vanishing. |

### How the frames are made

`make_frames.py` decodes the MP4 with ffmpeg and builds an alpha channel per frame:

1. Flood-fill from the frame border through pixels close to the cream (max channel difference under 90). That region is "outside".
2. Outside pixels get colour-to-alpha against the cream, so the anti-aliased rim of the outline stays soft. Differences of 8 or less are H.264 noise and become fully transparent.
3. Everything the dark outline encloses stays fully opaque. The first try unmixed every pixel, and the grey hair went see-through on a dark background.
4. Crop to the union of all frames plus 8 px.

The result looks right on any background, so swapping the background colour is a one-line change in `now-loading.script` plus a rebuild.

## Live paths

Prefer live paths if the copies here drift.

| Piece | Path |
|---|---|
| Working copy (source clip, frame builder, theme, installer) | `~/Documents/Code/plymouth-now-loading/` |
| Installed theme | `/usr/share/plymouth/themes/now-loading/` |
| Default theme setting | `/etc/plymouth/plymouthd.conf` (`Theme=now-loading`) |
| Initramfs images | `/boot/<machine-id>/linux-cachyos{,-lts}/initramfs`, written by `limine-mkinitcpio` |

## Commands

Rebuild the frames and reinstall:

```sh
cd ~/Documents/Code/plymouth-now-loading
python3 -I make_frames.py          # needs source/now-loading.mp4, numpy, Pillow
pkexec bash "$PWD/install.sh"      # copy theme, set default, rebuild both kernels' initramfs
```

`plymouth-set-default-theme -R` calls `plymouth-update-initrd`, which runs `limine-mkinitcpio` on CachyOS. That updates `/boot/limine.conf` too. Plain `mkinitcpio -P` does not, and the `/usr/local/bin/mkinitcpio` wrapper warns about that.

### Test in a VM before rebooting

No root needed except for installing `qemu-base`. Build a throwaway initramfs whose plymouth hook reads the theme from the working copy, then boot the host kernel in QEMU with no root disk. systemd waits 90 s for the missing root, so Plymouth keeps animating.

```sh
mkdir -p vmtest/hooks/install && cd vmtest
cp ../plymouthtest.initcpio-install hooks/install/plymouthtest
printf '[Daemon]\nTheme=now-loading\n' > plymouthd.conf
printf 'MODULES=(bochs)\nHOOKS=(base systemd modconf keyboard plymouthtest)\nCOMPRESSION=cat\n' > test.conf
NL_THEME_SRC=~/Documents/Code/plymouth-now-loading/theme NL_CONF=$PWD/plymouthd.conf \
  /usr/bin/mkinitcpio -c test.conf -D $PWD/hooks -D /usr/lib/initcpio -k "$(uname -r)" -g test.img

qemu-system-x86_64 -enable-kvm -m 2048 -display none -device VGA,edid=on,xres=1920,yres=1080 \
  -kernel /usr/lib/modules/$(uname -r)/vmlinuz -initrd test.img \
  -append "quiet splash root=/dev/disk/by-label/NOPE console=ttyS0 plymouth.ignore-serial-consoles plymouth.debug=stream:/dev/ttyS0" \
  -monitor unix:mon.sock,server,nowait -serial file:serial.log -daemonize -pidfile qemu.pid
# after ~9 s, from the same directory:
echo "screendump $PWD/shot.ppm" | socat - UNIX-CONNECT:mon.sock
```

Gotchas from the first runs:

- Without `plymouth.ignore-serial-consoles`, `console=ttyS0` makes Plymouth fall back to text and the screen keeps the SeaBIOS banner.
- QEMU changes to `/` when it daemonizes, so `screendump` needs an absolute path.
- UNIX socket paths must stay under 108 bytes. Use a relative `mon.sock`.

Measured in the VM: 12 screendumps 125 ms apart each matched a source frame with mean error 0.4/255, stepping 2 or 3 frames each time (20 fps).

## Copies in this folder

| File | What it is |
|---|---|
| `now-loading.plymouth` | Theme descriptor (script plugin, Noto Sans 16 for prompts) |
| `now-loading.script` | Animation timing, centring, message and password callbacks |
| `make_frames.py` | MP4 to transparent cropped PNG frames |
| `install.sh` | Root installer: copies the theme and runs `plymouth-set-default-theme -R` |
| `plymouthtest.initcpio-install` | Copy of Arch's plymouth install hook that takes the theme from `$NL_THEME_SRC` and `plymouthd.conf` from `$NL_CONF`, for the VM test |

## Related

- [Folio greeter](../Loging%20screen%20and%20logout%20button/folio-greeter/): the SDDM screen that follows this splash
- [Snapshots and recovery](../Snapshots-and-recovery/): Limine and `limine-mkinitcpio` background
