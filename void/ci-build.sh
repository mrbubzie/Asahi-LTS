#!/bin/bash
set -euo pipefail
xbps-install -Suy xbps
xbps-install -Suy
xbps-install -y bash base-devel git curl ca-certificates xz bc cpio dtc kmod elfutils-devel clang llvm lld dwarves perl python3 openssl-devel flex bison rsync zstd rustup ImageMagick file
rustup toolchain install 1.93.1 --component rust-src
export PATH="$HOME/.cargo/bin:$PATH"
cargo +1.93.1 install --locked bindgen-cli --version 0.72.1
bash /recipe/void/build.sh
