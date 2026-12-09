Ubuntu 26.04 ARM64 package-only build. The original Arch source is retained. CI collects dependencies from an empty dpkg status and checks resolution in a clean network-disabled container. The kernel image and headers retain upstream versioned Debian names; Apple DTBs are owned by the kernel image; the DTB compatibility package depends on it. No disk image or automatic ESP update. Firmware package contains importer and initramfs integration, not Apple proprietary blobs. Run sudo asahi-firmware-import /path/to/vendorfw.cpio from your own paired ESP; archive format support is limited to regular files and directories in newc cpio. Existing boot provisioning required. Asahi utilities are installed using upstream install-arch with package hooks removed and DTB discovery adapted; upstream changes and Ubuntu boot maintenance remain untested. Do not run update-m1n1 without checking ESP configuration and selecting matching DTBs. No automatic PAM changes or SEP writes. CI and hardware tests have not been run for this revision. Offline install checks dependency resolution, not hardware behavior. Repository index uses local trusted APT after checksum verification; no independent signing key is supplied.

### v3 build fix
Install systemd-dev for udev.pc and check pkg-config metadata before compiling the kernel.

### v4 build fix
Install python3-pypamtest and verify its import before kernel compilation. Keep the PAM test enabled.

### v5
Independent kernel, Touch ID and boot package jobs; failed jobs can be rerun independently. Final job installs packages in a network-disabled Ubuntu container. DTB selection defaults to the running kernel or explicit ASAHI_KERNEL_RELEASE. Optional scripts_ref pins upstream scripts; blank remains unpinned. Touch ID path unit is enabled on package configuration but not started automatically. No PAM policy is enabled automatically. Firmware importer already regenerates initramfs. Remaining limitations: upstream install-arch target, hardware boot and SEP validation, PAM integration, package upgrade/removal tests, ABI compatibility and firmware archive variants. No actual ARM64 build performed locally.

### v6
Add Debian shlibs metadata to the patched libfprint package and verify it after build-only installation, so fprintd dependency generation can resolve its SONAME. No kernel or workflow changes.

### v7
Run upstream install-arch with SHELL=/bin/bash to support brace expansion on Ubuntu. Remove Arch initcpio hooks, first-boot service and enablement links, and upstream update-grub wrapper from staging to avoid automatic boot changes and retain Ubuntu GRUB tooling. No workflow or kernel changes.

### v8
Avoid duplicate DTB ownership by using a dependency-only asahi-lts-dtbs package. Verify the M2 MacBook Air DTB in the kernel image. Omit linux-libc-dev to preserve Ubuntu userspace headers. No workflow changes.
