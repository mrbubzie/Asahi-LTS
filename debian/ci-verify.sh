#!/bin/bash
set -euo pipefail
cd /bundle
. /etc/os-release
[[ $ID == debian && $VERSION_ID == 13 ]]
[[ $(dpkg --print-architecture) == arm64 ]]
sha256sum -c SHA256SUMS
printf 'deb [trusted=yes] file:/bundle ./\n' >/tmp/offline.list
opts=(-o Dir::Etc::sourcelist=/tmp/offline.list -o Dir::Etc::sourceparts=-)
printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d
chmod 755 /usr/sbin/policy-rc.d
apt-get "${opts[@]}" update
apt-get "${opts[@]}" -y --no-install-recommends install ./*.deb
test -z "$(dpkg --audit)"
apt-get "${opts[@]}" check
for f in ./*.deb; do dpkg-query -W -f='${db:Status-Status}\n' "$(dpkg-deb -f "$f" Package)" | grep -Fx installed; done
