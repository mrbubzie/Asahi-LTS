# Void Linux aarch64 (glibc) — experimental

Run **Build Asahi LTS for Void Linux ARM64** from Actions. The matrix builds kernel, headers, m1n1, Asahi scripts, firmware importer and SEP diagnostic tools. The final artifact is a local XBPS repository. Existing distro workflows are unchanged.

On an existing Void Apple Silicon installation, extract the artifact and run `sha256sum -c SHA256SUMS`. Install selected packages with `sudo xbps-install -R "$PWD" linux-asahi-lts linux-asahi-lts-headers` (run from the extracted directory). Runtime dependencies must already be installed or available from configured repositories; this is not a fully offline dependency bundle.

Before rebooting, explicitly create an initramfs using `sudo dracut --force /boot/initramfs-<release>.img <release>` with the actual installed kernel release, and configure the existing bootloader to use the new kernel, initramfs and matching DTBs in `/usr/lib/modules/<release>/dtbs`. Keep the working kernel and boot entry. No automatic ESP update or bootloader installation is performed. Import only firmware from the paired ESP, then rebuild the initramfs. Review firmware inclusion with lsinitrd.

The optional SEP runit service is not enabled automatically. The diagnostic package preserves the original safety configuration; the systemd sleep integration and patched libfprint/fprintd are not ported in this revision. Do not expect desktop fingerprint enrollment to work. No musl support. No build or hardware test has been run; container tag, Void dependency names, kernel header packaging and boot scripts need CI validation.

Touch ID update: build-fingerprint.sh attempts patched libfprint and fprintd builds. All eight packages are targeted; compilation, authentication and offline dependencies remain unverified.
