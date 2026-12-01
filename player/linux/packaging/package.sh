#!/bin/bash
# Run on a Linux x86_64 box after `flutter build linux --release` (from the player folder): makes the tar.gz and the .deb in ./dist
set -euo pipefail
cd "$(dirname "$0")/../.."          # player/
ver=$(sed -n 's/^version: \([0-9.]*\)+.*/\1/p' pubspec.yaml)
pk=linux/packaging; bundle=build/linux/x64/release/bundle
out=dist; rm -rf "$out" _stage; mkdir -p "$out" _stage
# tarball: archive-tv-<ver>-linux-x64/{archive-tv, bundle/, icon, desktop file, README, LICENSE}
t="_stage/archive-tv-$ver-linux-x64"; mkdir -p "$t"
cp -a "$bundle" "$t/bundle"; cp "$pk/archive-tv" "$pk/archive-tv.desktop" "$pk/archive-tv.png" "$t/"; cp "$pk/README-linux.txt" "$t/README.txt"; cp ../LICENSE "$t/"
chmod 755 "$t/archive-tv"
tar --owner=0 --group=0 -C _stage -czf "$out/archive-tv-$ver-linux-x64.tar.gz" "archive-tv-$ver-linux-x64"
# deb: /opt/archive-tv (launcher + bundle), /usr/bin/archive-tv symlink, menu entry, icon
d="_stage/deb"; mkdir -p "$d/DEBIAN" "$d/opt/archive-tv" "$d/usr/bin" "$d/usr/share/applications" "$d/usr/share/icons/hicolor/256x256/apps" "$d/usr/share/doc/archive-tv"
cp -a "$bundle" "$d/opt/archive-tv/bundle"; cp "$pk/archive-tv" "$d/opt/archive-tv/"; chmod 755 "$d/opt/archive-tv/archive-tv"
ln -s /opt/archive-tv/archive-tv "$d/usr/bin/archive-tv"
cp "$pk/archive-tv.desktop" "$d/usr/share/applications/"; cp "$pk/archive-tv.png" "$d/usr/share/icons/hicolor/256x256/apps/"
cp ../LICENSE "$d/usr/share/doc/archive-tv/copyright"
size=$(du -sk "$d" | cut -f1)
cat > "$d/DEBIAN/control" <<CTL
Package: archive-tv
Version: $ver
Section: video
Priority: optional
Architecture: amd64
Depends: libc6, libgtk-3-0t64 | libgtk-3-0, libmpv2, libegl1, libgl1
Installed-Size: $size
Maintainer: Archive TV project <noreply@github.com>
Homepage: https://github.com/dontaco2000/archive-tv
Description: Retro satellite-TV style player for Internet Archive video
 Plays Internet Archive video as live, clock-synced channels with an on-screen guide.
 All content comes from archive.org; Archive TV is not affiliated with the Internet Archive.
CTL
dpkg-deb --root-owner-group --build "$d" "$out/archive-tv_${ver}_amd64.deb" >/dev/null
rm -rf _stage; ls -l "$out"
