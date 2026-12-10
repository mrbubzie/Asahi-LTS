#!/usr/bin/env bash
set -euo pipefail

sudo apt-get update

sudo apt-get install -y \
    build-essential fakeroot debhelper dpkg-dev \
    bc cpio device-tree-compiler git kmod \
    libelf-dev libdw-dev \
    clang llvm lld dwarves \
    perl python3 curl xz-utils libssl-dev \
    flex bison rsync zstd rustup bindgen \
    meson ninja-build pkg-config \
    libglib2.0-dev libgudev-1.0-dev \
    libgusb-dev libpixman-1-dev libcairo2-dev \
    gobject-introspection libgirepository1.0-dev \
    python3-gi python3-cairo python3-packaging \
    python3-dbus python3-dbusmock \
    libpam0g-dev libpam-wrapper \
    libpolkit-gobject-1-dev libsystemd-dev \
    gtk-doc-tools imagemagick file udev libudev-dev systemd-dev libperl-dev libclang-dev

if [[ ${COMPONENT:-all} == all || ${COMPONENT:-all} == touchid ]]; then
sudo apt-get install -y python3-pypamtest
# Fail before the kernel build if Meson metadata is missing.
for module in udev libudev libsystemd; do
    pkg-config --exists "$module" || { echo "Missing pkg-config module: $module" >&2; exit 1; }
    pkg-config --modversion "$module"
done

# Verify the actual interpreter used by the fprintd PAM test.
/usr/bin/python3 -c "import pypamtest"

fi

rustup toolchain install 1.93.1 --component rust-src
