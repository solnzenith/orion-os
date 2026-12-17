#!/bin/bash
# make_deb.sh <overlay> <version> <output dir> <repository id> : packs Orion itself as one Debian package,
# so installed PCs can update in place.
set -euo pipefail
overlay=$1 ver=$2 out=$3 repo=$4 here=$(dirname "$0")
p=$(mktemp -d); chmod 755 "$p"
rsync -a --exclude /etc --exclude /usr/share/wine "$overlay/" "$p/"
# Files in /etc may belong to other packages or be changed by the owner, so orion-etc places them.
mkdir -p "$p/usr/share/orion/etc" "$p/DEBIAN"; rsync -a --exclude /calamares "$overlay/etc/" "$p/usr/share/orion/etc/"
echo "$ver" >"$p/usr/share/orion/version"
# By number, not by name: an account name can change, and a stranger could then register the old one.
echo "https://api.github.com/repositories/$repo/releases/tags/updates" >"$p/usr/share/orion/update-source"
deps=$(grep -v '^#' "$here/orion-depends.list" | tr -s ' \n' '\n' | sed '/^$/d' | paste -sd, | sed 's/,/, /g')
cat >"$p/DEBIAN/control" <<EOF
Package: orion-desktop
Version: $ver
Architecture: amd64
Maintainer: Orion OS <builder@orion-os.invalid>
Section: metapackages
Priority: optional
Depends: $deps
Description: The Orion desktop, its apps and its settings
EOF
install -m755 "$here/postinst" "$p/DEBIAN/postinst"
deb="orion-desktop_${ver}_amd64.deb"; rm -f "$out"/orion-desktop_*.deb
dpkg-deb --root-owner-group -Zxz -b "$p" "$out/$deb" >/dev/null
notes=$(printf '%s' "${ORION_NOTES:-}" | head -1)
python3 - "$out" "$deb" "$ver" "$notes" <<'EOF'
import hashlib, json, pathlib, sys
out, deb, ver, notes = sys.argv[1:]; b = (pathlib.Path(out) / deb).read_bytes()
(pathlib.Path(out) / "update.json").write_text(json.dumps({"version": ver, "deb": deb, "sha256": hashlib.sha256(b).hexdigest(), "size": len(b), "notes": notes}) + "\n")
EOF
rm -rf "$p"; ls -la "$out/$deb"
