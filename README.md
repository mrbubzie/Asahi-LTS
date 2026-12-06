# Asahi Linux 6.18.67 LTS for Arch Linux ARM

This kit builds an experimental ARM64 kernel for an existing Asahi Arch installation. Its package name is `linux-asahi-lts` and its kernel release is `6.18.67-asahi-lts-1-ARCH`, so it can coexist with the installed kernel. The configuration comes from the historical Asahi Alarm 6.18.15 package. GitHub Actions builds the kernel, modules, Apple device trees and a separate headers package on native ARM64.

## Touch ID

This kit also carries an experimental, uncompiled port of Aurora's Touch ID driver. See
[TOUCHID.md](TOUCHID.md) for status, supported boards, safety notes and setup. Run the
**Touch ID quick compile check** workflow before the full build. The package release is
now `6.18.67-asahi-lts-1-ARCH`.

## Build on GitHub

1. Extract this ZIP into the root of a GitHub repository. Include the hidden `.github/workflows/build.yml` path. If you upload through the GitHub web UI, create that path explicitly and paste the workflow contents there if your file picker hides `.github`.
2. Open **Actions → Build Asahi 6.18 LTS for Arch ARM → Run workflow**. Changes to the recipe also trigger builds on push.
3. Download and extract the **linux-asahi-lts-aarch64** artifact from a successful run. It contains two `.pkg.tar.zst` packages and `SHA256SUMS`.

## Install alongside your current kernel

From the extracted artifact directory on your Asahi Arch system:

```bash
sha256sum -c SHA256SUMS
sudo pacman -U ./linux-asahi-lts-6.18.67-1-aarch64.pkg.tar.zst
```

Install the matching headers package if you build external modules. On a stock mkinitcpio setup, the pacman hook creates the kernel and initramfs boot files for the new package name. Check that your boot menu has an entry for the new kernel and still has your working kernel available before rebooting. On a setup that uses GRUB and `/boot/grub/grub.cfg`, regenerate it with `sudo grub-mkconfig -o /boot/grub/grub.cfg`. Select the LTS kernel manually for the first boot. Verify the version with `uname -r`, then test display acceleration, trackpad, Wi‑Fi, audio and suspend. If the test fails, boot the existing kernel from the menu.

The installed Asahi tooling may run its m1n1 update hook during installation. On the standard Asahi Alarm setup the hook selects DTBs from the highest-version installed `*-ARCH` kernel unless `DTBS` has been overridden. Custom boot tooling can behave differently.

## Source and security coverage

- [Linux 6.18.67](https://cdn.kernel.org/pub/linux/kernel/v6.x/ChangeLog-6.18.67) is the upstream base. The source includes the security and other stable fixes released on the 6.18 branch through that tag.
- [Asahi 6.18.15](https://github.com/AsahiLinux/linux/tree/asahi-6.18.15-1) provides the downstream changes. The patch is the resolved three-way merge of `v6.18.15` (base), `v6.18.66` and `asahi-6.18.15-1`. The three commits are `df0dc1b06fb6b6461f9838694bf84079eca7562a`, `2c7bb1d0212c23234a9f85123eb7a36eecc76776` and `7457799f05a85196fe9419cbff56c43367bf7912`.
- The merge keeps upstream HID report hardening alongside internal Apple trackpad dispatch and resume support. It keeps the upstream Rust alignment checks and ALSA latency cleanup, combines both Rust UAPI header changes, and takes the LTS Apple MCA reset timing.
- [Asahi Alarm configuration and packaging source](https://github.com/asahi-alarm/PKGBUILDs/tree/d8c7aacd138a34eee4db219b5b16c60c0bd7b539/linux-asahi). The kit pins the source, patch and config by SHA-256. Its builder packages track the Arch ARM mirror, with the Rust toolchain pinned separately.
- Security coverage is limited to upstream 6.18.67 and the Asahi code in this merge. Additional CVEs from 7.x and fixes specific to newer Asahi drivers require separate review. A later 6.18.y release requires refreshing and checking the patch against that release.

The existing 6.18.66 downstream patch is retained byte-for-byte and checked against the 6.18.67 source by git apply --check in prepare(). Patch application, compilation and boot validation on the new release are pending.

## Combined Touch ID build
The build.yml workflow builds kernel/headers and three userspace packages in separate ARM64 jobs. Download both artifacts and verify their SHA256SUMS separately. The SEP probe is read-only; do not enable xART writes or PAM before hardware validation. The userspace build is not yet CI-tested.
