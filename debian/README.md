# Asahi LTS for Debian 13 (Trixie) ARM64

Native ARM64 package-only port of the Ubuntu v8 recipe. Run the separate
build-debian.yml workflow. Download asahi-lts-debian-13-arm64 only after
all jobs pass; extract and run bash install-offline.sh on Debian 13 ARM64.
Do not mix Ubuntu and Debian packages (package names/versions overlap).
The installer checks the distribution and architecture. Individual DEBs
installed manually bypass that guard.

Kernel and headers use versioned upstream Debian package names; DTBs are
owned by the kernel image and asahi-lts-dtbs is a compatibility dependency.
No linux-libc-dev replacement, disk image, automatic ESP flashing or PAM
policy changes. Firmware importer requires your own vendorfw.cpio and
regenerates initramfs. Existing Asahi boot provisioning is required.

The three component jobs build separately, then collect dependencies from
Trixie and actually install in a network-disabled clean Trixie container.
The local APT repository is checksum-verified but not independently signed.
The optional scripts_ref pins asahi-scripts; otherwise upstream HEAD is used.

Initial port: dependency availability, compiler compatibility, full build,
package upgrade/removal, existing desktop package conflicts and physical
hardware operation have not been validated. See ubuntu/README.md for the
inherited packaging history and limitations. No Ubuntu or Arch files changed.
