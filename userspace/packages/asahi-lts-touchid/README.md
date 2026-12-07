# Asahi LTS Touch ID integration

Install the independent packages described in the repository README. Enable `apple-sep.path` and reboot. The packaged modprobe file deliberately contains no options; the driver defaults to read-only xART and no keybag provisioning. Local overrides in /etc/modprobe.d are preserved.

Read XART-SAFETY.md before enabling writes. The read-only inspector is installed at /usr/lib/asahi-lts-touchid/apfs-xart-inspect.py. The upstream write loader is installed as documentation only; do not execute it. Existing keybag filenames retain their historical Aurora names for compatibility; no Aurora package is required.

Enrollment and verification were demonstrated on J413 with kernel revision 4 and an explicit write opt-in. Other boards and macOS coexistence are not validated by that test. No automatic PAM changes or identity migration are performed.
