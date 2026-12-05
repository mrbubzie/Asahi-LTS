# Adapted from asahi-alarm/PKGBUILDs linux-asahi.
# Original maintainers: Jos Dehaes and Matthias Kurz.
pkgbase=linux-asahi-lts
pkgname=(linux-asahi-lts linux-asahi-lts-headers)
pkgver=6.18.66
pkgrel=1
pkgdesc='Asahi Linux LTS for Apple Silicon'
arch=(aarch64)
url=https://asahilinux.org/
license=(GPL-2.0-only)
makedepends=(bc cpio dtc git kmod libelf clang pahole perl python rustup rust-bindgen)
options=(!strip !debug !lto)
_srcname=linux-$pkgver
source=("https://cdn.kernel.org/pub/linux/kernel/v6.x/$_srcname.tar.xz"
        "asahi-$pkgver.patch"
        config)
sha256sums=('ec20b4abccab56c0656ae93aa869d650b3436edb6a88cf557b66fb44911811a9'
            '61c9a61edeebee36332a73b03df8da83e5a13fb95545de6c889bef055e11fdf8'
            '3f54f64359265f68854b165fe1344f1695bcb661f286276b7143ac6098972d84')
export KBUILD_BUILD_HOST=archlinux
export KBUILD_BUILD_USER=linux-asahi-lts
export RUSTUP_TOOLCHAIN=1.93.1
export ARCH=arm64
export LOCALVERSION=

prepare() {
  cd "$srcdir/$_srcname"
  git apply --check "../asahi-$pkgver.patch"
  git apply "../asahi-$pkgver.patch"
  mkdir -p build/base
  cp ../config build/base/.config
  scripts/config --file build/base/.config --set-str LOCALVERSION "-asahi-lts-$pkgrel-ARCH"
  make O=build/base rustavailable
  make O=build/base olddefconfig
  make O=build/base prepare
  for symbol in CONFIG_RUST=y CONFIG_DRM_ASAHI=y CONFIG_DRM_APPLE=m CONFIG_BRCMFMAC=m; do
    grep -Fx "$symbol" build/base/.config
  done
  make -s O=build/base kernelrelease > build/base/version
  test "$(<build/base/version)" = "$pkgver-asahi-lts-$pkgrel-ARCH"
}

build() {
  cd "$srcdir/$_srcname"
  make O=build/base Image modules dtbs
}

package_linux-asahi-lts() {
  depends=(coreutils kmod initramfs)
  optdepends=('asahi-scripts: Apple Silicon boot maintenance')
  cd "$srcdir/$_srcname"
  local build_dir="$PWD/build/base"
  local modules_dir="$pkgdir/usr/lib/modules/$(<"$build_dir/version")"
  install -Dm644 "$build_dir/arch/arm64/boot/Image" "$modules_dir/vmlinuz"
  printf '%s\n' "$pkgbase" | install -Dm644 /dev/stdin "$modules_dir/pkgbase"
  make O="$build_dir" INSTALL_MOD_PATH="$pkgdir/usr" INSTALL_MOD_STRIP=1 modules_install
  install -Dm644 -t "$modules_dir/dtbs" "$build_dir"/arch/arm64/boot/dts/apple/*.dtb
  test -s "$modules_dir/dtbs/t8112-j413.dtb"
  rm -f "$modules_dir"/{build,source}
}

package_linux-asahi-lts-headers() {
  pkgdesc="Headers and scripts for building modules for the $pkgdesc kernel"
  depends=(pahole)

  local KARCH=arm64 O

  cd "$srcdir/$_srcname"
  O=build/base
  local builddir="$pkgdir/usr/lib/modules/$(<${O}/version)/build"

  echo "Installing build files..."
  install -Dt "$builddir" -m644 $O/.config Makefile $O/Module.symvers $O/System.map \
    "$O/version" $O/vmlinux
  install -Dt "$builddir/kernel" -m644 kernel/Makefile
  cp -t "$builddir" -a scripts $O/scripts

  # required when STACK_VALIDATION is enabled
  #install -Dt "$builddir/tools/objtool" tools/objtool/objtool

  # required when DEBUG_INFO_BTF_MODULES is enabled
  install -Dt "$builddir/tools/bpf/resolve_btfids" $O/tools/bpf/resolve_btfids/resolve_btfids

  echo "Installing headers..."
  cp -t "$builddir" -a include $O/include

  install -Dt "${builddir}/arch/${KARCH}" -m644 arch/${KARCH}/Makefile
  install -Dt "${builddir}/arch/${KARCH}/kernel" -m644 $O/arch/${KARCH}/kernel/asm-offsets.s
  cp -t "${builddir}/arch/${KARCH}" -a arch/${KARCH}/include $O/arch/${KARCH}/include

  install -Dt "$builddir/drivers/md" -m644 drivers/md/*.h
  install -Dt "$builddir/net/mac80211" -m644 net/mac80211/*.h

  # https://bugs.archlinux.org/task/13146
  install -Dt "$builddir/drivers/media/i2c" -m644 drivers/media/i2c/msp3400-driver.h

  # https://bugs.archlinux.org/task/20402
  install -Dt "$builddir/drivers/media/usb/dvb-usb" -m644 drivers/media/usb/dvb-usb/*.h
  install -Dt "$builddir/drivers/media/dvb-frontends" -m644 drivers/media/dvb-frontends/*.h
  install -Dt "$builddir/drivers/media/tuners" -m644 drivers/media/tuners/*.h

  # https://bugs.archlinux.org/task/71392
  install -Dt "$builddir/drivers/iio/common/hid-sensors" -m644 drivers/iio/common/hid-sensors/*.h

  echo "Installing KConfig files..."
  find . -path ./build -prune -o -name 'Kconfig*' -exec install -Dm644 {} "$builddir/{}" \;

  echo "Installing unstripped VDSO..."
  make O="$O" INSTALL_MOD_PATH="$pkgdir/usr" vdso_install link=

  echo "Removing unneeded architectures..."
  local arch
  for arch in "$builddir"/arch/*/; do
    [[ $arch = */${KARCH}/ ]] && continue
    echo "Removing $(basename "$arch")"
    rm -r "$arch"
  done

  echo "Removing documentation..."
  rm -rf "$builddir/Documentation"

  echo "Removing broken symlinks..."
  find -L "$builddir" -type l -printf 'Removing %P\n' -delete

  echo "Removing loose objects..."
  find "$builddir" -type f -name '*.o' -printf 'Removing %P\n' -delete

  echo "Removing cmd files..."
  find "$builddir" -type f -name '*.cmd' -printf 'Removing %P\n' -delete

  echo "Stripping build tools..."
  local file
  while read -rd '' file; do
    case "$(file -bi "$file")" in
      application/x-sharedlib\;*)      # Libraries (.so)
        strip -v $STRIP_SHARED "$file" ;;
      application/x-archive\;*)        # Libraries (.a)
        strip -v $STRIP_STATIC "$file" ;;
      application/x-executable\;*)     # Binaries
        strip -v $STRIP_BINARIES "$file" ;;
      application/x-pie-executable\;*) # Relocatable binaries
        strip -v $STRIP_SHARED "$file" ;;
    esac
  done < <(find "$builddir" -type f -perm -u+x ! -name vmlinux -print0)

  echo "Stripping vmlinux..."
  strip -v $STRIP_STATIC "$builddir/vmlinux"

  echo "Adding symlink..."
  mkdir -p "$pkgdir/usr/src"
  ln -sr "$builddir" "$pkgdir/usr/src/$pkgbase"

}

