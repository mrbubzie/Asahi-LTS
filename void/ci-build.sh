#!/bin/bash
set -euo pipefail

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Update XBPS and Void Linux
xbps-install -Suy xbps
xbps-install -Suy

# Install build dependencies
xbps-install -y \
    bash \
    base-devel \
    git \
    curl \
    ca-certificates \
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
    ImageMagick \
    file

# Configure Rust directories
export RUSTUP_HOME=/opt/rustup
export CARGO_HOME=/opt/cargo
export PATH="$CARGO_HOME/bin:$PATH"

mkdir -p "$RUSTUP_HOME" "$CARGO_HOME"

# Download official Rustup installer
echo "Installing Rustup..."

curl --proto '=https' --tlsv1.2 \
    --retry 5 \
    -fsSL https://sh.rustup.rs \
    -o /tmp/rustup-init.sh

# Install native ARM64 Rust toolchain
/bin/sh /tmp/rustup-init.sh \
    -y \
    --no-modify-path \
    --profile minimal \
    --default-host aarch64-unknown-linux-gnu \
    --default-toolchain 1.93.1

rm -f /tmp/rustup-init.sh

# Install Rust kernel build components
rustup component add rust-src \
    --toolchain 1.93.1

rustup default 1.93.1

# Configure libclang
export LIBCLANG_PATH=/usr/lib

# Install bindgen
cargo +1.93.1 install \
    --locked \
    bindgen-cli \
    --version 0.72.1

# Verify build tools
echo "Checking build tools..."

gcc --version
clang --version
ld.lld --version
pahole --version
rustup --version
rustc --version
cargo --version
bindgen --version

# Display build information
echo "========================================"
echo "Asahi LTS Void Linux ARM64"
echo "Architecture: $(uname -m)"
echo "Component: ${COMPONENT:-kernel}"
echo "Compiler jobs: ${JOBS:-8}"
echo "========================================"

# Start Asahi LTS build
exec /bin/bash /recipe/void/build.sh