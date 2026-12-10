#!/bin/bash
set -euo pipefail
R=$(cd "$(dirname "$0")/.." && pwd)
[[ $(uname -m) == aarch64 && $(xbps-uhelper arch) == aarch64 ]]
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
OUT=${OUT:-$R/void-output}; mkdir -p "$OUT"; OUT=$(realpath "$OUT")
export MAKEFLAGS=-j${JOBS:-4} PATH="$HOME/.cargo/bin:$PATH" RUSTUP_TOOLCHAIN=1.93.1
pack(){ xbps-create -A aarch64 -n "$1-$2" -s "Asahi LTS: $1" -D "$3" "$pkgdir"; mv "$1-$2.aarch64.xbps" "$OUT/"; }
case ${COMPONENT:-kernel} in
kernel)
cd "$W"; srcdir=$W; source "$R/PKGBUILD"; export KBUILD_BUILD_HOST=voidlinux
for i in "${!source[@]}"; do f=${source[$i]##*/}; if [[ ${source[$i]} == https:* ]]; then curl -fL --retry 3 "${source[$i]}" -o "$f"; else cp "$R/$f" .; fi; echo "${sha256sums[$i]}  $f" | sha256sum -c -; done
tar xf "$_srcname.tar.xz"; prepare
cd "$W/$_srcname"; scripts/config --file build/base/.config --set-str LOCALVERSION "-asahi-lts-$pkgrel"; make O=build/base olddefconfig; build
rel=$(make -s O=build/base kernelrelease); echo "$rel" > build/base/version
pkgdir=$W/image; mkdir -p "$pkgdir"; package_linux-asahi-lts
install -Dm644 build/base/arch/arm64/boot/Image "$pkgdir/boot/vmlinuz-$rel"
install -Dm644 build/base/System.map "$pkgdir/boot/System.map-$rel"
install -Dm644 build/base/.config "$pkgdir/boot/config-$rel"
pack linux-asahi-lts "${pkgver}_${pkgrel}" 'kmod dracut'
pkgdir=$W/headers; mkdir -p "$pkgdir"; STRIP_SHARED=--strip-unneeded STRIP_STATIC=--strip-debug STRIP_BINARIES=--strip-all package_linux-asahi-lts-headers
pack linux-asahi-lts-headers "${pkgver}_${pkgrel}" 'make gcc'
;;
boot)
cd "$W"
git clone --branch v2.0.1 --depth 1 https://github.com/AsahiLinux/m1n1.git m1n1
test "$(git -C m1n1 rev-parse HEAD)" = 5e3a756398bfe50189a1018ff2b876d61d395c08
git -C m1n1 submodule update --init --recursive
python3 "$R/integration/m1n1/apply.py" m1n1
rustup target add aarch64-unknown-none-softfloat
make -C m1n1 ARCH= CHAINLOADING=1 RELEASE=1 BUILTIN_LOGO=bootlogo
pkgdir=$W/m1pkg; install -Dm644 m1n1/build/m1n1.bin "$pkgdir/usr/lib/asahi-boot/m1n1.bin"; pack m1n1-asahi-lts 2.0.1_2 ''
git clone https://github.com/AsahiLinux/asahi-scripts.git scripts
if [[ -n ${ASAHI_SCRIPTS_REF:-} ]]; then git -C scripts checkout --detach "$ASAHI_SCRIPTS_REF"; fi
pkgdir=$W/scriptpkg
sed 's|/usr/lib/linux-image-\$release/apple|/usr/lib/modules/$release/dtbs|' "$R/ubuntu/patch-scripts.py" > patch.py
python3 patch.py scripts/update-m1n1
make -C scripts SHELL=/bin/bash PREFIX=/usr DESTDIR="$pkgdir" install-arch
rm -rf "$pkgdir/usr/lib/initcpio" "$pkgdir/usr/lib/systemd" "$pkgdir/usr/share/libalpm" "$pkgdir/etc/pacman.d"
rm -f "$pkgdir/usr/bin/first-boot" "$pkgdir/usr/bin/update-grub" "$pkgdir/usr/sbin/update-grub"
find "$pkgdir" -type f -path '*/kernel/*' -delete
install -Dm644 scripts/LICENSE "$pkgdir/usr/share/doc/asahi-lts-scripts/LICENSE"
git -C scripts rev-parse HEAD > "$pkgdir/usr/share/doc/asahi-lts-scripts/upstream-commit"
pack asahi-lts-scripts 20261206_2 'bash coreutils gzip util-linux python3 dtc'
pkgdir=$W/fw; install -Dm755 "$R/ubuntu/firmware/asahi-firmware-import" "$pkgdir/usr/sbin/asahi-firmware-import"
sed -i 's/update-initramfs -u -k all/echo "Rebuild the target initramfs with dracut before rebooting."/' "$pkgdir/usr/sbin/asahi-firmware-import"
install -Dm644 "$R/ubuntu/firmware/asahi-vendor-firmware.conf" "$pkgdir/usr/lib/modprobe.d/asahi-vendor-firmware.conf"
pack asahi-lts-firmware 1.0_1 'python3 dracut kmod'
;;
touchid)
cd "$R/userspace/packages/asahi-lts-touchid"; source PKGBUILD; srcdir=$PWD; pkgdir=$W/touch; package; rm -rf "$pkgdir/usr/lib/systemd"; cd "$W"
install -Dm755 "$R/void/apple-sep-run" "$pkgdir/etc/sv/apple-sep/run"
pack asahi-lts-touchid "${pkgver}_${pkgrel}" 'python3 keyutils kmod'
cd "$W"
bash "$R/void/build-fingerprint.sh" "$R" "$W" "$OUT"
;;
*) exit 2;; esac
