#!/bin/bash
set -euo pipefail
apt-get update
apt-get install -y sudo ca-certificates
useradd -m -s /bin/bash builder
printf 'builder ALL=(ALL) NOPASSWD:ALL\n' >/etc/sudoers.d/builder
chmod 0440 /etc/sudoers.d/builder
cp -a /recipe /home/builder/source
chown -R builder:builder /home/builder/source /output
sudo -H -u builder env JOBS="$JOBS" COMPONENT="$COMPONENT" ASAHI_SCRIPTS_REF="${ASAHI_SCRIPTS_REF:-}" OUT=/output bash -ec 'cd ~/source; bash debian/install-build-deps.sh; bash debian/build.sh'
