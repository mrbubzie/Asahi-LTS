#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
sha256sum -c SHA256SUMS
[[ $(dpkg --print-architecture) == arm64 ]]
. /etc/os-release; [[ $ID == debian && $VERSION_ID == 13 ]]
# Local repository only; dependencies are candidates, not explicit install targets.
repo=$(pwd); sources=$(mktemp --suffix=.list); trap 'rm -f "$sources"' EXIT
printf 'deb [trusted=yes] file:%s ./\n' "$repo" > "$sources"
opts=(-o "Dir::Etc::sourcelist=$sources" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0)
sudo apt-get "${opts[@]}" update
sudo apt-get "${opts[@]}" -s --no-install-recommends install ./*.deb
read -rp 'Proceed with displayed transaction? [y/N] ' answer
[[ $answer == y ]]
sudo apt-get "${opts[@]}" --no-install-recommends install ./*.deb
