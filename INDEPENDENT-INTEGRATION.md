# Independent Asahi-LTS integration candidate

Based on the working 6.18.67 revision 3 kernel kit. Kernel unchanged. No biometric enrollment migration or automatic PAM modifications. Existing kernel keybag paths remain unchanged to avoid breaking recovered cryptographic context. Do not delete those files.

The m1n1 workflow fetches official Asahi sources at a user-selected ref and applies the two handoff changes extracted from supplied Aurora source ba130ffbeeadaa35215ed88b07ebcee3199d0be7. It fails closed if upstream source does not match or manifest support is missing. The reservation reference is included for manual review, not blindly applied. Candidate binary only; no automatic ESP installation. The draft PKGBUILD is not exercised by CI yet. Official Asahi scripts source was unavailable in this environment; the DTB configuration helper is not a full scripts fork.

The updated Touch ID integration package conflicts with aurora-touchid and supplies independent services. Do not install until replacement bootloader and official scripts have been tested. After replacement, enable apple-sep.path and reboot. xART writes and provisioning remain disabled pending source audit. Enrollment cannot yet succeed. No prior fingerprint data is copied or imported. No automatic deletion of SEP identities is performed.

Build and hardware tests are outstanding. Existing kernel and userspace workflows remain available. Keep current working stage2 and recovery backups. Never restore old xART data as a routine rollback.
