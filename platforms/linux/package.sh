#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
root=$(mktemp -d)
chmod 755 "$root"
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/DEBIAN" "$root/usr/share/naiwa-trash-deleter/platforms/linux" \
    "$root/usr/share/nautilus-python/extensions" "$root/usr/share/applications" "$root/usr/share/doc/naiwa-trash-deleter" "$root/usr/bin" dist
app="$root/usr/share/naiwa-trash-deleter"
cp -R Assets "$app/"
install -m 644 LICENSE "$root/usr/share/doc/naiwa-trash-deleter/copyright"
install -m 644 platforms/linux/naiwa.py platforms/linux/file_identity.py "$app/platforms/linux/"
sed 's|Path(pointer.read_text().strip())|Path("/usr/share/naiwa-trash-deleter/platforms/linux/naiwa.py")|; /pointer = Path.home()/d' \
    platforms/linux/naiwa_menu.py > "$root/usr/share/nautilus-python/extensions/naiwa_menu.py"
cat > "$root/DEBIAN/control" <<'CONTROL'
Package: naiwa-trash-deleter
Version: 1.36.6
Architecture: all
Maintainer: shanzhubibi
Depends: python3, python3-gi, gir1.2-gtk-4.0, python3-nautilus, gstreamer1.0-plugins-base, libgtk-4-media-gstreamer | libgtk-4-1 (>= 4.20)
Description: Naiwa animated trash utility for GNOME
CONTROL
cat > "$root/DEBIAN/postinst" <<'POSTINST'
#!/bin/sh
set -eu
if [ "$1" = configure ]; then
    printf '%s\n' '奶蛙删除器已安装。重启 GNOME「文件」（Nautilus），右键文件或文件夹 →「喂给奶蛙……」。也可先从应用列表打开奶蛙查看使用说明。'
fi
POSTINST
chmod 755 "$root/DEBIAN/postinst"
printf '%s\n' '#!/bin/sh' 'exec /usr/bin/python3 /usr/share/naiwa-trash-deleter/platforms/linux/naiwa.py "$@"' > "$root/usr/bin/naiwa-trash-deleter"
chmod 755 "$root/usr/bin/naiwa-trash-deleter"
cat > "$root/usr/share/applications/naiwa-trash-deleter.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=奶蛙删除器
Exec=naiwa-trash-deleter
Icon=user-trash
Categories=Utility;
Terminal=false
DESKTOP
if command -v dpkg-deb >/dev/null 2>&1; then
    dpkg-deb --root-owner-group --build "$root" dist/naiwa-trash-deleter_1.36.6_all.deb
else
    python3 platforms/linux/deb_archive.py "$root" dist/naiwa-trash-deleter_1.36.6_all.deb
fi
(
    cd dist
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum naiwa-trash-deleter_1.36.6_all.deb
    else
        shasum -a 256 naiwa-trash-deleter_1.36.6_all.deb
    fi > naiwa-trash-deleter_1.36.6_all.deb.sha256
)
