#!/bin/bash
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
xbps-install -Suy xbps
xbps-install -Suy
xbps-install -y base-devel git curl xz bc cpio dtc kmod elfutils-devel clang llvm lld pahole perl python3 openssl-devel flex bison rsync zstd ImageMagick file
if [[ ${COMPONENT:-kernel} == touchid ]]; then
  xbps-install -y meson ninja glib-devel libgudev-devel libgusb-devel libusb-devel pixman-devel cairo-devel gobject-introspection eudev-libudev-devel pam-devel polkit-devel dbus-devel elogind-devel
  pkg-config --exists libelogind
else
  export RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo
  export PATH="$CARGO_HOME/bin:$PATH"
  curl --proto '=https' --tlsv1.2 --retry 5 -fsSL https://sh.rustup.rs -o /tmp/rustup-init.sh
  /bin/sh /tmp/rustup-init.sh -y --no-modify-path --profile minimal --default-host aarch64-unknown-linux-gnu --default-toolchain 1.93.1
  rustup component add rust-src --toolchain 1.93.1
  export LIBCLANG_PATH=/usr/lib
  if [[ ${COMPONENT:-kernel} == kernel ]]; then
    cargo +1.93.1 install --locked bindgen-cli --version 0.72.1
  fi
fi
exec /bin/bash /recipe/void/build.sh
