#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
sha256sum -c SHA256SUMS
[[ $(dpkg --print-architecture) == arm64 ]]
. /etc/os-release; [[ $ID == ubuntu && $VERSION_ID == 26.04 ]]
# Simulate first; APT must not fetch anything. Do not enable PAM or update m1n1 automatically.
sudo apt-get -s --no-download install ./*.deb
read -rp 'Proceed with the displayed package transaction? [y/N] ' answer
[[ $answer == y ]]
sudo apt-get --no-download install ./*.deb
