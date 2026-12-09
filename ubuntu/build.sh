#!/usr/bin/env bash
set -euo pipefail
R=$(cd "$(dirname "$0")/.." && pwd)
[[ $(dpkg --print-architecture) == arm64 ]]
. /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 26.04 ]]
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
OUT=${OUT:-$R/ubuntu-output}; mkdir -p "$OUT"; OUT=$(realpath "$OUT")
component=${COMPONENT:-all}
case "$component" in all|kernel|touchid|boot) ;; *) exit 2;; esac
export MAKEFLAGS=-j${JOBS:-2}
export PATH="$HOME/.cargo/bin:$PATH"
export RUSTUP_TOOLCHAIN=1.93.1
pack(){ local name=$1 ver=$2 deps=$3 extra=${4:-}; mkdir -p "$pkgdir/DEBIAN"; printf 'Package: %s\nVersion: %s\nArchitecture: arm64\nMaintainer: Asahi LTS local builder <local@localhost>\nDescription: Asahi LTS local build of %s\n' "$name" "$ver" "$name" > "$pkgdir/DEBIAN/control"; [[ -z $deps ]] || printf 'Depends: %s\n' "$deps" >> "$pkgdir/DEBIAN/control"; [[ -z $extra ]] || printf '%s\n' "$extra" >> "$pkgdir/DEBIAN/control"; if [[ -d "$pkgdir/etc" ]]; then (cd "$pkgdir"; find etc -type f -printf '/%p\n' | sort) > "$pkgdir/DEBIAN/conffiles"; fi; dpkg-deb --root-owner-group --build "$pkgdir" "$OUT/${name}_${ver}_arm64.deb"; }
if [[ $component == all || $component == kernel ]]; then
# Reuse the original patch preparation and build checks, not Arch packaging.
(
cd "$W"; srcdir=$W; source "$R/PKGBUILD"; export KBUILD_BUILD_HOST=ubuntu; export RUSTUP_TOOLCHAIN=1.93.1
for i in "${!source[@]}"; do f=${source[$i]##*/}; if [[ ${source[$i]} == https:* ]]; then curl -fL --retry 3 "${source[$i]}" -o "$f"; else cp "$R/$f" .; fi; echo "${sha256sums[$i]}  $f" | sha256sum -c -; done
tar xf "$_srcname.tar.xz"; prepare
cd "$W/$_srcname"; scripts/config --file build/base/.config --set-str LOCALVERSION "-asahi-lts-$pkgrel"; make O=build/base olddefconfig; build; rel=$(make -s O=build/base kernelrelease); echo "$rel" > build/base/version
# Kernel and headers via upstream Debian packaging (same prepared tree/config).
make O=build/base KDEB_PKGVERSION="$pkgver-$pkgrel" bindeb-pkg
find "$W" -name '*.deb' -type f ! -name '*dbg*' -exec cp -t "$OUT" {} +
# Upstream bindeb-pkg already owns the Apple DTBs. Verify the required files.
image="$OUT/linux-image-${rel}_${pkgver}-${pkgrel}_arm64.deb"
mkdir -p "$W/image-check"
dpkg-deb -x "$image" "$W/image-check"
test -s "$W/image-check/usr/lib/linux-image-$rel/apple/t8112-j413.dtb"
# Keep the DTB package name as a dependency-only compatibility package.
pkgdir=$W/dtbs
pack asahi-lts-dtbs "$pkgver-$pkgrel" "linux-image-$rel (= $pkgver-$pkgrel)"
# Do not replace Ubuntu's userspace UAPI headers with the kernel build's copy.
rm -f "$OUT/linux-libc-dev_${pkgver}-${pkgrel}_arm64.deb"
)
fi
if [[ $component == all || $component == touchid ]]; then
(
cd "$R/userspace/packages/asahi-lts-touchid"; source PKGBUILD; srcdir=$PWD; pkgdir=$W/touch; package; mkdir -p "$pkgdir/DEBIAN"; cat > "$pkgdir/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = configure ] && command -v deb-systemd-helper >/dev/null; then
 deb-systemd-helper enable apple-sep.path >/dev/null
fi
if [ -d /run/systemd/system ]; then systemctl daemon-reload; fi
EOF
chmod 755 "$pkgdir/DEBIAN/postinst"; pack "$pkgname" "$pkgver-$pkgrel" 'python3, keyutils, kmod, systemd'
)
for kind in libfprint fprintd; do (
cd "$W"; recipe=$R/userspace/packages/$kind-asahi-lts; source "$recipe/PKGBUILD"; srcdir=$W/$kind-src; mkdir -p "$srcdir"; cd "$srcdir"; git clone --depth 1 --branch "v$pkgver" "$url.git" "$kind"; cp "$recipe"/*.conf . 2>/dev/null || true; cp "$recipe"/*.patch "$recipe"/*.h . 2>/dev/null || true
if [[ $kind == libfprint ]]; then prepare; cd "$srcdir"; export CFLAGS="-I$srcdir/sep-uapi"; opts=(-Ddrivers=default -Dintrospection=true -Dgtk-examples=false -Ddoc=false -Dinstalled-tests=false); else opts=(); fi
meson setup build "$kind" --prefix=/usr --libdir=lib/aarch64-linux-gnu "${opts[@]}"; meson compile -C build; meson test -C build --print-errorlogs; pkgdir=$W/$kind-pkg; package
# Derive shared-library dependencies against the Ubuntu builder, excluding the custom libfprint itself.
mkdir -p debian; printf 'Source: local-asahi\nSection: misc\nPriority: optional\nMaintainer: Local <local@localhost>\n\nPackage: %s\nArchitecture: any\nDescription: local\n' "$pkgname" > debian/control
args=(); while IFS= read -r -d '' f; do if file -b "$f" | grep -q 'ELF.*dynamically linked'; then args+=(-e"$f"); fi; done < <(find "$pkgdir" -type f -print0)
deps=$(dpkg-shlibdeps -O "${args[@]}" | sed -n 's/^shlibs:Depends=//p'); if [[ $kind == libfprint ]]; then extra=$'Conflicts: libfprint-2-2, libfprint-2-dev, gir1.2-fprint-2.0\nReplaces: libfprint-2-2, libfprint-2-dev, gir1.2-fprint-2.0\nProvides: libfprint-2-2 (= 1.94.100), libfprint-2-dev (= 1.94.100), gir1.2-fprint-2.0 (= 1.94.100)'; else extra=$'Conflicts: fprintd, libpam-fprintd\nReplaces: fprintd, libpam-fprintd\nProvides: fprintd (= 1.94.5), libpam-fprintd (= 1.94.5)'; deps="${deps:+$deps, }libfprint-asahi-lts, dbus, polkitd"; fi
if [[ $kind == libfprint ]]; then
    mkdir -p "$pkgdir/DEBIAN"
    printf 'libfprint-2 2 libfprint-asahi-lts (>= %s)\n' "$pkgver-$pkgrel" > "$pkgdir/DEBIAN/shlibs"
fi
pack "$pkgname" "$pkgver-$pkgrel" "$deps" "$extra"
# Build-only installation so fprintd links to the patched library.
if [[ $kind == libfprint ]]; then sudo dpkg -i "$OUT/${pkgname}_${pkgver}-${pkgrel}_arm64.deb"; sudo ldconfig; test -s /var/lib/dpkg/info/libfprint-asahi-lts.shlibs; fi
); done
fi
if [[ $component == all || $component == boot ]]; then
(
cd "$W"; git clone --branch v2.0.1 --depth 1 https://github.com/AsahiLinux/m1n1.git m1n1; test "$(git -C m1n1 rev-parse HEAD)" = 5e3a756398bfe50189a1018ff2b876d61d395c08; git -C m1n1 submodule update --init --recursive; python3 "$R/integration/m1n1/apply.py" m1n1; rustup target add --toolchain 1.93.1 aarch64-unknown-none-softfloat; make -C m1n1 ARCH= CHAINLOADING=1 RELEASE=1 BUILTIN_LOGO=bootlogo; pkgdir=$W/m1pkg; install -Dm644 m1n1/build/m1n1.bin "$pkgdir/usr/lib/asahi-boot/m1n1.bin"; install -Dm644 m1n1/LICENSE "$pkgdir/usr/share/doc/m1n1-asahi-lts/LICENSE"; pack m1n1-asahi-lts 2.0.1-2 ''
)
(
cd "$W"; git clone https://github.com/AsahiLinux/asahi-scripts.git scripts
if [[ -n ${ASAHI_SCRIPTS_REF:-} ]]; then git -C scripts checkout --detach "$ASAHI_SCRIPTS_REF"; fi
pkgdir=$W/scriptpkg
# Install upstream utilities, but exclude Arch package-manager hooks.
python3 "$R/ubuntu/patch-scripts.py" scripts/update-m1n1
# Upstream install-arch uses Bash brace expansion; Ubuntu /bin/sh is Dash.
make -C scripts SHELL=/bin/bash PREFIX=/usr DESTDIR="$pkgdir" install-arch
# Ubuntu uses initramfs-tools; do not ship Arch hooks or auto-run first-boot.
rm -rf "$pkgdir/usr/lib/initcpio"
rm -f "$pkgdir/usr/bin/first-boot" "$pkgdir/usr/lib/systemd/system/first-boot.service" \
    "$pkgdir/usr/lib/systemd/system/multi-user.target.wants/first-boot.service" \
    "$pkgdir/usr/lib/systemd/system/sysinit.target.wants/first-boot.service"
# Keep Ubuntu's own update-grub implementation.
rm -f "$pkgdir/usr/bin/update-grub" "$pkgdir/usr/sbin/update-grub"
rm -rf "$pkgdir/usr/share/libalpm" "$pkgdir/etc/pacman.d"
# Never install a boot-update hook or overwrite an existing ESP automatically.
find "$pkgdir" -type f -path '*/kernel/*' -delete
install -Dm644 scripts/LICENSE "$pkgdir/usr/share/doc/asahi-lts-scripts/LICENSE"
git -C scripts rev-parse HEAD > "$pkgdir/usr/share/doc/asahi-lts-scripts/upstream-commit"
test -x "$pkgdir/usr/bin/update-m1n1"
pack asahi-lts-scripts 20261206-2 'bash, coreutils, gzip, util-linux, python3, device-tree-compiler' $'Conflicts: asahi-scripts\nReplaces: asahi-scripts'
)
(
pkgdir=$W/firmwarepkg
install -Dm755 "$R/ubuntu/firmware/asahi-firmware-import" "$pkgdir/usr/sbin/asahi-firmware-import"
install -Dm644 "$R/ubuntu/firmware/asahi-vendor-firmware.conf" "$pkgdir/usr/lib/modprobe.d/asahi-vendor-firmware.conf"
install -Dm755 "$R/ubuntu/firmware/asahi-vendor-firmware" "$pkgdir/usr/share/initramfs-tools/hooks/asahi-vendor-firmware"
pack asahi-lts-firmware 1.0-1 'python3, initramfs-tools, kmod'
)
fi
(cd "$OUT"; sha256sum *.deb > SHA256SUMS)
