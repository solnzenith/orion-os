#!/bin/bash
# Builds the Orion ISO. Run as root in a Debian 13 container with the repository at $PWD.
set -euo pipefail
repo=$PWD; work=/work; out=$repo/build; mkdir -p "$out" "$work"
echo 'deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware' >/etc/apt/sources.list.d/all.list
apt-get update -q
apt-get install -yq --no-install-recommends live-build debootstrap ca-certificates curl cmake g++ make pkg-config qt6-base-dev qt6-declarative-dev libgl-dev xorriso squashfs-tools mtools dosfstools python3 rsync file shellcheck fonts-inter grub-pc-bin grub-efi-amd64-bin cpio
echo "== Native core"
cmake -S core -B /tmp/core -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build /tmp/core -j"$(nproc)"
overlay=/tmp/overlay; rm -rf $overlay; mkdir -p $overlay
DESTDIR=$overlay cmake --install /tmp/core >/dev/null
rsync -a --exclude boot-theme system/ $overlay/
qmldir=$overlay/usr/lib/x86_64-linux-gnu/qt6/qml/Orion; mkdir -p "$qmldir"; rsync -a qml/Orion/ "$qmldir/"
cp system/usr/share/icons/Orion/scalable/apps/orion-logo.svg $overlay/etc/calamares/branding/orion/logo.svg
python3 tools/make_desktop.py $overlay
curl -fsSL https://dl.flathub.org/repo/flathub.flatpakrepo -o $overlay/usr/share/orion/flathub.flatpakrepo
chmod 755 $overlay/usr/lib/orion/* $overlay/usr/bin/*
install -d $overlay/usr/share/wine/mono $overlay/usr/share/wine/gecko
curl -fsSL https://dl.winehq.org/wine/wine-mono/9.4.0/wine-mono-9.4.0-x86.msi -o $overlay/usr/share/wine/mono/wine-mono-9.4.0-x86.msi
for a in x86 x86_64; do curl -fsSL https://dl.winehq.org/wine/wine-gecko/2.47.4/wine-gecko-2.47.4-$a.msi -o $overlay/usr/share/wine/gecko/wine-gecko-2.47.4-$a.msi; done
tar -C $overlay --exclude=usr/share/wine -czf "$out/overlay.tar.gz" .
[ "${OVERLAY_ONLY:-}" = 1 ] && exit 0

echo "== Image"
cd $work
lb config noauto --distribution trixie --architectures amd64 --archive-areas "main contrib non-free non-free-firmware" \
    --binary-images iso-hybrid --bootloaders "grub-pc,grub-efi" --debian-installer none --backports true --security true --updates true \
    --apt-recommends false --firmware-chroot false --memtest none --checksums sha256 --zsync false --cache false \
    --chroot-squashfs-compression-type zstd --chroot-squashfs-compression-level 19 \
    --iso-volume ORION --iso-application "Orion OS" --iso-publisher "Orion OS" --image-name orion \
    --bootappend-live "boot=live components quiet splash loglevel=3 systemd.show_status=false rd.udev.log_level=3 vt.global_cursor_default=0 username=orion user-fullname=Orion hostname=orion"
grep -v '^#' "$repo/iso/packages.list" | tr ' ' '\n' | sed '/^$/d' >config/package-lists/orion.list.chroot
mkdir -p config/hooks/normal config/includes.chroot config/bootloaders
install -m755 "$repo"/iso/hooks/*.hook.chroot config/hooks/normal/
rsync -a $overlay/ config/includes.chroot/
# Boot menu: Orion's background and a short wait.
for b in grub-pc grub-efi; do [ -d /usr/share/live/build/bootloaders/$b ] && cp -rL /usr/share/live/build/bootloaders/$b config/bootloaders/; done
mkdir -p config/bootloaders/grub-pc; find config/bootloaders -name 'splash.*' -delete
cp "$repo/system/boot-theme/background.png" config/bootloaders/grub-pc/splash.png
if [ -d config/bootloaders/grub-pc/live-theme ]; then cp "$repo/iso/theme.txt" config/bootloaders/grub-pc/live-theme/theme.txt; fi
grep -rl 'timeout' config/bootloaders 2>/dev/null | xargs -r sed -i 's/^\(\s*set timeout=\).*/\14/'
for d in config/bootloaders/*; do echo "-- $d"; ls -R "$d"; done; cat config/bootloaders/grub-pc/*.cfg 2>/dev/null | head -80
lb build 2>&1 | tee "$out/lb.log" | grep -E '^(==|E:|W: |P: Begin|-- )|Unable|rror' | head -400 || true
iso=$(ls orion*.iso | head -1)
cp "$iso" "$out/orion-os-1.0-amd64.iso"; cp chroot.packages.install "$out/packages.txt" 2>/dev/null || true
cp -L binary/live/vmlinuz* "$out/vmlinuz"; cp -L binary/live/initrd* "$out/initrd"
tail -60 "$out/lb.log" >"$out/lb-tail.txt"
(cd "$out" && sha256sum *.iso >SHA256SUMS && ls -la)
