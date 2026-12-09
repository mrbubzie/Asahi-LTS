#!/bin/bash
set -euo pipefail
out=$(realpath "$1")
apt-get update
mkdir -p "$out/dependencies"
# Resolve against an empty dpkg status so builder-installed libraries are not omitted.
status=$(mktemp); trap 'rm -f "$status"' EXIT
apt-get -y --download-only --no-install-recommends -o Dir::State::status="$status" -o Dir::Cache::archives="$out/dependencies" install "$out"/*.deb
rm -rf "$out/dependencies/partial" "$out/dependencies/lock"
(cd "$out"; sha256sum *.deb dependencies/*.deb > SHA256SUMS)
