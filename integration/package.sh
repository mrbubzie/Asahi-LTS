#!/bin/bash
set -euo pipefail

kind=$1
mkdir -p output

curl --retry 4 -fsSL https://mi.us.mirror.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz | docker import --platform linux/arm64 - integration-build:local

docker run --rm -i \
  --platform linux/arm64 \
  -e kind="$kind" \
  -v "$PWD:/recipe:ro" \
  -v "$PWD/output:/output" \
  integration-build:local bash -se <<'BUILD'

set -euo pipefail

sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf

pacman-key --init
pacman-key --populate archlinuxarm

pacman -Syu --needed --noconfirm base-devel git python

useradd -m builder

mkdir /build

cp /recipe/integration/"$kind"/PKGBUILD /build/
cp /recipe/upstream-commit.txt /build/

if [[ $kind == m1n1 ]]; then
  cp /recipe/upstream/build/m1n1.bin \
     /recipe/upstream/LICENSE \
     /recipe/sep-handoff.patch \
     /build/

  sed -i "s/^pkgver=.*/pkgver=$(cat /recipe/version.txt)/" /build/PKGBUILD
else
  cp -a /recipe/upstream /build/
fi

chown -R builder:builder /build

cd /build

# Explicit package output directory
install -d -o builder -g builder /build/artifacts

# Build the Arch package
runuser -u builder -- env \
  PKGDEST=/build/artifacts \
  PKGEXT=.pkg.tar.zst \
  makepkg --noconfirm

# Collect generated packages
shopt -s nullglob
packages=(/build/artifacts/*.pkg.tar.zst)

if (( ${#packages[@]} == 0 )); then
  echo "No packages produced in /build/artifacts" >&2
  find /build -type f -name "*.pkg.tar*" -print >&2
  exit 1
fi

cp -- "${packages[@]}" /output/

# Generate package checksums
cd /output
sha256sum *.pkg.tar.zst > SHA256SUMS

BUILD
