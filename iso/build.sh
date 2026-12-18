#!/bin/bash
# Builds the Orion ISO. Run as root in a Debian 13 container with the repository at $PWD.
set -Eeuo pipefail
trap 'echo "build.sh stopped at line $LINENO: $BASH_COMMAND"' ERR
repo=$PWD; work=/work; out=$repo/build; mkdir -p "$out" "$work"
echo 'deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware' >/etc/apt/sources.list.d/all.list
apt-get update -q
apt-get install -yq --no-install-recommends live-build debootstrap ca-certificates curl cmake g++ make pkg-config libvulkan-dev qt6-base-dev qt6-declarative-dev libgl-dev gnupg xorriso squashfs-tools mtools dosfstools python3 rsync file shellcheck fonts-inter grub-pc-bin grub-efi-amd64-bin cpio
echo "== Native core"
cmake -S core -B /tmp/core -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build /tmp/core -j"$(nproc)"
overlay=/tmp/overlay; rm -rf $overlay; mkdir -p $overlay
DESTDIR=$overlay cmake --install /tmp/core >/dev/null
rsync -a --exclude boot-theme system/ $overlay/
gcc -O2 -fPIC -shared -Wall -o $overlay/usr/lib/orion/liborion-share.so core/wine/share.c
gcc -O2 -Wall -o $overlay/usr/lib/orion/orion-gpu core/wine/gpu.c -ldl
echo "== Fast graphics for Windows apps"
# 2.7 and not 3: the newer one leaves out many graphics chips that people still use.
dx=2.7.1; curl -fsSL "https://github.com/doitsujin/dxvk/releases/download/v$dx/dxvk-$dx.tar.gz" -o /tmp/dxvk.tar.gz
echo "d85ce7c79f57ecd765aaa1b9e7007cb875e6fde9f6d331df799bce73d513ce87  /tmp/dxvk.tar.gz" | sha256sum -c
rm -rf /tmp/dxvk; mkdir /tmp/dxvk; tar -xzf /tmp/dxvk.tar.gz -C /tmp/dxvk --strip-components=1
for a in x64 x32; do for f in d3d9 d3d10core d3d11 dxgi; do install -Dm644 /tmp/dxvk/$a/$f.dll $overlay/usr/share/orion/dxvk/$a/$f.dll; done; done
echo $dx >$overlay/usr/share/orion/dxvk/version
echo "== Title bars"
apt-get install -yq --no-install-recommends wayfire-dev libpango1.0-dev libxcb1-dev >/tmp/wm.log 2>&1 || tail -20 /tmp/wm.log
gcc -O2 -Wall -o $overlay/usr/lib/orion/orion-xarea core/wine/area.c -lxcb
sh wm/build.sh $overlay
qmldir=$overlay/usr/lib/x86_64-linux-gnu/qt6/qml/Orion; mkdir -p "$qmldir"; rsync -a qml/Orion/ "$qmldir/"
cp system/usr/share/icons/Orion/scalable/apps/orion-logo.svg $overlay/etc/calamares/branding/orion/logo.svg
python3 tools/make_desktop.py $overlay
python3 tools/app_art.py $overlay
chmod 755 $overlay/usr/lib/orion/* $overlay/usr/bin/*
install -d $overlay/usr/share/wine/mono $overlay/usr/share/wine/gecko
# The add-on Wine 12.0 asks for, by the checksum Wine itself expects.
curl -fsSL https://dl.winehq.org/wine/wine-mono/11.3.0/wine-mono-11.3.0-x86.msi -o $overlay/usr/share/wine/mono/wine-mono-11.3.0-x86.msi
echo "df2dfc1665c2511882e7cabd56eafd0c0a3d94e5a7e86f969277f6c189d418d3  $overlay/usr/share/wine/mono/wine-mono-11.3.0-x86.msi" | sha256sum -c
mkdir -p $overlay/usr/share/keyrings; curl -fsSL https://dl.winehq.org/wine-builds/winehq.key -o $overlay/usr/share/keyrings/orion-winehq.asc
gpg --show-keys --with-colons $overlay/usr/share/keyrings/orion-winehq.asc | grep -q '^fpr:::::::::D43F640145369C51D786DDEA76F1A20FF987672F:'   # really theirs
for a in x86 x86_64; do curl -fsSL https://dl.winehq.org/wine/wine-gecko/2.47.4/wine-gecko-2.47.4-$a.msi -o $overlay/usr/share/wine/gecko/wine-gecko-2.47.4-$a.msi; done
echo "== A free font with the letter widths of Windows' own"
curl -fsSL https://github.com/microsoft/Selawik/releases/download/1.01/Selawik_Release.zip -o /tmp/selawik.zip
echo "3f62c51e05e3b5a1e6241cf92a371f0be2ea1183aa87b30718bbd40832a8d423  /tmp/selawik.zip" | sha256sum -c
apt-get install -yq --no-install-recommends python3-fonttools >/dev/null
rm -rf /tmp/selawik; mkdir /tmp/selawik; bsdtar -xf /tmp/selawik.zip -C /tmp/selawik 2>/dev/null || python3 -I -m zipfile -e /tmp/selawik.zip /tmp/selawik
python3 tools/ui_font.py "$(dirname "$(find /tmp/selawik -name selawk.ttf | head -1)")" $overlay/usr/share/fonts/truetype/orion
chown -R root:root $overlay
tar -C $overlay --exclude=usr/share/wine -czf "$out/overlay.tar.gz" .
bash iso/make_deb.sh $overlay "1.0.${ORION_BUILD:-0}" "$out" "${ORION_REPO_ID:-1500565477}"
[ "${OVERLAY_ONLY:-}" = 1 ] && exit 0

echo "== Image"
cd $work
lb config noauto --distribution trixie --architectures amd64 --archive-areas "main contrib non-free non-free-firmware" \
    --binary-images iso-hybrid --bootloaders "grub-pc,grub-efi" --debian-installer none --backports true --security true --updates true \
    --apt-recommends false --firmware-chroot false --memtest none --checksums sha256 --zsync false --cache false \
    --chroot-squashfs-compression-type zstd --chroot-squashfs-compression-level 15 \
    --iso-volume ORION --iso-application "Orion OS" --iso-publisher "Orion OS" --image-name orion \
    --bootappend-live "boot=live components quiet splash loglevel=3 systemd.show_status=false rd.udev.log_level=3 vt.global_cursor_default=0 username=orion user-fullname=Orion hostname=orion"
grep -v '^#' "$repo/iso/packages.list" | tr ' ' '\n' | sed '/^$/d' >config/package-lists/orion.list.chroot
mkdir -p config/hooks/normal config/includes.chroot config/bootloaders config/includes.chroot_before_packages/etc/dpkg/dpkg.cfg.d
echo force-unsafe-io >config/includes.chroot_before_packages/etc/dpkg/dpkg.cfg.d/orion-build   # no need to survive a power cut while building
install -m755 "$repo"/iso/hooks/*.hook.chroot config/hooks/normal/
mkdir -p config/includes.chroot/usr/share config/includes.chroot/etc config/includes.chroot/var/cache/orion/current
rsync -a $overlay/usr/share/wine config/includes.chroot/usr/share/; rsync -a $overlay/etc/calamares config/includes.chroot/etc/
cp "$out"/orion-desktop_*.deb config/includes.chroot/var/cache/orion/current/; install -m755 "$repo"/iso/slim-wine.sh config/includes.chroot/var/cache/orion/
# Boot menu: Orion's own entries, colours and a short wait, laid over live-build's templates.
mkdir -p config/bootloaders/grub-pc/live-theme
cp "$repo"/iso/grub/*.cfg config/bootloaders/grub-pc/
cp "$repo/iso/theme.txt" config/bootloaders/grub-pc/live-theme/theme.txt
cp "$repo/system/boot-theme/background.png" config/bootloaders/grub-pc/splash.png
lb build 2>&1 | tee "$out/lb.log" | grep --line-buffered -E '^(==|E:|W: |P: Begin|-- )|Unable|rror' || true
ls orion*.iso >/dev/null 2>&1 || { tail -80 "$out/lb.log"; tail -60 "$out/lb.log" >"$out/lb-tail.txt"; echo 'live-build made no ISO'; exit 1; }
iso=$(ls orion*.iso | head -1)
cp "$iso" "$out/orion-os-1.0-amd64.iso"; cp chroot.packages.install "$out/packages.txt" 2>/dev/null || true
cp -L binary/live/vmlinuz* "$out/vmlinuz"; cp -L binary/live/initrd* "$out/initrd"
tail -60 "$out/lb.log" >"$out/lb-tail.txt"
(cd "$out" && sha256sum *.iso >SHA256SUMS && ls -la)
