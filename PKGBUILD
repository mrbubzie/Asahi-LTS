# Adapted from asahi-alarm/PKGBUILDs linux-asahi.
# Original maintainers: Jos Dehaes and Matthias Kurz.
pkgbase=linux-asahi-lts
pkgname=(linux-asahi-lts linux-asahi-lts-headers)
pkgver=6.18.67
pkgrel=8
pkgdesc='Asahi Linux LTS for Apple Silicon'
arch=(aarch64)
url=https://asahilinux.org/
license=(GPL-2.0-only)
makedepends=(bc cpio dtc git kmod libelf clang pahole perl python rustup rust-bindgen)
options=(!strip !debug !lto)

_srcname=linux-$pkgver
source=("https://cdn.kernel.org/pub/linux/kernel/v6.x/$_srcname.tar.xz"
        "asahi-6.18.66.patch"
        asahi-macsmc-macos27.patch
        asahi-dart-dma-aperture.patch
        asahi-wip-critical.patch
        asahi-touchid-driver.patch
        asahi-touchid-core.patch
        touchid-integrate.py
        config)
sha256sums=('5101aecb9198c8153f6915b5f5186333b8e5f01b7f19ae465f39c14dc3a0a54c'
            '61c9a61edeebee36332a73b03df8da83e5a13fb95545de6c889bef055e11fdf8'
            'b59d8e34d66df57294ef487c2b9c6b7306f2c0b40f3a30f00090495ae0a98ea7'
            '65db3510db30e318e170467a0d834cece188867cb36a5c81acc5c3c894b29a5a'
            '1a94a3b16864ab0ec682db6303e833073fed4219e9880f1f4b2a9206d411313a'
            'e9c8ed3cb9282d7055a6bff30ab6d7f82e1f96b96cde4d02fae766eb8962cec9'
            'bded0e304313843de5dd5de4152ebca34970c5f54f579420b20e58bfdf39b61f'
            '3195b0064e551ab4edff4a501f21c6d27384843297f5513fe54776a1227e2cda'
            'f39c68e3f29d7a586a7e2d0beec6e2fe3f56f5422799f1a2166fd16e2c66d0ca')

export KBUILD_BUILD_HOST=archlinux
export KBUILD_BUILD_USER=linux-asahi-lts
export RUSTUP_TOOLCHAIN=1.93.1
export ARCH=arm64
export LOCALVERSION=

prepare() {
  cd "$srcdir/$_srcname"
  git apply --check "../asahi-6.18.66.patch"
  git apply "../asahi-6.18.66.patch"

  # Rust module parameters: pass the actual SetOnce field, not the wrapper
  # address (Rust layout does not guarantee the field is at offset zero).
  python3 - <<'PYPARAM'
from pathlib import Path
p = Path("rust/kernel/module_param.rs")
s = p.read_text()
old = "core::ptr::from_ref(self).cast_mut().cast()"
new = "core::ptr::from_ref(&self.value).cast_mut().cast()"
assert s.count(old) == 1, "Unexpected module parameter pointer implementation"
s = s.replace(old, new)
old = "let new_value = T::try_from_param_arg(arg)?;"
new = """let new_value = T::try_from_param_arg(arg).map_err(|err| {
            crate::pr_warn!("Rust module parameter: integer parsing failed\\n");
            err
        })?;"""
assert s.count(old) == 1
s = s.replace(old, new)
old = """container
            .populate(new_value)
            .then_some(0)
            .ok_or(kernel::error::code::EEXIST)"""
new = """if container.populate(new_value) {
            Ok(0)
        } else {
            crate::pr_warn!("Rust module parameter: value already populated\\n");
            Err(kernel::error::code::EEXIST)
        }"""
assert s.count(old) == 1
s = s.replace(old, new)
p.write_text(s)
PYPARAM

  # Adapt Sasha Finkelstein's macOS 27 SMC firmware support from Linux 7.1.13.
  # An unreadable BCF0 key does not itself indicate a critically low battery.
  git apply "../asahi-macsmc-macos27.patch"
  git apply "../asahi-dart-dma-aperture.patch"
  git apply --check "../asahi-wip-critical.patch"
  git apply "../asahi-wip-critical.patch"

  # Touch ID: Aurora's SEP/Mesa driver, ported to the Linux 6.18 Rust API.
  # The stock Asahi sep.rs is only a boot skeleton; the Aurora driver replaces
  # it wholesale, so remove it before the new-file patch recreates it.
  rm drivers/soc/apple/sep.rs
  git apply "../asahi-touchid-driver.patch"
  patch -p1 --no-backup-if-mismatch -F3 < "../asahi-touchid-core.patch"
  python3 "../touchid-integrate.py"

  # Merge retained Rust and ordinary C parameter records at final module link.
  python3 - <<'PYLINK'
from pathlib import Path
import re
p = Path("scripts/module.lds.S")
s = p.read_text()
assert not re.search(r"(?m)^\s*__param\s*:", s), "Existing __param rule: review before applying"
s, n = re.subn(r"\bSECTIONS\s*\{", lambda m: m.group(0) + "\n\t__param : { KEEP(*(__param)) }\n", s, count=1)
assert n == 1, "Module linker script layout changed"
p.write_text(s)
PYLINK

  # Linux 6.18.66 exposes DMA directions as associated constants.
  sed -i 's/bindings::dma_data_direction_DMA_TO_DEVICE/bindings::dma_data_direction::DMA_TO_DEVICE/g' \
    drivers/soc/apple/sep.rs

  # Match the Linux 6.18.66 DRM ioctl callback signatures.
  sed -i \
    -e 's/data: &uapi::drm_asahi_get_params,/data: \&mut uapi::drm_asahi_get_params,/' \
    -e 's/data: &uapi::drm_asahi_vm_bind,/data: \&mut uapi::drm_asahi_vm_bind,/' \
    drivers/gpu/drm/asahi/file.rs

  # Initialize packed AOP firmware messages without taking field references.
  python3 - <<'PY'
from pathlib import Path
import re

path = Path("sound/soc/apple/aop_audio.rs")
code = path.read_text()
code = code.replace("use pin_init::Zeroable;\n\n", "")
code = re.sub(
    r"^unsafe impl Zeroable for (PDMConfig|DecimatorConfig) \{\}\n\n",
    "",
    code,
    flags=re.M,
)
start = code.index("unsafe impl<T> Zeroable for AudioSetDeviceProp<T>")
end = code.index("struct SndSocAopData", start)
code = code[:start] + code[end:]
code = code.replace("impl<T: Default> AudioSetDeviceProp<T>", "impl<T> AudioSetDeviceProp<T>")
code = code.replace(
    "            ..AudioSetDeviceProp::default()",
    """            _zero0: 0,
            _zero1: 0,
            _zero2: 0,
            _pad0: 0,""",
)

for config, zeros in (
    ("PDMConfig", "_pad0: 0,\n            _zero0: 0,\n            _zero1: 0,\n            _zero2: [0; 69],"),
    ("DecimatorConfig", "_pad0: 0,"),
):
    start = code.index(f"init!({config} {{")
    end = code.index("        });", start)
    fields = code[start:end].replace(f"init!({config}", config)
    fields = fields.replace("..Zeroable::init_zeroed()", zeros)
    code = code[:start] + fields + "        };" + code[end + len("        });"):]
    code = code.replace(f"AudioSetDeviceProp::<{config}>::try_init(", "AudioSetDeviceProp::new(")

code = code.replace("KBox::try_init(set_prop, GFP_KERNEL)?", "KBox::new(set_prop, GFP_KERNEL)?")
assert "Zeroable" not in code and "init!(" not in code
path.write_text(code)
PY

  mkdir -p build/base
  cp ../config build/base/.config
  scripts/config --file build/base/.config --set-str LOCALVERSION "-asahi-lts-$pkgrel-ARCH"

  # Trusted keys must be built in so the SEP module can register a source.
  scripts/config --file build/base/.config \
    -e TRUSTED_KEYS -d TRUSTED_KEYS_TPM -d TRUSTED_KEYS_TEE -m APPLE_SEP

  make O=build/base rustavailable
  make O=build/base olddefconfig
  make O=build/base prepare

  for symbol in CONFIG_RUST=y CONFIG_DRM_ASAHI=y CONFIG_DRM_APPLE=m CONFIG_BRCMFMAC=m \
                 CONFIG_APPLE_SEP=m CONFIG_TRUSTED_KEYS=y; do
    grep -Fx "$symbol" build/base/.config
  done

  make -s O=build/base kernelrelease > build/base/version
  test "$(<build/base/version)" = "$pkgver-asahi-lts-$pkgrel-ARCH"
}

build() {
  cd "$srcdir/$_srcname"
  make O=build/base Image modules dtbs
  local sep=build/base/drivers/soc/apple/apple-sep.ko
  test -s "$sep"
  readelf -SW "$sep" | awk '$0 ~ /\] __param[[:space:]]+PROGBITS/ { n++ } END { exit(n != 1) }'
  for param in sensor_spi_mode j414s_persistent_enrol refkey_v2 probe_owner_export xarm_trace os_uuid_lo os_uuid_hi provision_keybag xart_start_sector xart_writes; do
    modinfo -p "$sep" | grep -E "^${param}:"
  done
  fdtget -t s build/base/arch/arm64/boot/dts/apple/t8112-j413.dtb /aliases sep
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
  local builddir="$pkgdir/usr/lib/modules/$(<"$O/version")/build"

  echo "Installing build files..."
  install -Dt "$builddir" -m644 "$O/.config" Makefile "$O/Module.symvers" "$O/System.map" \
    "$O/version" "$O/vmlinux"
  install -Dt "$builddir/kernel" -m644 kernel/Makefile
  cp -t "$builddir" -a scripts "$O/scripts"

  # Required when DEBUG_INFO_BTF_MODULES is enabled.
  install -Dt "$builddir/tools/bpf/resolve_btfids" "$O/tools/bpf/resolve_btfids/resolve_btfids"

  echo "Installing headers..."
  cp -t "$builddir" -a include "$O/include"

  install -Dt "$builddir/arch/$KARCH" -m644 "arch/$KARCH/Makefile"
  install -Dt "$builddir/arch/$KARCH/kernel" -m644 "$O/arch/$KARCH/kernel/asm-offsets.s"
  cp -t "$builddir/arch/$KARCH" -a "arch/$KARCH/include" "$O/arch/$KARCH/include"

  install -Dt "$builddir/drivers/md" -m644 drivers/md/*.h
  install -Dt "$builddir/net/mac80211" -m644 net/mac80211/*.h
  install -Dt "$builddir/drivers/media/i2c" -m644 drivers/media/i2c/msp3400-driver.h
  install -Dt "$builddir/drivers/media/usb/dvb-usb" -m644 drivers/media/usb/dvb-usb/*.h
  install -Dt "$builddir/drivers/media/dvb-frontends" -m644 drivers/media/dvb-frontends/*.h
  install -Dt "$builddir/drivers/media/tuners" -m644 drivers/media/tuners/*.h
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

  rm -rf "$builddir/Documentation"

  echo "Removing broken symlinks and intermediate files..."
  find -L "$builddir" -type l -printf 'Removing %P\n' -delete
  find "$builddir" -type f -name '*.o' -printf 'Removing %P\n' -delete
  find "$builddir" -type f -name '*.cmd' -printf 'Removing %P\n' -delete

  echo "Stripping build tools..."
  local file
  while read -rd '' file; do
    case "$(file -bi "$file")" in
      application/x-sharedlib\;*)
        strip -v $STRIP_SHARED "$file" ;;
      application/x-archive\;*)
        strip -v $STRIP_STATIC "$file" ;;
      application/x-executable\;*)
        strip -v $STRIP_BINARIES "$file" ;;
      application/x-pie-executable\;*)
        strip -v $STRIP_SHARED "$file" ;;
    esac
  done < <(find "$builddir" -type f -perm -u+x ! -name vmlinux -print0)

  echo "Stripping vmlinux..."
  strip -v $STRIP_STATIC "$builddir/vmlinux"

  mkdir -p "$pkgdir/usr/src"
  ln -sr "$builddir" "$pkgdir/usr/src/$pkgbase"
}