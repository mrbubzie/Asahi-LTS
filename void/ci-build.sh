#!/bin/bash
set -euo pipefail

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Update XBPS
xbps-install -Suy xbps

# Update Void Linux
xbps-install -Suy

# Install build dependencies
xbps-install -y \
    base-devel \
    git \
    curl \
    xz \
    bc \
    cpio \
    dtc \
    kmod \
    elfutils-devel \
    clang \
    llvm \
    lld \
    pahole \
    perl \
    python3 \
    openssl-devel \
    flex \
    bison \
    rsync \
    zstd \
    rustup \
    ImageMagick \
    file

# Configure Rust environment
export PATH="$HOME/.cargo/bin:$PATH"

# Install Rust toolchain
rustup toolchain install 1.93.1 --component rust-src
rustup default 1.93.1

# Install bindgen
cargo +1.93.1 install --locked bindgen-cli --version 0.72.1

# Verify build tools
echo "Checking build tools..."
gcc --version
clang --version
pahole --version
rustc --version
cargo --version
bindgen --version

# Display build information
echo "Architecture: $(uname -m)"
echo "Component: ${COMPONENT:-kernel}"
echo "Compiler jobs: ${JOBS:-8}"

# Start Asahi LTS build
exec /bin/bash /recipe/void/build.sh