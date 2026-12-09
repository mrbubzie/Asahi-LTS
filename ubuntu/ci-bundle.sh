#!/bin/bash
set -euo pipefail
apt-get update
apt-get install -y dpkg-dev
cd /output
bash /recipe/ubuntu/collect-offline.sh /output
# Remove duplicate copies of local packages from dependency cache.
for f in ./*.deb; do rm -f "dependencies/${f##*/}"; done
for f in ./*.deb dependencies/*.deb; do
 case $(dpkg-deb -f "$f" Architecture) in arm64|all) ;; *) exit 1;; esac
done
dpkg-scanpackages --multiversion . /dev/null > Packages
gzip -kf Packages
cp /recipe/ubuntu/install-offline.sh .
sha256sum *.deb dependencies/*.deb Packages Packages.gz install-offline.sh > SHA256SUMS
