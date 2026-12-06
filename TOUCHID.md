# Touch ID for the Asahi 6.18 LTS kernel

This adds Aurora's SEP / Touch ID driver (from `linux-aurora`, PRs #42, #69, #152, #202
and the compose commit `42ae234`) to the 6.18.66 LTS kernel. It is **experimental and has
never been compiled or booted** in this form. Read "Status" first.

## Status

| Piece | State |
|---|---|
| Driver source (`asahi-touchid-driver.patch`) | Aurora's final code, mechanically ported to the 6.18 Rust API. **Not compiled yet.** |
| Trusted-keys + SPI core changes (`asahi-touchid-core.patch`) | Taken from Aurora; applied with fuzz, context not verified against 6.18.66. |
| Kconfig / Makefile / device trees (`touchid-integrate.py`) | Exact-anchor edits; tested on synthetic files only. |
| Hardware | Aurora tested the M2 Air profile on a **J415 (15-inch)**. **J413 (13-inch) is untested.** |

Expect to need a few rounds of compile fixes. Use the **Touch ID quick compile check**
workflow (Actions tab) first. It compiles only this driver, security/keys, SPI and the
Apple device trees, and uploads `02-compile.log` and `03-errors.txt`. Paste the errors
into the chat and the port can be fixed quickly. Run the full **Build** workflow only
once the quick check is green.

## What changed vs. Aurora

- Left out: FileVault / NVMe inline-crypto changes and the trusted-keys `import`
  keyword. Touch ID does not need them.
- Kept: the SPI chip-select timing change (the sensor needs it) and the trusted-keys
  source registration (the SEP driver registers one).
- 6.18 compatibility: `c"..."` literals became `c_str!(...)`, `kernel::sync::atomic`
  is provided by `compat.rs`, `dma::Coherent` is wrapped over `CoherentAllocation`
  in `shmem.rs`, `probe()` uses the 6.18 signature, `ARef` comes from `types`, and
  `of::root()` is replaced by a tiny C helper (`sep_machine_is_compatible`).
- Config: `CONFIG_TRUSTED_KEYS=y` (TPM/TEE sources off) and `CONFIG_APPLE_SEP=m`.

## Supported boards (device tree)

| Mac | Board | SoC profile in driver | DT wired here |
|---|---|---|---|
| MacBook Air 13" M2 | J413 | T8112 | yes (untested) |
| MacBook Air 15" M2 | J415 | T8112 | yes (Aurora-tested) |
| MacBook Air M1 | J313 | T8103 | yes |
| MacBook Pro 13" M1 | J293 | T8103 | yes |
| M1 Pro/Max, M2 Pro/Max MacBook Pros | J314/J316/J414/J416 | T6000/T6020 | **no** |

The driver has profiles for T8103, T6000, T6020, T8112 and T8140, and refuses other
SoCs with a log line instead of guessing. The Pro/Max boards need `spi2`/`mesa` nodes
that come from an earlier Aurora PR that is not in the files used for this port; send
that diff (`git log --oneline -- arch/arm64/boot/dts/apple/t602x-die0.dtsi` in
linux-aurora) and they can be added. Other models (Mac mini, Studio, iMac, MBP 13" M2
J493) are not wired because their sensor pins and GPIOs were never published.
M3 and newer have no Asahi 6.18 device trees at all.

## Before you enable anything: safety

Touch ID enrol/verify **needs xART writes** (`xart_writes=1`). The driver then writes to
the xART anti-replay store inside the iBoot system container that macOS also uses.
Aurora says its write checks do not prove macOS-compatible behaviour, and its notes
mention one damaged container. So:

1. Back up the partition first, to storage that is **not** that disk:

   ```sh
   sudo dd if=/dev/disk/by-partlabel/iBootSystemContainer \
       of=/path/to/iboot-system-container.img bs=1M status=progress
   sha256sum /path/to/iboot-system-container.img
   ```

2. Keep password login. Do not use Touch ID for login or sudo until a match works
   after a reboot. Aurora's own notes say persistence across reboot was still being
   verified on the M2.
3. Make sure macOS still boots and keep your working kernel in the boot menu.

## Prerequisites to check

- **m1n1 must provide the SEP manifests.** The driver reads `local-policy-manifest` and
  `iboot-manifest` from the `sep` node, which m1n1 adds for the `sep` alias. After
  booting the new kernel, check:
  `ls /proc/device-tree/soc/sep@*/` (or `/proc/device-tree/arm-io/sep@*/`) for those
  two properties. If they are missing, your m1n1 is too old and the driver will refuse
  to attach.
- Packages: `keyutils` (for `keyctl`), `python`, and for fprintd the patched libfprint
  below.

## Steps on the Mac

1. Install the kernel from the CI artifact, boot it, and run `dmesg | grep -i sep`.
2. Extract this machine's sensor calibration (read-only on the partition):

   ```sh
   sudo install -d -m 0755 /usr/lib/firmware/apple
   sudo python3 userspace/aurora-sep/extract-mesa-calibration.py \
       -o /usr/lib/firmware/apple/mesacal-j413.bin   # use j415 / j313 / j293 as appropriate
   ```

   Keep this file private to the machine. The name must match `firmware-name` in your
   board's device tree.
3. Load the driver with writes enabled (this is the deliberate opt-in):

   ```sh
   sudo install -Dm755 userspace/aurora-sep/load-driver /usr/local/sbin/aurora-sep-load
   sudo aurora-sep-load      # runs: modprobe apple_sep xart_writes=1 provision_keybag=1
   ls -l /dev/sep-bio
   ```

   Use the service (`aurora-sep.service`) only after this works by hand.
4. Fingerprint stack: build libfprint with
   `userspace/aurora-sep/patches/libfprint-1.94.100-apple-sep.patch` (see
   `userspace/aurora-sep/README.md`), then install `fprintd-aurora.conf` and
   enrol with `fprintd-enroll`.

## Iterating on build errors

1. Push the repo, open **Actions → Touch ID quick compile check → Run workflow**.
2. Open the run, download `touchid-check-logs`, and send `03-errors.txt`.
3. When it is green, run **Build Asahi 6.18 LTS for Arch ARM**.
